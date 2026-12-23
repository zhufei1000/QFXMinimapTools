// node tools/build_q_button.mjs with @resvg/resvg-js 2.6.2 installed.
// https://lucide.dev/icons/chevrons-left (see Media/Lucide-LICENSE.txt).
import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
const { Resvg } = createRequire(import.meta.url)("@resvg/resvg-js");

const source = readFileSync(new URL("minimap-icon-source/ChevronsLeft.svg", import.meta.url), "utf8");
const size = 32, samples = 16, width = size * samples;
function coverage(stroke) {
  // Center the native 24-unit SVG on a 32px canvas. The button samples the
  // middle 22px, so one texel maps to one pixel at default scale.
  const svg = source.replace('viewBox="0 0 24 24"', 'viewBox="-4 -4 32 32"')
    .replace('stroke-width="2"', 'stroke-width="' + stroke + '"');
  return new Resvg(svg, { fitTo: { mode: "width", value: width } }).render().pixels;
}
const icon = coverage(3), outline = coverage(5);
const header = Buffer.alloc(1172);
header.write("BLP2");
header.set([1, 0, 0, 0, 3, 8, 8, 1], 4);
header.writeUInt32LE(size, 12);
header.writeUInt32LE(size, 16);
const chunks = [header];
let offset = header.length;
for (let level = 0, n = size; n >= 1; n /= 2, level++) {
  const pixels = Buffer.alloc(n * n * 4), step = width / n;
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    let white = 0, alpha = 0;
    for (let j = 0; j < step; j++) for (let i = 0; i < step; i++) {
      const p = 4 * ((y * step + j) * width + x * step + i) + 3;
      white += icon[p];
      // A thin dark edge keeps light class colors legible over bright terrain.
      alpha += icon[p] + .82 * Math.max(0, outline[p] - icon[p]);
    }
    const c = alpha ? Math.round(255 * white / alpha) : 0;
    pixels.set([c, c, c, Math.round(alpha / (step * step))], 4 * (y * n + x));
  }
  header.writeUInt32LE(offset, 20 + 4 * level);
  header.writeUInt32LE(pixels.length, 84 + 4 * level);
  chunks.push(pixels);
  offset += pixels.length;
}
writeFileSync(new URL("../QFXMinimapTools/Media/QButton.blp", import.meta.url), Buffer.concat(chunks));
