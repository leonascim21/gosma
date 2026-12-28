// Slime space, as in the app: x to the right, y down, origin on the floor under the slime's middle.
// A healthy slime at rest is about 100 units tall. Points are [x, y].

export const add = (a, b) => [a[0] + b[0], a[1] + b[1]];
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1]];
export const mul = (a, k) => [a[0] * k, a[1] * k];
export const length = (a) => Math.hypot(a[0], a[1]);
export const perp = (a) => [-a[1], a[0]];
export const polar = (r, angle) => [Math.cos(angle) * r, Math.sin(angle) * r];
export const mix = (a, b, t) => a + (b - a) * t;
export const mixPt = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t)];
export const clamp = (x, low, high) => Math.min(Math.max(x, low), high);

export function rotate(a, angle) {
  const c = Math.cos(angle), s = Math.sin(angle);
  return [a[0] * c - a[1] * s, a[0] * s + a[1] * c];
}

export function limit(a, maximum) {
  const size = length(a);
  return size > maximum ? mul(a, maximum / size) : a;
}

/** 0 before `low`, 1 after `high`, smooth in between. */
export function smoothstep(low, high, x) {
  const t = clamp((x - low) / (high - low), 0, 1);
  return t * t * (3 - 2 * t);
}

/** Repeatable noise in 0..<1. */
export function hash01(cell, salt) {
  const value = Math.sin(cell * 127.1 + salt * 311.7) * 43758.5453;
  return value - Math.floor(value);
}

/** A damped spring for one number. */
export class Spring {
  value = 0;
  velocity = 0;

  step(target, frequency, damping, dt) {
    this.velocity += ((target - this.value) * frequency * frequency - 2 * damping * frequency * this.velocity) * dt;
    this.value += this.velocity * dt;
  }
}
