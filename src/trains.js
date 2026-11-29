// Train departures from the Transport for NSW Trip Planner API.
//
// Why the trip endpoint and not departure_mon: a departure board only says where each train
// ends up (e.g. "Gordon via City"), not which stations it stops at. Asking the trip planner
// "West Ryde -> Town Hall" (trains only) answers "how do I get to Town Hall by train?"
// correctly, including during trackwork, when a trip may need a change ("change at Redfern").
import { ORIGIN, DESTINATIONS, TRAINS_PER_DESTINATION, TIMEZONE } from './config.js';

const API = 'https://api.transport.nsw.gov.au/v1/tp';
const WALK_CLASSES = new Set([99, 100]); // footpath legs
const TRAIN_CLASS = 1;

async function tfnsw(path, params) {
  const key = process.env.TFNSW_API_KEY;
  const url = `${API}/${path}?${new URLSearchParams({ outputFormat: 'rapidJSON', coordOutputFormat: 'EPSG:4326', ...params })}`;
  const res = await fetch(url, {
    headers: { Authorization: `apikey ${key}` },
    signal: AbortSignal.timeout(20000),
  });
  if (!res.ok) throw new Error(`TfNSW ${path} HTTP ${res.status}`);
  return res.json();
}

async function resolveStop(stop) {
  if (stop.id) return stop.id;
  const d = await tfnsw('stop_finder', { type_sf: 'stop', name_sf: stop.name, TfNSWSF: 'true' });
  const locs = (d.locations ?? []).filter((l) => l.type === 'stop');
  const best = locs.find((l) => l.isBest) ?? locs[0];
  if (!best) throw new Error(`Stop not found: ${stop.name}`);
  if (process.env.DEBUG_TRAINS) {
    console.log(`[debug] stop_finder "${stop.name}": ${locs.slice(0, 4).map((l) => `${l.id}=${l.name}${l.isBest ? '*' : ''}`).join(', ')}`);
  }
  return best.id;
}

// Local date and time in Sydney, in the formats the trip planner wants.
function sydneyNow() {
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat('en-AU', {
      timeZone: TIMEZONE, year: 'numeric', month: '2-digit', day: '2-digit',
      hour: '2-digit', minute: '2-digit', hourCycle: 'h23',
    }).formatToParts(new Date()).map((p) => [p.type, p.value]),
  );
  return { date: `${parts.year}${parts.month}${parts.day}`, time: `${parts.hour}${parts.minute}` };
}

function platformOf(point) {
  const text = `${point?.disassembledName ?? ''} ${point?.name ?? ''}`;
  return text.match(/Platform\s*(\w+)/i)?.[1] ?? null;
}

async function directTrains(originId, dest) {
  const destId = await resolveStop(dest);
  const { date, time } = sydneyNow();
  const d = await tfnsw('trip', {
    depArrMacro: 'dep',
    itdDate: date,
    itdTime: time,
    type_origin: 'any',
    name_origin: originId,
    type_destination: 'any',
    name_destination: destId,
    calcNumberOfTrips: '8',
    TfNSWTR: 'true',
    version: '10.2.1.42',
    // Trains only: leave out light rail (4), buses (5), coaches (7), ferries (9), school buses (11).
    excludedMeans: 'checkbox',
    exclMOT_4: '1',
    exclMOT_5: '1',
    exclMOT_7: '1',
    exclMOT_9: '1',
    exclMOT_11: '1',
  });

  if (process.env.DEBUG_TRAINS) {
    console.log(`[debug] ${dest.label}: origin=${originId} dest=${destId} journeys=${d.journeys?.length ?? 0}`);
    for (const j of d.journeys ?? []) {
      console.log('[debug]  ' + (j.legs ?? []).map((l) => [
        `class=${l.transportation?.product?.class}`,
        `line=${l.transportation?.disassembledName}`,
        `from=${l.origin?.name}`,
        `to=${l.destination?.name}`,
        `dep=${l.origin?.departureTimeEstimated ?? l.origin?.departureTimePlanned}`,
      ].join(' ')).join('  ||  '));
    }
  }

  const seen = new Set();
  const trains = [];
  for (const j of d.journeys ?? []) {
    const rides = (j.legs ?? []).filter((l) => l.transportation && !WALK_CLASSES.has(l.transportation.product?.class));
    if (rides.length === 0) continue;
    const leg = rides[0];
    // Only trips that start with a train from West Ryde itself.
    if (leg.transportation.product?.class !== TRAIN_CLASS) continue;
    const last = rides[rides.length - 1];

    const planned = leg.origin.departureTimePlanned;
    const actual = leg.origin.departureTimeEstimated ?? planned;
    const arrive = last.destination.arrivalTimeEstimated ?? last.destination.arrivalTimePlanned;
    if (new Date(actual) < Date.now() - 60_000 || seen.has(planned)) continue;
    seen.add(planned);

    trains.push({
      departs: new Date(actual),
      arrives: arrive ? new Date(arrive) : null,
      delayMin: Math.round((new Date(actual) - new Date(planned)) / 60000),
      realtime: Boolean(leg.isRealtimeControlled ?? leg.origin.departureTimeEstimated),
      platform: platformOf(leg.origin),
      line: leg.transportation.disassembledName ?? '',
      cancelled: rides.some((l) => l.isCancelled === true),
      // Where to change, if it isn't a direct train (e.g. during trackwork).
      changeAt: rides.length > 1 ? shortName(rides[1].origin.name) : null,
    });
  }
  return trains.sort((a, b) => a.departs - b.departs).slice(0, TRAINS_PER_DESTINATION);
}

// "Strathfield Station, Platform 5, Strathfield" -> "Strathfield"
function shortName(name = '') {
  return name.split(',')[0].replace(/\s+Station$/i, '').trim();
}

export async function getTrains() {
  if (!process.env.TFNSW_API_KEY) return sampleTrains();
  const originId = await resolveStop(ORIGIN);
  const results = await Promise.all(
    DESTINATIONS.map(async (dest) => {
      try {
        return { label: dest.label, trains: await directTrains(originId, dest) };
      } catch (err) {
        return { label: dest.label, trains: [], error: err.message };
      }
    }),
  );
  return { sample: false, destinations: results };
}

// Made-up departures so the layout can be previewed before there's an API key.
function sampleTrains() {
  const base = Math.ceil(Date.now() / 60000) * 60000;
  const at = (m) => new Date(base + m * 60000);
  const make = (mins, ride) => mins.map((m, i) => ({
    departs: at(m), arrives: at(m + ride), delayMin: i === 1 ? 2 : 0,
    realtime: true, platform: '2', line: 'T9', cancelled: false, changeAt: null,
  }));
  return {
    sample: true,
    destinations: [
      { label: 'Town Hall', trains: make([4, 19, 34], 27) },
      { label: 'Wynyard', trains: make([4, 19, 34], 30) },
    ],
  };
}
