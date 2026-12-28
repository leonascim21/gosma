// A QR code for a short link, so that the one on the page always matches the link it is made from.
// Bytes only, error correction M, versions 1 to 6: up to 106 characters.

/** Error correction bytes per block, blocks, and data bytes per block, by version. */
const VERSIONS = [null, [10, 1, 16], [16, 1, 28], [26, 1, 44], [18, 2, 32], [24, 2, 43], [16, 4, 27]];

const EXP = [], LOG = [];
for (let i = 0, x = 1; i < 255; i++) {
  EXP[i] = x;
  LOG[x] = i;
  x = x << 1 ^ (x & 128 ? 0x11d : 0);
}
const times = (a, b) => (a && b ? EXP[(LOG[a] + LOG[b]) % 255] : 0);

/** The Reed-Solomon remainder of `data`. */
function correction(data, count) {
  let divisor = [1];
  for (let i = 0; i < count; i++) divisor = [...divisor, 0].map((value, k) => value ^ times(divisor[k - 1] ?? 0, EXP[i]));
  const rest = [...data, ...new Array(count).fill(0)];
  for (let i = 0; i < data.length; i++) {
    const lead = rest[i];
    divisor.forEach((value, k) => { rest[i + k] ^= times(value, lead); });
  }
  return rest.slice(data.length);
}

function codewords(bytes, [ecc, blocks, size]) {
  const bits = [0, 1, 0, 0], room = blocks * size, push = (value, count) => { for (let i = count - 1; i >= 0; i--) bits.push(value >> i & 1); };
  push(bytes.length, 8);
  for (const byte of bytes) push(byte, 8);
  push(0, Math.min(4, room * 8 - bits.length));
  while (bits.length % 8) bits.push(0);
  const data = [];
  for (let i = 0; i < bits.length; i += 8) data.push(parseInt(bits.slice(i, i + 8).join(""), 2));
  for (let pad = 0xec; data.length < room; pad ^= 0xec ^ 0x11) data.push(pad);
  const parts = Array.from({ length: blocks }, (_, i) => data.slice(i * size, (i + 1) * size)), checks = parts.map((part) => correction(part, ecc));
  const weave = (lists) => lists[0].flatMap((_, i) => lists.map((list) => list[i]));
  return [...weave(parts), ...weave(checks)];
}

const MASKS = [
  (x, y) => (x + y) % 2, (x, y) => y % 2, (x) => x % 3, (x, y) => (x + y) % 3,
  (x, y) => (Math.floor(x / 3) + Math.floor(y / 2)) % 2, (x, y) => (x * y) % 2 + (x * y) % 3,
  (x, y) => ((x * y) % 2 + (x * y) % 3) % 2, (x, y) => ((x + y) % 2 + (x * y) % 3) % 2,
];

/** How hard a pattern is to read: long runs, blocks, false corners, and too much of one shade. */
function penalty(grid) {
  const size = grid.length, lines = [...grid, ...grid.map((_, x) => grid.map((row) => row[x]))].map((line) => line.map(Number).join(""));
  let score = 0;
  for (const line of lines) {
    for (const run of line.match(/0{5,}|1{5,}/g) ?? []) score += run.length - 2;
    score += 40 * [...line.matchAll(/(?=10111010000|00001011101)/g)].length;
  }
  for (let y = 1; y < size; y++) for (let x = 1; x < size; x++) if (grid[y][x] === grid[y - 1][x] && grid[y][x] === grid[y][x - 1] && grid[y][x] === grid[y - 1][x - 1]) score += 3;
  const dark = grid.flat().filter(Boolean).length / size ** 2;
  return score + 10 * Math.floor(Math.abs(dark - 0.5) * 20);
}

/** Rows of booleans, true for dark. Null when `text` is too long. */
export function qrCode(text) {
  const bytes = new TextEncoder().encode(text), version = VERSIONS.findIndex((v) => v && bytes.length + 2 <= v[1] * v[2]);
  if (version < 0) return null;
  const size = 17 + 4 * version, grid = Array.from({ length: size }, () => new Array(size).fill(null));
  const set = (x, y, isDark) => { if (grid[y]?.[x] !== undefined) grid[y][x] = Boolean(isDark); };

  for (const [cx, cy] of [[3, 3], [size - 4, 3], [3, size - 4]]) {
    for (let y = -4; y <= 4; y++) for (let x = -4; x <= 4; x++) {
      const ring = Math.max(Math.abs(x), Math.abs(y));
      set(cx + x, cy + y, ring !== 2 && ring !== 4);
    }
  }
  if (version > 1) for (let y = -2; y <= 2; y++) for (let x = -2; x <= 2; x++) set(size - 7 + x, size - 7 + y, Math.max(Math.abs(x), Math.abs(y)) !== 1);
  for (let i = 8; i < size - 8; i++) {
    set(i, 6, i % 2 === 0);
    set(6, i, i % 2 === 0);
  }

  const format = (mask) => {
    // Error correction M is 00, so only the mask is left to say.
    let rest = mask << 10;
    for (let i = 4; i >= 0; i--) if (rest >> (i + 10) & 1) rest ^= 0x537 << i;
    const bits = (mask << 10 | rest) ^ 0x5412;
    for (let i = 0; i < 15; i++) {
      const bit = bits >> i & 1;
      if (i < 8) set(size - 1 - i, 8, bit); else set(8, size - 15 + i, bit);
      if (i < 6) set(8, i, bit); else if (i < 8) set(8, i + 1, bit); else if (i === 8) set(7, 8, bit); else set(14 - i, 8, bit);
    }
    set(8, size - 8, true);
  };
  format(0);

  const bits = codewords([...bytes], VERSIONS[version]).flatMap((word) => Array.from({ length: 8 }, (_, i) => word >> (7 - i) & 1)), spots = [];
  for (let right = size - 1, isUp = true; right > 0; right -= 2, isUp = !isUp) {
    if (right === 6) right--;
    for (let i = 0; i < size; i++) for (const x of [right, right - 1]) {
      const y = isUp ? size - 1 - i : i;
      if (grid[y][x] === null) spots.push([x, y]);
    }
  }
  let best = null;
  MASKS.forEach((mask, i) => {
    format(i);
    spots.forEach(([x, y], k) => { grid[y][x] = Boolean((bits[k] ?? 0) ^ (mask(x, y) === 0 ? 1 : 0)); });
    const score = penalty(grid);
    if (!best || score < best.score) best = { score, rows: grid.map((row) => [...row]) };
  });
  return best.rows;
}
