// Fetches weather and trains, renders out/dashboard.png.
// Usage: npm run build    (or: npm run preview, which also opens the image)
import { mkdir, writeFile } from 'node:fs/promises';
import { spawn } from 'node:child_process';
import { getWeather } from './weather.js';
import { getTrains } from './trains.js';
import { render } from './render.js';

const OUT = new URL('../out/', import.meta.url);

async function safe(label, fn) {
  try {
    return await fn();
  } catch (err) {
    console.error(`${label} failed: ${err.message}`);
    return null;
  }
}

const now = new Date();
const [weather, trainsResult] = await Promise.all([safe('Weather', getWeather), safe('Trains', getTrains)]);
const trains = trainsResult ?? { sample: false, destinations: [{ label: 'Town Hall', trains: [], error: 'failed' }, { label: 'Wynyard', trains: [], error: 'failed' }] };

// If nothing worked, fail so the deploy step keeps the last good image online.
if (!weather && !trainsResult) {
  console.error('Both weather and trains failed; not publishing.');
  process.exit(1);
}

const png = render({ now, weather, trains });
await mkdir(OUT, { recursive: true });
const file = new URL('dashboard.png', OUT);
await writeFile(file, png);
await writeFile(new URL('index.html', OUT), '<!doctype html><meta charset="utf-8"><title>Kindle dashboard</title><img src="dashboard.png" style="max-height:100vh" alt="dashboard">\n');
await writeFile(new URL('status.json', OUT), JSON.stringify({
  updated: now.toISOString(),
  weather: Boolean(weather),
  trains: trains.sample ? 'sample' : trains.destinations.map((d) => ({ label: d.label, count: d.trains.length, error: d.error ?? null })),
}, null, 2));

console.log(`Wrote ${file.pathname} (${png.length} bytes)${trains.sample ? ' - SAMPLE train data (no TFNSW_API_KEY)' : ''}`);
for (const d of trains.destinations) {
  console.log(`  ${d.label}: ${d.trains.length} train(s)${d.error ? ` - ${d.error}` : ''}`);
}

if (process.argv.includes('--open') && process.platform === 'win32') {
  spawn('cmd', ['/c', 'start', '', decodeURIComponent(file.pathname.slice(1))], { detached: true, stdio: 'ignore' }).unref();
}
