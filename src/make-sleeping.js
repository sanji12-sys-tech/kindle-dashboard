// Makes kindle/dashboard/sleeping.png, the screen shown overnight while the Kindle is suspended.
// Usage: node src/make-sleeping.js
import { writeFile } from 'node:fs/promises';
import { createCanvas } from '@napi-rs/canvas';
import { WIDTH, HEIGHT } from './config.js';
import { drawIcon } from './icons.js';
import { toGrayPng, text } from './render.js';

const canvas = createCanvas(WIDTH, HEIGHT);
const ctx = canvas.getContext('2d');
ctx.fillStyle = '#fff';
ctx.fillRect(0, 0, WIDTH, HEIGHT);

drawIcon(ctx, 'clear', WIDTH / 2, 640, 420, false); // moon
text(ctx, 'Good night', WIDTH / 2, 960, { size: 110, bold: true, align: 'center' });
text(ctx, 'The dashboard is sleeping.', WIDTH / 2, 1060, { size: 52, align: 'center', color: '#555' });
text(ctx, 'It wakes up again at 6am.', WIDTH / 2, 1130, { size: 52, align: 'center', color: '#555' });

const out = new URL('../kindle/dashboard/sleeping.png', import.meta.url);
await writeFile(out, toGrayPng(ctx.getImageData(0, 0, WIDTH, HEIGHT).data));
console.log(`Wrote ${out.pathname}`);
