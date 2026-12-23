// Opens photos and decides whether they are clear enough to use. No imports, so it can be tested outside Deno.
import { photoTurn, type Pixels, sharpness } from "./paper.ts";

const MOST = 16e6; // pixels: more doesn't fit in the function's memory

/** Why a photo can't be used. */
export type Problem = "blurry" | "small" | "huge" | "broken";

/** Width × height from a JPEG's own header, without opening it. */
function jpegPixels(b: Uint8Array): number {
  for (let p = 2; p + 9 < b.length && b[p] === 0xff;) {
    const m = b[p + 1];
    if (m === 0xff) p++; // filler
    else if (m >= 0xc0 && m <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(m)) return ((b[p + 5] << 8) | b[p + 6]) * ((b[p + 7] << 8) | b[p + 8]);
    else p += 2 + ((b[p + 2] << 8) | b[p + 3]);
  }
  return 0;
}

/** Opens the usual kinds of PNG (8 bits, not interlaced). Clear parts become white. */
async function openPng(b: Uint8Array): Promise<Pixels | Problem> {
  const v = new DataView(b.buffer, b.byteOffset, b.length);
  const width = v.getUint32(16), height = v.getUint32(20), type = b[25];
  const per = ({ 0: 1, 2: 3, 3: 1, 4: 2, 6: 4 } as Record<number, number>)[type];
  if (width * height > MOST) return "huge";
  if (!width || !height || !per || b[24] !== 8 || b[28] !== 0) return "broken";
  const parts: Uint8Array[] = [];
  let colours = new Uint8Array(0), clear = new Uint8Array(0);
  for (let p = 8; p + 12 <= b.length;) {
    const len = v.getUint32(p), name = String.fromCharCode(...b.subarray(p + 4, p + 8)), data = b.slice(p + 8, p + 8 + len);
    if (name === "IDAT") parts.push(data);
    else if (name === "PLTE") colours = data;
    else if (name === "tRNS") clear = data;
    p += 12 + len;
  }
  const line = width * per, need = (line + 1) * height;
  // Read only as much as the picture needs, so a tiny file can't unfold into gigabytes
  const raw = new Uint8Array(need);
  const reader = new Blob(parts as BlobPart[]).stream().pipeThrough(new DecompressionStream("deflate")).getReader();
  let got = 0;
  while (got < need) {
    const { done, value } = await reader.read();
    if (done) break;
    raw.set(value.subarray(0, need - got), got);
    got += value.length;
  }
  reader.cancel().catch(() => {});
  if (got < need) return "broken";

  const data = new Uint8Array(width * height * 4);
  let above = new Uint8Array(line);
  for (let y = 0; y < height; y++) {
    const filter = raw[y * (line + 1)], row = raw.subarray(y * (line + 1) + 1, (y + 1) * (line + 1));
    for (let i = 0; i < line; i++) {
      const left = i >= per ? row[i - per] : 0, up = above[i], corner = i >= per ? above[i - per] : 0;
      if (filter === 1) row[i] += left;
      else if (filter === 2) row[i] += up;
      else if (filter === 3) row[i] += (left + up) >> 1;
      else if (filter === 4) {
        const guess = left + up - corner, a = Math.abs(guess - left), u = Math.abs(guess - up), c = Math.abs(guess - corner);
        row[i] += a <= u && a <= c ? left : u <= c ? up : corner;
      }
    }
    for (let x = 0; x < width; x++) {
      const s = x * per, o = (y * width + x) * 4;
      const rgb = type === 3 ? [colours[row[s] * 3], colours[row[s] * 3 + 1], colours[row[s] * 3 + 2]] : type === 2 || type === 6 ? [row[s], row[s + 1], row[s + 2]] : [row[s], row[s], row[s]];
      const alpha = (type === 6 ? row[s + 3] : type === 4 ? row[s + 1] : type === 3 ? clear[row[s]] ?? 255 : 255) / 255;
      for (let k = 0; k < 3; k++) data[o + k] = rgb[k] * alpha + 255 * (1 - alpha);
      data[o + 3] = 255;
    }
    above = row;
  }
  return { width, height, data };
}

/** Turns the pixels clockwise by 0, 90, 180 or 270 degrees. */
export function turned(p: Pixels, by: number): Pixels {
  if (!by) return p;
  const side = by !== 180, width = side ? p.height : p.width, height = side ? p.width : p.height;
  const from = new Uint32Array(p.data.buffer, p.data.byteOffset, p.width * p.height), to = new Uint32Array(from.length);
  for (let y = 0; y < p.height; y++) {
    for (let x = 0; x < p.width; x++) {
      const [nx, ny] = by === 90 ? [p.height - 1 - y, x] : by === 180 ? [p.width - 1 - x, p.height - 1 - y] : [y, p.width - 1 - x];
      to[ny * width + nx] = from[y * p.width + x];
    }
  }
  return { width, height, data: new Uint8Array(to.buffer) };
}

/** Large photos are measured at the size our own apps send, so every photo is judged alike. */
function measured(p: Pixels): Pixels {
  const k = Math.max(p.width, p.height) / 2200;
  if (k <= 1) return p;
  const width = Math.round(p.width / k), height = Math.round(p.height / k), data = new Uint8Array(width * height * 4);
  for (let y = 0; y < height; y++) {
    const y0 = Math.floor(y * k), y1 = Math.max(y0 + 1, Math.min(p.height, Math.floor((y + 1) * k)));
    for (let x = 0; x < width; x++) {
      const x0 = Math.floor(x * k), x1 = Math.max(x0 + 1, Math.min(p.width, Math.floor((x + 1) * k))), sum = [0, 0, 0];
      for (let b = y0; b < y1; b++) for (let a = x0; a < x1; a++) for (let c = 0; c < 3; c++) sum[c] += p.data[(b * p.width + a) * 4 + c];
      for (let c = 0; c < 3; c++) data[(y * width + x) * 4 + c] = sum[c] / ((y1 - y0) * (x1 - x0));
      data[(y * width + x) * 4 + 3] = 255;
    }
  }
  return { width, height, data };
}

/**
 * Opens a photo upright and checks that it is clear. Every photo goes through here: one that can't be opened can't be
 * checked, so it isn't used either. [changed] means it was a PNG or lay on its side, so it has to be saved again.
 */
export async function openPhoto(b: Uint8Array, kind: string | null, decode: (b: Uint8Array) => Pixels): Promise<{ photo: Pixels; changed: boolean } | { problem: Problem }> {
  let photo: Pixels, turn = 0;
  try {
    if (kind === "png") {
      const p = await openPng(b);
      if (typeof p === "string") return { problem: p };
      photo = p;
    } else {
      if (jpegPixels(b) > MOST) return { problem: "huge" };
      turn = photoTurn(b);
      photo = turned(decode(b), turn);
    }
  } catch {
    return { problem: "broken" };
  }
  if (Math.max(photo.width, photo.height) < 1000) return { problem: "small" };
  if (sharpness(measured(photo)) < 0.4) return { problem: "blurry" };
  return { photo, changed: kind === "png" || turn !== 0 };
}

/** Names each page that has to be taken again, why, and how to do it. */
export function askForClearer(found: { page: number; problem: Problem }[], pages: number): string {
  const why: Record<Problem, string> = {
    blurry: "blurry, so numbers and formulas could be read wrongly",
    small: "too small to read safely",
    huge: "too large to check",
    broken: "damaged, or a kind of picture we can't open",
  };
  const said = (Object.keys(why) as Problem[]).flatMap((problem) => {
    const n = found.filter((f) => f.problem === problem).map((f) => f.page);
    if (!n.length) return [];
    const who = pages === 1 ? "This photo is" : n.length === 1 ? `Page ${n[0]} is` : `Pages ${n.slice(0, -1).join(", ")} and ${n.at(-1)} are`;
    return [`${who} ${why[problem]}.`];
  });
  if (found.some((f) => f.problem === "blurry" || f.problem === "small")) said.push("Take the photo again in good light, close to the paper, and hold the phone still.");
  if (found.some((f) => f.problem === "huge")) said.push("Choose a smaller photo size in your camera settings, under 16 megapixels.");
  if (found.some((f) => f.problem === "broken")) said.push("Take a new photo, or save it as a normal JPG.");
  return said.join(" ");
}
