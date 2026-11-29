// Simple black-and-white weather icons drawn with thick strokes, so they read well on E-ink.

function sun(ctx, cx, cy, r) {
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.fill();
  for (let i = 0; i < 8; i++) {
    const a = (i * Math.PI) / 4;
    ctx.beginPath();
    ctx.moveTo(cx + Math.cos(a) * r * 1.35, cy + Math.sin(a) * r * 1.35);
    ctx.lineTo(cx + Math.cos(a) * r * 1.8, cy + Math.sin(a) * r * 1.8);
    ctx.stroke();
  }
}

// Crescent: a black disc with a white disc over its upper right (icons always sit on white).
function moon(ctx, cx, cy, r) {
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.fill();
  ctx.save();
  ctx.fillStyle = '#fff';
  ctx.beginPath();
  ctx.arc(cx + r * 0.45, cy - r * 0.35, r * 0.85, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

// A cloud is three circles on a rounded base. Outlined clouds are drawn as a black cloud with a
// slightly smaller white cloud on top, which gives a clean outline with no gaps.
function cloudShape(ctx, cx, cy, w, grow) {
  const h = w * 0.55;
  const x = cx - w / 2;
  const y = cy - h / 2;
  ctx.beginPath();
  ctx.arc(x + w * 0.28, y + h * 0.62, h * 0.3 + grow, 0, Math.PI * 2);
  ctx.arc(x + w * 0.5, y + h * 0.42, h * 0.42 + grow, 0, Math.PI * 2);
  ctx.arc(x + w * 0.74, y + h * 0.6, h * 0.3 + grow, 0, Math.PI * 2);
  ctx.fill();
  ctx.beginPath();
  ctx.roundRect(x + w * 0.1 - grow, y + h * 0.55 - grow, w * 0.8 + grow * 2, h * 0.37 + grow * 2, h * 0.18 + grow);
  ctx.fill();
}

function cloud(ctx, cx, cy, w, fill) {
  const line = ctx.lineWidth;
  ctx.fillStyle = '#000';
  cloudShape(ctx, cx, cy, w, line / 2);
  if (fill !== '#000') {
    ctx.fillStyle = fill;
    cloudShape(ctx, cx, cy, w, -line / 2);
  }
  ctx.fillStyle = '#000';
}

function drops(ctx, cx, top, w, n, len) {
  for (let i = 0; i < n; i++) {
    const x = cx - w / 2 + (w / (n - 1)) * i;
    ctx.beginPath();
    ctx.moveTo(x, top);
    ctx.lineTo(x - len * 0.35, top + len);
    ctx.stroke();
  }
}

function bolt(ctx, cx, top, s) {
  ctx.beginPath();
  ctx.moveTo(cx + s * 0.1, top);
  ctx.lineTo(cx - s * 0.25, top + s * 0.55);
  ctx.lineTo(cx + s * 0.05, top + s * 0.55);
  ctx.lineTo(cx - s * 0.15, top + s);
  ctx.lineTo(cx + s * 0.3, top + s * 0.4);
  ctx.lineTo(cx, top + s * 0.4);
  ctx.closePath();
  ctx.fill();
}

// kind: clear | partly | cloud | fog | drizzle | rain | showers | storm | snow
export function drawIcon(ctx, kind, cx, cy, size, isDay = true) {
  ctx.save();
  ctx.fillStyle = '#000';
  ctx.strokeStyle = '#000';
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';
  ctx.lineWidth = Math.max(4, size * 0.045);
  const s = size;
  const sky = (x, y, r) => (isDay ? sun(ctx, x, y, r) : moon(ctx, x, y, r));

  switch (kind) {
    case 'clear':
      sky(cx, cy, s * 0.24);
      break;
    case 'partly':
      sky(cx - s * 0.15, cy - s * 0.15, s * 0.17);
      cloud(ctx, cx + s * 0.08, cy + s * 0.12, s * 0.7, '#fff');
      break;
    case 'fog':
      cloud(ctx, cx, cy - s * 0.12, s * 0.75, '#fff');
      for (let i = 0; i < 3; i++) {
        const y = cy + s * 0.2 + i * s * 0.11;
        ctx.beginPath();
        ctx.moveTo(cx - s * 0.38 + i * s * 0.05, y);
        ctx.lineTo(cx + s * 0.38 - i * s * 0.05, y);
        ctx.stroke();
      }
      break;
    case 'drizzle':
      cloud(ctx, cx, cy - s * 0.12, s * 0.8, '#fff');
      drops(ctx, cx, cy + s * 0.22, s * 0.4, 3, s * 0.12);
      break;
    case 'rain':
    case 'showers':
      if (kind === 'showers') sky(cx - s * 0.2, cy - s * 0.25, s * 0.13);
      cloud(ctx, cx + (kind === 'showers' ? s * 0.06 : 0), cy - s * 0.1, s * 0.8, '#000');
      drops(ctx, cx, cy + s * 0.22, s * 0.5, 4, s * 0.22);
      break;
    case 'storm':
      cloud(ctx, cx, cy - s * 0.12, s * 0.8, '#000');
      ctx.fillStyle = '#000';
      bolt(ctx, cx, cy + s * 0.12, s * 0.35);
      break;
    case 'snow':
      cloud(ctx, cx, cy - s * 0.12, s * 0.8, '#fff');
      for (let i = 0; i < 3; i++) {
        ctx.beginPath();
        ctx.arc(cx - s * 0.2 + i * s * 0.2, cy + s * 0.3, s * 0.04, 0, Math.PI * 2);
        ctx.fill();
      }
      break;
    default:
      cloud(ctx, cx, cy, s * 0.85, '#fff');
  }
  ctx.restore();
}
