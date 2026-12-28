import { add, clamp, length, mix, mixPt, mul, perp, polar, sub } from "./math.js";

// A small stand-in for SwiftUI's `Path` and `GraphicsContext`, so the art can follow the app's line by line.

/** A 2D transform. Chained calls apply to the drawing in reverse order, as on a canvas. */
export class Transform {
  constructor(m = [1, 0, 0, 1, 0, 0]) { this.m = m; }

  translate(x, y) {
    const [a, b, c, d, e, f] = this.m;
    return new Transform([a, b, c, d, a * x + c * y + e, b * x + d * y + f]);
  }

  rotate(angle) {
    const [a, b, c, d, e, f] = this.m, cos = Math.cos(angle), sin = Math.sin(angle);
    return new Transform([a * cos + c * sin, b * cos + d * sin, c * cos - a * sin, d * cos - b * sin, e, f]);
  }

  scale(x, y) {
    const [a, b, c, d, e, f] = this.m;
    return new Transform([a * x, b * x, c * y, d * y, e, f]);
  }

  apply([x, y]) {
    const [a, b, c, d, e, f] = this.m;
    return [a * x + c * y + e, b * x + d * y + f];
  }
}

const ARC = 0.5523;

export class Shape {
  /** Each part is a list of points: 1 moves or draws a line, 2 is a quadratic curve, 3 a cubic one. */
  parts = [];

  move(to) { this.parts.push(["M", to]); return this; }
  line(to) { this.parts.push(["L", to]); return this; }
  quad(to, control) { this.parts.push(["Q", control, to]); return this; }
  curve(to, control1, control2) { this.parts.push(["C", control1, control2, to]); return this; }
  close() { this.parts.push(["Z"]); return this; }
  join(other) { this.parts.push(...other.parts); return this; }

  /** Starts a new run of lines. */
  lines(points) {
    points.forEach((point, i) => (i === 0 ? this.move(point) : this.line(point)));
    return this;
  }

  /** Goes on from where the path is. */
  linesOn(points) {
    for (const point of points) this.line(point);
    return this;
  }

  static polygon(points) { return new Shape().lines(points).close(); }
  static polyline(points) { return new Shape().lines(points); }

  static ellipse([x, y], rx, ry = rx) {
    const kx = rx * ARC, ky = ry * ARC;
    return new Shape().move([x + rx, y])
      .curve([x, y + ry], [x + rx, y + ky], [x + kx, y + ry])
      .curve([x - rx, y], [x - kx, y + ry], [x - rx, y + ky])
      .curve([x, y - ry], [x - rx, y - ky], [x - kx, y - ry])
      .curve([x + rx, y], [x + kx, y - ry], [x + rx, y - ky])
      .close();
  }

  static roundedRect(x, y, width, height, radius) {
    const r = Math.min(radius, width / 2, height / 2), k = r * (1 - ARC), right = x + width, bottom = y + height;
    return new Shape().move([x + r, y]).line([right - r, y])
      .curve([right, y + r], [right - k, y], [right, y + k]).line([right, bottom - r])
      .curve([right - r, bottom], [right, bottom - k], [right - k, bottom]).line([x + r, bottom])
      .curve([x, bottom - r], [x + k, bottom], [x, bottom - k]).line([x, y + r])
      .curve([x + r, y], [x, y + k], [x + k, y]).close();
  }

  /** Catmull-Rom through every point, closed. */
  static smooth(points) {
    const count = points.length, shape = new Shape().move(points[0]);
    for (let i = 0; i < count; i++) {
      const previous = points[(i + count - 1) % count], start = points[i];
      const end = points[(i + 1) % count], next = points[(i + 2) % count];
      shape.curve(end, add(start, mul(sub(end, previous), 1 / 6)), sub(end, mul(sub(next, start), 1 / 6)));
    }
    return shape.close();
  }

  /** Bends evenly past the points from the first to the last, without passing through those between. */
  static bending(points) {
    const last = points[points.length - 1], shape = new Shape().move(points[0]);
    for (let i = 1; i < points.length; i++) {
      const start = points[i - 1], end = points[i], next = points[i + 1];
      const stop = next ? mul(add(add(start, mul(end, 4)), next), 1 / 6) : last;
      shape.curve(stop, mixPt(start, end, 1 / 3), mixPt(start, end, 2 / 3));
    }
    return shape;
  }

  static star(center, radius, inner = 0.5, turn = 0) {
    return Shape.polygon(Array.from({ length: 10 }, (_, i) =>
      add(center, polar(i % 2 ? radius * inner : radius, turn - Math.PI / 2 + (i * Math.PI) / 5))));
  }

  static heart([cx, cy], size) {
    const at = (x, y) => [cx + x * size, cy + y * size];
    return new Shape().move(at(0, 0.95))
      .curve(at(-0.55, -0.85), at(-1.5, 0.05), at(-1.15, -0.85))
      .curve(at(0, -0.45), at(-0.25, -0.85), at(-0.05, -0.65))
      .curve(at(0.55, -0.85), at(0.05, -0.65), at(0.25, -0.85))
      .curve(at(0, 0.95), at(1.15, -0.85), at(1.5, 0.05)).close();
  }

  /** The visible front of a thick, soft band: cloth plumps past the edge of the body where it turns away. */
  static wrapping(upper, lower, bulge) {
    const end = 0.2, { PI } = Math;
    const top = upper.arc(PI - end, end), bottom = lower.arc(end, PI - end);
    const corner = (a, b, side) => {
      const out = mul(sub(upper.right, upper.left), (bulge * side) / Math.max(upper.half * 2, 0.001));
      return [add(mixPt(a, b, 0.12), out), add(mixPt(a, b, 0.72), out)];
    };
    const right = corner(upper.right, lower.right, 1), left = corner(lower.left, upper.left, -1);
    return new Shape().lines(top).curve(bottom[0], right[0], right[1]).linesOn(bottom)
      .curve(top[0], mixPt(left[0], left[1], 0.1), left[1]).close();
  }

  transform(transform) {
    const shape = new Shape();
    shape.parts = this.parts.map(([kind, ...points]) => [kind, ...points.map((point) => transform.apply(point))]);
    return shape;
  }

  offset(dx, dy) { return this.transform(new Transform([1, 0, 0, 1, dx, dy])); }

  /** Points along the path, close enough together to measure it. */
  sample(steps = 8) {
    const points = [];
    let at = [0, 0];
    for (const [kind, a, b, c] of this.parts) {
      if (kind === "Z") continue;
      if (kind === "M" || kind === "L") { points.push(a); at = a; continue; }
      const start = at;
      for (let i = 1; i <= steps; i++) {
        const t = i / steps, u = 1 - t;
        points.push(kind === "Q"
          ? [0, 1].map((k) => u * u * start[k] + 2 * u * t * a[k] + t * t * b[k])
          : [0, 1].map((k) => u * u * u * start[k] + 3 * u * u * t * a[k] + 3 * u * t * t * b[k] + t * t * t * c[k]));
      }
      at = kind === "Q" ? b : c;
    }
    return points;
  }

  get bounds() {
    if (!this.box) {
      const points = this.sample(), xs = points.map((p) => p[0]), ys = points.map((p) => p[1]);
      const x = Math.min(...xs), y = Math.min(...ys), right = Math.max(...xs), bottom = Math.max(...ys);
      this.box = { x, y, right, bottom, width: right - x, height: bottom - y, midX: (x + right) / 2, midY: (y + bottom) / 2 };
    }
    return this.box;
  }

  get path() {
    if (!this.cached) {
      const path = new Path2D();
      for (const [kind, a, b, c] of this.parts) {
        if (kind === "M") path.moveTo(a[0], a[1]);
        else if (kind === "L") path.lineTo(a[0], a[1]);
        else if (kind === "Q") path.quadraticCurveTo(a[0], a[1], b[0], b[1]);
        else if (kind === "C") path.bezierCurveTo(a[0], a[1], b[0], b[1], c[0], c[1]);
        else path.closePath();
      }
      this.cached = path;
    }
    return this.cached;
  }
}

/**
 * A level circle around the slime. We look down on it a little, so it shows as a flat ellipse:
 * the front half dips below its middle, the back half rises behind the goo.
 */
export class Ring {
  static tip = 0.2;

  constructor(left, right, tip = Ring.tip) { Object.assign(this, { left, right, tip }); }
  static around(center, half) { return new Ring(sub(center, [half, 0]), add(center, [half, 0])); }

  get center() { return mixPt(this.left, this.right, 0.5); }
  get half() { return length(sub(this.right, this.left)) / 2; }
  get angle() { return Math.atan2(this.right[1] - this.left[1], this.right[0] - this.left[0]); }

  /** `turn` 0 is the right edge, π/2 the front, π the left edge, 3π/2 the back. */
  point(turn) {
    const across = mul(sub(this.right, this.left), 0.5);
    return add(add(this.center, mul(across, Math.cos(turn))), mul(perp(across), this.tip * Math.sin(turn)));
  }

  grown(growth, drop = 0) {
    const across = sub(this.right, this.left), size = Math.max(length(across), 0.001);
    const out = mul(across, growth / size), down = mul(perp(across), drop / size);
    return new Ring(add(sub(this.left, out), down), add(add(this.right, out), down), this.tip);
  }

  arc(start, end, steps = 24) {
    return Array.from({ length: steps + 1 }, (_, i) => this.point(mix(start, end, i / steps)));
  }

  get front() { return this.arc(Math.PI, 0); }
  get back() { return this.arc(Math.PI, 2 * Math.PI); }
}

// MARK: Colour

export const WHITE = [1, 1, 1];
export const blend = (a, b, t) => [mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t)];
export const css = (tone, alpha = 1) =>
  `rgba(${Math.round(tone[0] * 255)},${Math.round(tone[1] * 255)},${Math.round(tone[2] * 255)},${clamp(alpha, 0, 1).toFixed(3)})`;

/** `light` and `deep` give the hue; only part of the way there is used, to keep forms nearly flat. */
export const material = (light, base, deep) => ({ light: blend(base, light, 0.4), base, deep: blend(base, deep, 0.5) });

export const Material = {
  gold: material([1, 0.93, 0.52], [1, 0.76, 0.16], [0.9, 0.47, 0.05]),
  ruby: material([1, 0.55, 0.55], [0.96, 0.2, 0.3], [0.7, 0.04, 0.24]),
  rose: material([1, 0.68, 0.8], [1, 0.33, 0.55], [0.82, 0.1, 0.42]),
  ocean: material([0.42, 0.68, 1], [0.16, 0.42, 0.9], [0.1, 0.2, 0.62]),
  midnight: material([0.42, 0.42, 0.86], [0.24, 0.22, 0.6], [0.12, 0.09, 0.36]),
  cream: material([1, 1, 0.98], [1, 0.94, 0.85], [0.9, 0.72, 0.62]),
  leaf: material([0.72, 0.95, 0.42], [0.34, 0.78, 0.27], [0.08, 0.52, 0.28]),
  coal: material([0.42, 0.4, 0.56], [0.19, 0.17, 0.29], [0.08, 0.06, 0.16]),
  cocoa: material([0.8, 0.48, 0.3], [0.5, 0.24, 0.15], [0.3, 0.1, 0.09]),
};

/** The three colours of a material, for a gradient. */
export const lit = (m) => [css(m.light), css(m.base), css(m.deep)];

// MARK: Brushes

/** Colours spaced evenly, or `[location, colour]` pairs. */
function withStops(gradient, colors) {
  colors.forEach((stop, i) => Array.isArray(stop)
    ? gradient.addColorStop(clamp(stop[0], 0, 1), stop[1])
    : gradient.addColorStop(colors.length > 1 ? i / (colors.length - 1) : 0, stop));
  return gradient;
}

export const linear = (ctx, colors, from, to) =>
  withStops(ctx.createLinearGradient(from[0], from[1], to[0], to[1]), colors);
export const radial = (ctx, colors, center, radius) =>
  withStops(ctx.createRadialGradient(center[0], center[1], 0, center[0], center[1], radius), colors);

export function fill(ctx, shape, style) {
  ctx.fillStyle = style;
  ctx.fill(shape.path);
}

export function stroke(ctx, shape, style, width, cap = "round") {
  ctx.strokeStyle = style;
  ctx.lineWidth = width;
  ctx.lineCap = cap;
  ctx.lineJoin = "round";
  ctx.stroke(shape.path);
}

/** Draws with the origin moved, turned and scaled. */
export function at(ctx, origin, angle, scale, draw) {
  ctx.save();
  ctx.translate(origin[0], origin[1]);
  if (angle) ctx.rotate(angle);
  if (scale) ctx.scale(scale[0], scale[1]);
  draw();
  ctx.restore();
}

export function inside(ctx, shape, draw, rule = "nonzero") {
  ctx.save();
  ctx.clip(shape.path, rule);
  draw();
  ctx.restore();
}

/** Soft-edged ellipse. */
export function glow(ctx, tone, alpha, center, rx, ry, core = 0) {
  at(ctx, center, 0, [1, ry / rx], () => fill(ctx, Shape.ellipse([0, 0], rx), radial(ctx, [
    [0, css(tone, alpha)], [core, css(tone, alpha)],
    [core + (1 - core) * 0.45, css(tone, alpha * 0.45)], [1, css(tone, 0)],
  ], [0, 0], rx)));
}

/** Share of full strength at which everything is shaded. Low: the look is nearly flat. */
const SHADING = 0.35;

/** The soft shade a thing with this edge casts on the goo below it, built out of nested strokes. */
export function shade(ctx, edge, tone, alpha, { drop = [1.5, 3.5], width = 14, steps = 6 } = {}) {
  const shifted = drop[0] || drop[1] ? edge.offset(drop[0], drop[1]) : edge, style = css(tone, (alpha * SHADING) / steps);
  for (let step = 1; step <= steps; step++) stroke(ctx, shifted, style, width * Math.pow(step / steps, 1.4));
}

/** Darkens what turns away from us on something wrapped around `ring`, more so away from the light. */
export function roundOff(ctx, shape, ring, m) {
  fill(ctx, shape, linear(ctx, [
    [0, css(m.deep, 0.55 * SHADING)], [0.2, css(m.deep, 0)], [0.6, css(m.deep, 0)], [1, css(m.deep, 0.8 * SHADING)],
  ], ring.left, ring.right));
}

/** A thick band around the body: lit along its upper side, turning under at the lower one. */
export function fillBand(ctx, band, upper, lower, m) {
  fill(ctx, band, css(m.base));
  inside(ctx, band, () => {
    const low = lower.front;
    const bright = upper.front.map((a, i) => mixPt(a, low[i], 0.22));
    shade(ctx, Shape.polyline(bright), m.light, 0.9, { drop: [0, 0], width: 13 });
    shade(ctx, Shape.polyline(low), m.deep, 0.8, { drop: [0, 1], width: 11 });
  });
}

export function ball(ctx, center, radius, m) {
  const [x, y] = center;
  fill(ctx, Shape.ellipse(center, radius), radial(ctx, lit(m), [x - radius * 0.35, y - radius * 0.45], radius * 1.6));
  fill(ctx, Shape.ellipse([x - radius * 0.35, y - radius * 0.42], radius * 0.28, radius * 0.22), css(WHITE, 0.35));
}

/** Fluffy pompom: a ring of tufts around a ball. */
export function pompom(ctx, center, radius, m) {
  fill(ctx, Shape.ellipse(center, radius * 0.85), css(m.base));
  for (let i = 0; i < 11; i++) {
    const tuft = polar(radius * 0.74, (i / 11) * 2 * Math.PI);
    fill(ctx, Shape.ellipse(add(center, tuft), radius * 0.38), css(blend(m.base, m.deep, 0.35 + (0.45 * tuft[1]) / radius)));
  }
  glow(ctx, m.light, 1, add(center, [-radius * 0.2, -radius * 0.25]), radius * 0.85, radius * 0.85, 0.25);
}
