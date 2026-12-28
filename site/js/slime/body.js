import { Ring } from "./draw.js";
import { add, clamp, length, limit, mix, mixPt, mul, perp, rotate, smoothstep, sub } from "./math.js";

export const STEP = 1 / 120;
const COUNT = 40;

// MARK: Shapes

/** Spreads points evenly along a smooth curve through `controls`, clockwise from the top of the head. */
function outlineThrough(controls) {
  const n = controls.length, dense = [];
  for (let i = 0; i < n; i++) {
    const [a, b, c, d] = [-1, 0, 1, 2].map((k) => controls[(i + k + n) % n]);
    for (let s = 0; s < 24; s++) dense.push(catmull(a, b, c, d, s / 24));
  }
  dense.push(dense[0]);
  const lengths = [0];
  for (let i = 1; i < dense.length; i++) lengths.push(lengths[i - 1] + length(sub(dense[i], dense[i - 1])));
  let cursor = 1;
  return Array.from({ length: COUNT }, (_, index) => {
    const distance = (lengths[lengths.length - 1] * index) / COUNT;
    while (lengths[cursor] < distance) cursor++;
    const span = lengths[cursor] - lengths[cursor - 1];
    return mixPt(dense[cursor - 1], dense[cursor], span > 0 ? (distance - lengths[cursor - 1]) / span : 0);
  });
}

function catmull(a, b, c, d, t) {
  return [0, 1].map((k) => 0.5 * (2 * b[k] + (c[k] - a[k]) * t
    + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t * t * t));
}

/** Plump gumdrop melting into a soft skirt. */
const GUMDROP = outlineThrough([
  [0, -100], [23, -96.5], [43, -84.5], [55, -67], [61, -50], [65, -35], [70, -22], [76.5, -11], [80.5, -2],
  [76, 3.5], [62, 4.2], [40, 4.2], [14, 4.2], [-14, 4.2], [-40, 4.2], [-62, 4.2], [-77, 3.5],
  [-81.5, -2], [-77.5, -11], [-71, -22], [-65.5, -35], [-61.5, -50], [-55.5, -67], [-43, -84.5], [-23, -96.5],
]);

/** What is left of a knocked-out slime. */
const PUDDLE = outlineThrough([
  [-2, -46], [22, -44], [43, -34], [56, -22], [72, -17], [90, -12], [94, -1], [78, 4], [56, 4], [32, 4], [4, 4],
  [-22, 4], [-48, 4], [-76, 4], [-94, 1], [-92, -11], [-74, -16], [-57, -22], [-44, -35], [-24, -44],
]);

/** Off the ground nothing spreads the skirt, so it pulls into a drop. */
const AIRBORNE = outlineThrough([
  [0, -103], [24, -98], [44, -83], [56, -62], [59, -40], [51, -18], [31, -3], [1, 3], [-30, -2], [-51, -17],
  [-59, -40], [-56, -62], [-44, -83], [-24, -98],
]);

// MARK: Pose

/** The shape the choreography asks for. The soft body chases it and adds the jelly. */
export const pose = (changes) => ({ scale: [1, 1], lean: 0, melt: 0, air: 0, stretch: 0, stretchAngle: 0, ...changes });

/** Squash that keeps the volume: flatter means wider. */
export const squash = (height) => pose({ scale: [1 / Math.sqrt(height), height] });

function goalFor(p, i) {
  let point = GUMDROP[i];
  if (p.air > 0) point = mixPt(point, AIRBORNE[i], p.air);
  if (p.melt > 0) point = mixPt(point, PUDDLE[i], p.melt);
  const x = point[0] * p.scale[0], y = point[1] * p.scale[1];
  point = [x - y * p.lean, y];
  if (!p.stretch) return point;
  const pivot = [0, -50 * p.scale[1]], long = 1 + p.stretch, local = rotate(sub(point, pivot), -p.stretchAngle);
  return add(pivot, rotate([local[0] * long, local[1] / Math.sqrt(long)], p.stretchAngle));
}

// MARK: Jelly

const Stiffness = { shape: 300, neighbour: 1100, damping: 7.5, pressure: 3200, grab: 2600, grabDamping: 55, reach: 75 };

function areaOf(points) {
  let sum = 0, previous = points[points.length - 1];
  for (const point of points) {
    sum += previous[0] * point[1] - point[0] * previous[1];
    previous = point;
  }
  return sum / 2;
}

const falloff = (point, center, radius) => {
  const dx = point[0] - center[0], dy = point[1] - center[1];
  return Math.exp(-(dx * dx + dy * dy) / (2 * radius * radius));
};

/**
 * A ring of masses that behaves like jelly: each point springs toward the posed shape, drags its neighbours
 * along, and the enclosed area pushes back when squeezed. Advances only in fixed steps.
 */
export class SoftBody {
  constructor(start) {
    this.points = Array.from({ length: COUNT }, (_, i) => goalFor(start, i));
    this.velocities = this.points.map(() => [0, 0]);
    this.weights = new Array(COUNT).fill(0);
    this.pullOffset = null;
  }

  step(target, push, floor) {
    const { points, velocities, weights, pullOffset } = this;
    const goals = points.map((_, i) => {
      const goal = goalFor(target, i);
      return pullOffset ? add(goal, mul(pullOffset, weights[i])) : goal;
    });
    const offsets = points.map((point, i) => sub(point, goals[i]));
    const goalArea = areaOf(goals);
    const pressure = clamp((goalArea - areaOf(points)) / goalArea, -1, 1) * Stiffness.pressure;

    for (let i = 0; i < COUNT; i++) {
      const before = (i + COUNT - 1) % COUNT, after = (i + 1) % COUNT, grip = pullOffset ? weights[i] : 0;
      const goal = goals[i], offset = offsets[i], height = clamp(-goal[1] / 100, 0, 1);
      const normal = perp(sub(points[before], points[after])), size = Math.max(length(normal), 1);
      const hold = Stiffness.shape + Stiffness.grab * grip, drag = Stiffness.damping + Stiffness.grabDamping * grip;
      const force = [0, 1].map((k) => -offset[k] * hold
        + ((offsets[before][k] + offsets[after][k]) / 2 - offset[k]) * Stiffness.neighbour
        - velocities[i][k] * drag + (normal[k] * pressure) / size + push[k] * (0.15 + 0.85 * height));

      let velocity = limit(add(velocities[i], mul(force, STEP)), 2400);
      let point = add(goal, limit(sub(add(points[i], mul(velocity, STEP)), goal), 48));
      // Goo piles up instead of turning inside out: no spot sinks far below its goal.
      const lowest = goal[1] < 0 ? goal[1] * 0.62 : goal[1] + 12;
      if (point[1] > lowest) {
        point = [point[0], lowest];
        velocity = [velocity[0], Math.min(velocity[1], 0)];
      }
      if (floor !== null && point[1] > floor) {
        point = [point[0], floor];
        velocity = [velocity[0] * 0.6, Math.min(velocity[1], 0)];
      }
      if (!Number.isFinite(point[0] + point[1] + velocity[0] + velocity[1])) {
        point = goal;
        velocity = [0, 0];
      }
      points[i] = point;
      velocities[i] = velocity;
    }
  }

  /** Kicks the goo around `center`; `radius` is how far the kick spreads. */
  impulse(velocity, center, radius) {
    this.points.forEach((point, i) => {
      this.velocities[i] = add(this.velocities[i], mul(velocity, falloff(point, center, radius)));
    });
  }

  /** Squeezes (`strength` > 0) or puffs the whole outline vertically. */
  squish(strength) {
    this.points.forEach(([x, y], i) => {
      this.velocities[i] = add(this.velocities[i], [(x / 60) * strength * 0.7, (-y / 100) * strength]);
    });
  }

  grab(center) {
    // Holding the middle of the body moves all of it; holding an edge pulls out a lobe.
    const nearest = Math.min(...this.points.map((point) => length(sub(point, center))));
    const radius = Math.max(30, nearest * 1.3);
    // The skirt clings to the floor.
    this.weights = this.points.map((point) =>
      falloff(point, center, radius) * mix(0.25, 1, clamp(-point[1] / 30, 0, 1)));
    this.pullOffset = [0, 0];
  }

  /** Follows the finger almost 1:1 at first and resists more the further it goes. */
  pull(translation) {
    if (this.pullOffset) this.pullOffset = mul(translation, Stiffness.reach / (Stiffness.reach + length(translation)));
  }

  release() { this.pullOffset = null; }
}

// MARK: Skin

/** No two alike: which point of the jelly each sits at, how far it reaches out and how broad it is. */
const BULGES = [
  [1.8, 5.5, 0.7], [5.1, 14, 1.25], [8.1, 6, 0.55], [9.8, 10.5, 0.7], [12.3, 14, 1], [15.6, 9.5, 1.25],
  [18, 6.5, 0.55], [20.4, 10.5, 1], [22.6, 7, 0.55], [25.4, 9, 1.15], [28.2, 13.5, 0.95], [30.7, 8, 0.55],
  [33.3, 14.5, 1.3], [36, 7, 0.55], [38, 7.5, 0.9],
];
const DETAIL = 4;
const LUMPS = Array.from({ length: COUNT * DETAIL }, (_, index) => BULGES.reduce((sum, [spot, reach, breadth]) => {
  const apart = Math.abs(index / DETAIL - spot), distance = Math.min(apart, COUNT - apart) / breadth;
  return sum + reach * Math.exp((-distance * distance) / 2);
}, -5));

/** Goo squeezed thin has no room for full lumps. */
function roomFor(jelly) {
  let left = Infinity, right = -Infinity, top = Infinity, bottom = -Infinity;
  for (const [x, y] of jelly) {
    left = Math.min(left, x); right = Math.max(right, x);
    top = Math.min(top, y); bottom = Math.max(bottom, y);
  }
  return clamp(Math.min((right - left) / 130, (bottom - top) / 90), 0.25, 1);
}

function skinPoint(jelly, index, room) {
  const i = Math.floor(index / DETAIL), t = (index % DETAIL) / DETAIL;
  const [a, b, c, d] = [-1, 0, 1, 2].map((k) => jelly[(i + k + COUNT) % COUNT]);
  const point = catmull(a, b, c, d, t);
  const along = [0, 1].map((k) => (c[k] - a[k]) + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * 2 * t
    + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * 3 * t * t);
  return sub(point, mul(perp(along), (LUMPS[index] * room) / Math.max(length(along), 0.001)));
}

const skinOver = (jelly) => {
  const room = roomFor(jelly);
  return LUMPS.map((_, index) => skinPoint(jelly, index, room));
};

// MARK: Frame

const REST = (() => {
  const center = mul(GUMDROP.reduce(add, [0, 0]), 1 / COUNT), centered = GUMDROP.map((point) => sub(point, center));
  let xx = 0, xy = 0, yy = 0;
  for (const [x, y] of centered) { xx += x * x; xy += x * y; yy += y * y; }
  const determinant = xx * yy - xy * xy;
  return { center, centered, outline: skinOver(GUMDROP), inverse: { xx: yy / determinant, xy: -xy / determinant, yy: xx / determinant } };
})();

/** Where the head tops out and how it tilts: all that a hat needs to know between frames. */
export function headOf(jelly) {
  const room = roomFor(jelly);
  const [before, top, after] = [COUNT - 1, 0, 1].map((i) => skinPoint(jelly, i * DETAIL, room));
  const across = sub(jelly[3], jelly[COUNT - 3]);
  return { top: mul(add(add(before, mul(top, 2)), after), 0.25), angle: Math.atan2(across[1], across[0]) };
}

/** Where things attach to the goo right now, derived from the deformed outline. */
export class BodyFrame {
  constructor(jelly) {
    this.outline = skinOver(jelly);
    this.spots = this.outline.filter((_, i) => i % DETAIL === 0);
    const head = headOf(jelly);
    this.headTop = head.top;
    this.headAngle = head.angle;

    // Best-fit linear map from the resting gumdrop to the current jelly.
    this.center = mul(jelly.reduce(add, [0, 0]), 1 / COUNT);
    let xx = 0, xy = 0, yx = 0, yy = 0;
    jelly.forEach((point, i) => {
      const [x, y] = sub(point, this.center), [rx, ry] = REST.centered[i];
      xx += x * rx; xy += x * ry; yx += y * rx; yy += y * ry;
    });
    const inverse = REST.inverse;
    this.axisX = [xx * inverse.xx + xy * inverse.xy, yx * inverse.xx + yy * inverse.xy];
    this.axisY = [xx * inverse.xy + xy * inverse.yy, yx * inverse.xy + yy * inverse.yy];
    this.stretchX = length(this.axisX);
    this.stretchY = length(this.axisY);
    this.tilt = Math.atan2(this.axisX[1], this.axisX[0]);

    const xs = this.outline.map((p) => p[0]), ys = this.outline.map((p) => p[1]);
    this.min = [Math.min(...xs), Math.min(...ys)];
    this.max = [Math.max(...xs), Math.max(...ys)];
  }

  /** Where a spot of the resting body has moved to. */
  map(rest) {
    const [x, y] = sub(rest, REST.center);
    return add(this.center, add(mul(this.axisX, x), mul(this.axisY, y)));
  }

  /** The ring around the body at the height of the resting outline's `restY`. */
  ring(restY) {
    const rest = REST.outline, half = rest.length / 2;
    const edge = (indices) => {
      for (const i of indices) {
        const next = (i + 1) % rest.length, a = rest[i][1], b = rest[next][1];
        if ((a - restY) * (b - restY) <= 0 && a !== b) return mixPt(this.outline[i], this.outline[next], (restY - a) / (b - a));
      }
      return this.headTop;
    };
    const order = Array.from({ length: half }, (_, i) => i);
    return new Ring(edge(order.map((i) => rest.length - 1 - i)), edge(order));
  }

  /** The ring around the body where it is widest. */
  get foot() {
    const widest = (side) => this.outline.reduce((best, point) => (point[0] * side > best[0] * side ? point : best));
    return new Ring(widest(-1), widest(1));
  }

  /** Where the head is just wide enough to fill something `halfWidth` across: how far down a hat slides. */
  seat(halfWidth) {
    const count = this.spots.length, last = 6;
    let above = new Ring(this.headTop, this.headTop);
    for (let i = 1; i <= last; i++) {
      const below = new Ring(this.spots[count - i], this.spots[i]);
      if (below.half >= halfWidth || i === last) {
        const t = below.half > above.half ? clamp((halfWidth - above.half) / (below.half - above.half), 0, 1) : 1;
        return new Ring(mixPt(above.left, below.left, t), mixPt(above.right, below.right, t));
      }
      above = below;
    }
    return above;
  }

  /** 1 on a head, 0 on a puddle, where a full-size hat would swallow the face. */
  get room() { return smoothstep(0.45, 0.8, this.stretchY); }
}
