// Draws the dashboard and returns an 8-bit grayscale PNG buffer.
import { createCanvas, GlobalFonts } from '@napi-rs/canvas';
import { PNG } from 'pngjs';
import { fileURLToPath } from 'node:url';
import { WIDTH, HEIGHT, TIMEZONE, LOCATION } from './config.js';
import { drawIcon } from './icons.js';
import { formatHour } from './weather.js';

const fontDir = fileURLToPath(new URL('../fonts/', import.meta.url));
GlobalFonts.registerFromPath(`${fontDir}AtkinsonHyperlegible-Bold.ttf`, 'DashBold');
GlobalFonts.registerFromPath(`${fontDir}AtkinsonHyperlegible-Regular.ttf`, 'DashRegular');

const M = 60; // outer margin
const BLACK = '#000';
const WHITE = '#fff';
const GREY = '#555'; // dark enough to stay crisp on E-ink

export function text(ctx, str, x, y, { size, bold = false, align = 'left', color = BLACK } = {}) {
  ctx.font = `${size}px ${bold ? 'DashBold' : 'DashRegular'}`;
  ctx.fillStyle = color;
  ctx.textAlign = align;
  ctx.textBaseline = 'alphabetic';
  ctx.fillText(str, x, y);
  return ctx.measureText(str).width;
}

function rule(ctx, y, thickness = 6) {
  ctx.fillStyle = BLACK;
  ctx.fillRect(M, y, WIDTH - 2 * M, thickness);
}

const fmt = (opts) => new Intl.DateTimeFormat('en-AU', { timeZone: TIMEZONE, ...opts });
const dateFmt = fmt({ weekday: 'long', day: 'numeric', month: 'long' });
const timeFmt = fmt({ hour: 'numeric', minute: '2-digit', hour12: true });
const clock = (d) => timeFmt.format(d).replace(/\s?([ap])\.?m\.?/i, ' $1m').toLowerCase();
const deg = (t) => `${Math.round(t)}°`;

function header(ctx, now) {
  text(ctx, dateFmt.format(now), M, 125, { size: 76, bold: true });
  // No "Updated" time here: the Kindle draws the current time every minute (see CLOCK).
  text(ctx, LOCATION.name, M, 185, { size: 40, color: GREY });
  // The top-right corner is left empty on purpose: the Kindle prints its battery level there.
  rule(ctx, 215);
}

function weatherBlock(ctx, w) {
  const top = 235;
  if (!w) {
    text(ctx, 'Weather unavailable', WIDTH / 2, top + 300, { size: 64, bold: true, align: 'center' });
    return;
  }

  drawIcon(ctx, w.now.icon, M + 200, top + 185, 340, w.now.isDay);

  const x = 520;
  text(ctx, deg(w.now.temp), x - 10, top + 235, { size: 230, bold: true });
  text(ctx, w.now.text, x, top + 312, { size: 62, bold: true });
  const asOf = w.stale ? `  ·  as of ${clock(new Date(w.fetchedAt))}` : '';
  text(ctx, `Feels like ${deg(w.now.feelsLike)}${asOf}`, x, top + 368, { size: 42, color: GREY });

  // Stats row.
  const stats = [
    ['High / Low', `${deg(w.today.high)} / ${deg(w.today.low)}`],
    ['Humidity', `${Math.round(w.now.humidity)}%`],
    [`Wind km/h`, `${w.now.windDir} ${Math.round(w.now.windKmh)}`],
    ['Rain (all day)', `${Math.round(w.today.rainChance)}%`],
  ];
  const colW = (WIDTH - 2 * M) / stats.length;
  stats.forEach(([label, value], i) => {
    const cx = M + colW * i + colW / 2;
    text(ctx, label, cx, top + 440, { size: 36, color: GREY, align: 'center' });
    text(ctx, value, cx, top + 502, { size: 58, bold: true, align: 'center' });
  });

  // Rain banner for the rest of today: solid black when rain is likely, so it stands out from across the room.
  const by = top + 530;
  const bh = 92;
  ctx.lineWidth = 6;
  if (w.rain.level === 'likely') {
    ctx.fillStyle = BLACK;
    ctx.fillRect(M, by, WIDTH - 2 * M, bh);
    text(ctx, `${w.rain.text}  (${Math.round(w.rain.maxChance)}%)`, WIDTH / 2, by + 66, { size: 56, bold: true, align: 'center', color: WHITE });
  } else {
    ctx.strokeStyle = BLACK;
    ctx.lineWidth = w.rain.level === 'possible' ? 8 : 3;
    ctx.strokeRect(M + 3, by + 3, WIDTH - 2 * M - 6, bh - 6);
    const suffix = w.rain.level === 'possible' ? `  (${Math.round(w.rain.maxChance)}%)` : '';
    text(ctx, `${w.rain.text}${suffix}`, WIDTH / 2, by + 66, { size: 52, bold: true, align: 'center' });
  }

  // Hourly strip.
  const hy = top + 640;
  const n = w.hourly.length;
  const hw = (WIDTH - 2 * M) / Math.max(n, 1);
  w.hourly.forEach((h, i) => {
    const cx = M + hw * i + hw / 2;
    text(ctx, i === 0 ? 'Now' : formatHour(h.hour), cx, hy + 36, { size: 36, color: GREY, align: 'center' });
    drawIcon(ctx, h.icon, cx, hy + 92, 82, h.isDay);
    text(ctx, deg(h.temp), cx, hy + 178, { size: 48, bold: true, align: 'center' });
    text(ctx, `${Math.round(h.rainChance)}% rain`, cx, hy + 218, { size: 32, color: GREY, align: 'center' });
  });
}

// Current time, right of the big temperature. Drawn here as of publishing; the Kindle
// wipes this box and redraws it every minute (local/clock.sh), centred:
// the time on the first line, "am"/"pm" on the second.
export const CLOCK = { x: 890, y: 262, w: WIDTH - M - 890, h: 206, size: 104, ampmSize: 52 };
function clockBlock(ctx, now) {
  const [time, ampm] = clock(now).split(' ');
  const cx = CLOCK.x + CLOCK.w / 2;
  text(ctx, time, cx, CLOCK.y + 92, { size: CLOCK.size, bold: true, align: 'center' });
  text(ctx, ampm, cx, CLOCK.y + 170, { size: CLOCK.ampmSize, bold: true, align: 'center' });
}

// "in 4 min", "now" or "gone": also drawn by the Kindle every minute (local/countdown.sh).
export const COUNTDOWN = { size: 44 };
export function countdownText(departs, now) {
  const mins = Math.floor((departs - now) / 60000);
  if (mins < 0) return 'gone';
  if (mins === 0) return 'now';
  return `in ${mins} min`;
}

function trainsBlock(ctx, t, now, slots) {
  const top = 1120;
  rule(ctx, top);
  const colW = (WIDTH - 2 * M) / 2;
  ctx.font = '70px DashBold';
  const clockW = ctx.measureText('12:59 pm').width; // widest departure time

  t.destinations.forEach((dest, i) => {
    const x = M + colW * i + (i === 1 ? 30 : 0);
    const colRight = i === 0 ? M + colW - 20 : WIDTH - M;
    text(ctx, `To ${dest.label}`, x, top + 70, { size: 56, bold: true });

    if (dest.error || dest.trains.length === 0) {
      text(ctx, dest.error ? 'Times unavailable' : 'No trains found', x, top + 155, { size: 44, color: GREY });
      return;
    }

    dest.trains.forEach((tr, r) => {
      const y = top + 155 + r * 118;
      const w = text(ctx, clock(tr.departs), x, y, { size: 70, bold: true });
      if (tr.cancelled) {
        ctx.fillStyle = BLACK;
        ctx.fillRect(x, y - 24, w, 7);
      }
      const bits = [];
      if (tr.platform) bits.push(`Plat ${tr.platform}`);
      if (tr.cancelled) bits.push('CANCELLED');
      else if (tr.changeAt) bits.push(`change at ${tr.changeAt}`);
      else if (tr.delayMin >= 1) bits.push(`+${tr.delayMin} min late`);
      else if (!tr.realtime) bits.push('scheduled');
      else if (tr.arrives) bits.push(`arr ${clock(tr.arrives)}`);
      text(ctx, bits.join('  ·  '), x, y + 42, { size: 36, color: GREY });

      // Countdown box, right of the departure time. The Kindle clears and redraws it.
      if (!tr.cancelled) {
        // Ends at y + 6, clear of the grey line below (its letters start around y + 15).
        const box = { x: Math.round(x + clockW + 24), y: y - 54, w: 0, h: 60 };
        box.w = Math.round(colRight - box.x);
        text(ctx, countdownText(tr.departs, now), box.x, y - 4, { size: COUNTDOWN.size, bold: true });
        slots?.push({ departs: tr.departs, ...box });
      }
    });
  });

  // Divider between the two columns.
  ctx.fillStyle = BLACK;
  ctx.fillRect(M + colW, top + 30, 4, 420);

  if (t.sample) {
    text(ctx, 'SAMPLE TRAIN DATA - add API key', WIDTH / 2, HEIGHT - 22, { size: 30, bold: true, align: 'center' });
  }
}

// `slots`, if given, is filled with where each train's countdown box is (for the Kindle).
export function render({ now, weather, trains, slots }) {
  const canvas = createCanvas(WIDTH, HEIGHT);
  const ctx = canvas.getContext('2d');
  ctx.fillStyle = WHITE;
  ctx.fillRect(0, 0, WIDTH, HEIGHT);

  header(ctx, now);
  weatherBlock(ctx, weather);
  clockBlock(ctx, now);
  trainsBlock(ctx, trains, now, slots);

  return toGrayPng(ctx.getImageData(0, 0, WIDTH, HEIGHT).data);
}

// RGBA -> 8-bit grayscale PNG (what the Kindle's screen actually shows).
export function toGrayPng(rgba) {
  const gray = Buffer.alloc(WIDTH * HEIGHT);
  for (let i = 0, p = 0; p < gray.length; i += 4, p++) {
    gray[p] = Math.round(0.299 * rgba[i] + 0.587 * rgba[i + 1] + 0.114 * rgba[i + 2]);
  }
  const png = new PNG({ width: WIDTH, height: HEIGHT, colorType: 0, inputColorType: 0, bitDepth: 8 });
  png.data = gray;
  return PNG.sync.write(png, { colorType: 0, inputColorType: 0, bitDepth: 8 });
}
