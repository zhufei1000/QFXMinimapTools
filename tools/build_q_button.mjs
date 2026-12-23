// Run with node tools/build_q_button.mjs. Each quadrant has an 8 px gutter.
// Across: idle / hovered. Down: closed / open. Coordinates are in UI units.
import { writeFileSync } from "node:fs";

const width = 256, gutter = 8, side = width / 2 - 2 * gutter;
const white = [235, 246, 255], ice = [112, 202, 255];
const colors = [
  [[37, 57, 78], [12, 24, 37], white, ice],
  [[31, 75, 111], [12, 43, 72], ice, white],
  [[24, 88, 136], [11, 50, 89], white, ice],
  [[32, 108, 162], [14, 63, 106], white, [157, 226, 255]],
];

function roundRect(x, y, halfW, halfH, r) {
  const dx = Math.abs(x) - halfW + r, dy = Math.abs(y) - halfH + r;
  return Math.min(0, Math.max(dx, dy)) + Math.hypot(Math.max(0, dx), Math.max(0, dy)) - r;
}

function shade(x, y, state) {
  const edge = roundRect(x, y, 11, 11, 4);
  if (edge > 0) return [0, 0, 0, 0];
  const [top, bottom, letter, tail] = colors[state];
  if (state && edge > -1) return [...ice, state === 2 ? 210 : 245];
  // A rounded counter with a short diagonal stroke crossing its lower right.
  const t = Math.min(1, Math.max(0, ((x - .8) * 4.8 + (y - 1.6) * 4.4) / 42.4));
  if (Math.hypot(x - .8 - 4.8 * t, y - 1.6 - 4.4 * t) < .96) return [...tail, 255];
  if (Math.abs(roundRect(x + .28, y + .44, 5.12, 5.56, 4.48)) < .94) return [...letter, 255];
  const f = (y + 11) / 22, highlight = y < -7 && edge > -.8 ? 31 : 0;
  const fill = top.map((c, i) => c + (bottom[i] - c) * f + highlight);
  return [...fill, state ? 251 : 245 - 9 * f];
}

// Average subpixels in premultiplied space, then store straight BGRA for WoW.
const header = Buffer.alloc(1172);
header.write("BLP2");
header.set([1, 0, 0, 0, 3, 8, 8, 1], 4);
header.writeUInt32LE(width, 12);
header.writeUInt32LE(width, 16);
const chunks = [header];
let offset = header.length;
for (let level = 0, n = width; n >= 1; n /= 2, level++) {
  const pixels = Buffer.alloc(n * n * 4);
  const samples = Math.max(3, Math.min(64, 512 / n));
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    let r = 0, g = 0, b = 0, a = 0;
    for (let j = 0; j < samples; j++) for (let i = 0; i < samples; i++) {
      const u = (x + (i + .5) / samples) * width / n;
      const v = (y + (j + .5) / samples) * width / n;
      const [red, green, blue, alpha] = shade(
        (u % 128 - 64) * 22 / side, (v % 128 - 64) * 22 / side,
        Number(u >= 128) + 2 * Number(v >= 128));
      r += red * alpha; g += green * alpha; b += blue * alpha; a += alpha;
    }
    if (a) pixels.set([Math.round(b / a), Math.round(g / a), Math.round(r / a),
      Math.round(a / (samples * samples))], 4 * (y * n + x));
  }
  header.writeUInt32LE(offset, 20 + 4 * level);
  header.writeUInt32LE(pixels.length, 84 + 4 * level);
  chunks.push(pixels);
  offset += pixels.length;
}
writeFileSync(new URL("../QFXMinimapTools/Media/QButton.blp", import.meta.url), Buffer.concat(chunks));
