// Fetches weather and trains, renders out/dashboard.png.
// Usage: npm run build    (or: npm run preview, which also opens the image)
import { mkdir, writeFile } from 'node:fs/promises';
import { spawn } from 'node:child_process';
import { getWeather } from './weather.js';
import { getTrains } from './trains.js';
import { render, CLOCK } from './render.js';

const OUT = new URL('../out/', import.meta.url);

async function safe(label, fn) {
  try {
    return await fn();
  } catch (err) {
    console.error(`${label} failed: ${err.message}`);
    return null;
  }
}

// The last published weather, used if Open-Meteo can't be reached this time.
const PAGES_URL = process.env.PAGES_URL || 'https://sanji12-sys-tech.github.io/kindle-dashboard';
const MAX_STALE_MS = 3 * 60 * 60 * 1000;

async function lastGoodWeather() {
  const res = await fetch(`${PAGES_URL}/weather.json`, { signal: AbortSignal.timeout(10000) });
  if (!res.ok) throw new Error(`HTTP ${res.status}`);
  const saved = await res.json();
  const age = Date.now() - new Date(saved.fetchedAt).getTime();
  if (!(age < MAX_STALE_MS)) throw new Error('too old');
  // Drop forecast hours that have already passed.
  const hourNow = new Intl.DateTimeFormat('sv-SE', { timeZone: 'Australia/Sydney', dateStyle: 'short', timeStyle: 'short' })
    .format(new Date()).replace(' ', 'T').slice(0, 13);
  saved.hourly = saved.hourly.filter((h) => h.time.slice(0, 13) >= hourNow);
  return { ...saved, stale: true };
}

const now = new Date();
// SIMULATE_WEATHER_FAIL=1 tests the fallback path.
const weatherFn = process.env.SIMULATE_WEATHER_FAIL ? async () => { throw new Error('simulated'); } : getWeather;
const [freshWeather, trainsResult] = await Promise.all([safe('Weather', weatherFn), safe('Trains', getTrains)]);
const weather = freshWeather
  ? { ...freshWeather, fetchedAt: now.toISOString() }
  : await safe('Last good weather', lastGoodWeather);
const trains = trainsResult ?? { sample: false, destinations: [{ label: 'Town Hall', trains: [], error: 'failed' }, { label: 'Wynyard', trains: [], error: 'failed' }] };

// If nothing worked, fail so the deploy step keeps the last good image online.
if (!weather && !trainsResult) {
  console.error('Both weather and trains failed; not publishing.');
  process.exit(1);
}

const slots = [];
const png = render({ now, weather, trains, slots });
await mkdir(OUT, { recursive: true });
const file = new URL('dashboard.png', OUT);
await writeFile(file, png);
// For the Kindle's own countdown: one line per train, easy to read in busybox sh.
//   <departure, Unix seconds> <box left> <box top> <box width> <box height>
await writeFile(new URL('departures.txt', OUT),
  slots.map((s) => `${Math.round(s.departs / 1000)} ${s.x} ${s.y} ${s.w} ${s.h}\n`).join(''));
// For the Kindle's clock: <box left> <box top> <box width> <box height> <time px> <am/pm px>
await writeFile(new URL('clock.txt', OUT),
  `${CLOCK.x} ${CLOCK.y} ${CLOCK.w} ${CLOCK.h} ${CLOCK.size} ${CLOCK.ampmSize}\n`);
await writeFile(new URL('index.html', OUT), '<!doctype html><meta charset="utf-8"><title>Kindle dashboard</title><img src="dashboard.png" style="max-height:100vh" alt="dashboard">\n');
if (weather) {
  // Re-publish the weather (fresh or still-valid saved copy) for the next run's fallback.
  const { stale, ...toSave } = weather;
  await writeFile(new URL('weather.json', OUT), JSON.stringify(toSave));
}
await writeFile(new URL('status.json', OUT), JSON.stringify({
  updated: now.toISOString(),
  weather: freshWeather ? 'fresh' : weather ? `saved copy from ${weather.fetchedAt}` : false,
  trains: trains.sample ? 'sample' : trains.destinations.map((d) => ({ label: d.label, count: d.trains.length, error: d.error ?? null })),
}, null, 2));

console.log(`Wrote ${file.pathname} (${png.length} bytes)${trains.sample ? ' - SAMPLE train data (no TFNSW_API_KEY)' : ''}`);
for (const d of trains.destinations) {
  console.log(`  ${d.label}: ${d.trains.length} train(s)${d.error ? ` - ${d.error}` : ''}`);
}

if (process.argv.includes('--open') && process.platform === 'win32') {
  spawn('cmd', ['/c', 'start', '', decodeURIComponent(file.pathname.slice(1))], { detached: true, stdio: 'ignore' }).unref();
}
