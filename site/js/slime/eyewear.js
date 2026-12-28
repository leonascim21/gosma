import {
  Material, Ring, Shape, Transform, WHITE, ball, blend, css, fill, inside, linear, lit, material, radial, shade, stroke,
} from "./draw.js";
import { add, clamp, mix } from "./math.js";

const { PI } = Math;
export const EYE_SPACING = 22;
const LENS = 15.7;
/** Lenses sit a touch outside the eyes, which leaves the bridge room. */
const REACH = EYE_SPACING + 0.9;

const shadeLens = new Shape().move([-13, -10.5]).curve([14, -12.5], [-5, -12], [6, -13]).curve([17.5, -8.5], [17, -12.3], [18, -11])
  .curve([3, 12.5], [16.5, 4], [12.5, 12.5]).curve([-14.5, -6], [-8, 12.5], [-13.5, 4]).curve([-13, -10.5], [-14.9, -8.6], [-14.8, -10.2]).close();
/** Plumper than a playing-card heart, to leave the eye room. */
const heartLens = new Shape().move([0, 17.5]).curve([9, -17], [17, 9.5], [25, -16.5]).curve([0, -12.5], [4.5, -17], [1.2, -15])
  .curve([-9, -17], [-1.2, -15], [-4.5, -17]).curve([0, 17.5], [-25, -16.5], [-17, 9.5]).close();
const patch = new Shape().move([-12, -12]).curve([13, -13], [-5, -15], [6, -15.5]).curve([1, 16], [20, -10], [14.5, 16])
  .curve([-12, -12], [-12.5, 16], [-20, -9]).close();

/** Draws eyewear in face space (origin between the eyes), held by the head it goes around. */
export class EyewearArt {
  constructor(kind, facing, outline, tones) {
    Object.assign(this, { kind, facing, outline, tones });
    this.head = Shape.smooth(outline);
    this.ring = this.ringAt(-14, -14).grown(2.5);
    this.lens = { sunglasses: shadeLens, heartGlasses: heartLens }[kind] ?? Shape.ellipse([0, 0], LENS);
  }

  edge(side, y) {
    let reach = -Infinity;
    this.outline.forEach((a, i) => {
      const b = this.outline[(i + 1) % this.outline.length];
      if ((a[1] - y) * (b[1] - y) <= 0 && a[1] !== b[1]) reach = Math.max(reach, mix(a[0], b[0], (y - a[1]) / (b[1] - a[1])) * side);
    });
    return Number.isFinite(reach) ? [reach * side, y] : this.outline[0];
  }

  /** The ring that leaves sight at the given heights of the left and right edge. */
  ringAt(left, right) { return new Ring(this.edge(-1, left), this.edge(1, right)); }

  /** From lens space (x points away from the nose) to the front of the face, turned with the head's curve. */
  placement(side) {
    const { ring, facing } = this, x = side * REACH * (1 - 0.05 * Math.abs(facing)) + facing;
    const across = clamp((x - ring.center[0]) / ring.half, -0.8, 0.8), front = Math.sqrt(1 - across * across);
    return new Transform().translate(x, -1.2).rotate(((-ring.tip * across) / front) * 0.8).scale(side * mix(1, front, 0.35), 1);
  }

  placed(side) { return this.lens.transform(this.placement(side)); }

  /** The arms, from the hinges along the head to where it turns away. */
  get temples() {
    const path = new Shape(), { ring } = this;
    for (const side of [-1, 1]) {
      const hinge = this.placement(side).apply([this.kind === "heartGlasses" ? 19 : 16.5, -6]);
      const turn = Math.acos(clamp((hinge[0] - ring.center[0]) / ring.half, -1, 1)), end = side > 0 ? 0 : PI;
      if (side * (ring.point(end)[0] - hinge[0]) > 0) path.lines(ring.arc(turn, end, 16));
    }
    return path;
  }

  // MARK: On the goo

  /** The shade on the goo, to go under the eyes. */
  drawContact(ctx) {
    const { deep, light } = this.tones;
    inside(ctx, this.head, () => {
      if (this.kind === "monocle") {
        const rim = this.placed(1);
        shade(ctx, rim, deep, 0.8, { drop: [2, 4], width: 13 });
        // It is pressed into the goo, which plumps up around the lower side and catches the light.
        shade(ctx, Shape.ellipse([1, 1.5], LENS + 1).transform(this.placement(1)), light, 0.6, { drop: [0, 0], width: 5.5 });
        shade(ctx, this.chain, deep, 0.8, { drop: [1, 2], width: 5 });
        this.drawGlass(ctx, rim);
      } else if (this.kind === "eyepatch") {
        shade(ctx, Shape.polyline(this.strap.front), deep, 0.8, { drop: [0.5, 2.5], width: 9 });
        shade(ctx, patch.transform(this.patchPlacement), deep, 0.8, { drop: [1.5, 3], width: 8 });
      } else {
        const rims = [this.placed(-1), this.placed(1)], edge = this.temples.join(rims[0]).join(rims[1]);
        shade(ctx, edge, deep, 0.8, { width: 10 });
        for (const rim of rims) this.drawGlass(ctx, rim);
      }
    });
  }

  /** The glass itself lies under the eyes, so they stay crisp behind it. */
  drawGlass(ctx, lens) {
    fill(ctx, lens, this.kind === "heartGlasses" ? css([1, 0.5, 0.68], 0.85) : css(WHITE, 0.22));
    this.gleam(ctx, lens, 0.6);
  }

  /** One soft reflection, from the upper left of the glass down to a clean curve. */
  gleam(ctx, lens, strength) {
    const box = lens.bounds;
    inside(ctx, lens, () => fill(ctx, Shape.ellipse([box.x + 1, box.y + 1], box.width * 0.6, box.height * 0.62),
      linear(ctx, [css(WHITE, strength * 0.4), css(WHITE, strength * 0.1)], [box.x + 3, box.y + 3], [box.midX, box.midY + 1])));
  }

  // MARK: Frames

  draw(ctx) {
    if (this.kind === "monocle") this.drawMonocle(ctx);
    else if (this.kind === "eyepatch") this.drawEyepatch(ctx);
    else this.drawGlasses(ctx);
  }

  /** A rounded bar, lit from the upper left, with the goo's colour coming back up from below. */
  tube(ctx, path, width, m) {
    const box = path.bounds, start = [box.x, box.y], end = [box.right, box.bottom], dark = blend(m.deep, m.base, 0.4);
    const line = (share, shift, near, far) =>
      stroke(ctx, path.offset(shift * width * 0.8, shift * width), linear(ctx, [near, far], start, end), width * share);
    line(1, 0, css(dark), css(blend(dark, m.deep, 0.6)));
    line(0.34, 0.27, css(this.tones.base, 0.15), css(this.tones.base, 0.45));
    for (let i = 1; i <= 5; i++) {
      const height = i / 5;
      line(0.92 - 0.74 * height, -0.04 - 0.16 * height, css(blend(m.base, m.light, height), 0.55), css(blend(dark, m.base, height), 0.55));
    }
    stroke(ctx, path.offset(-0.18 * width, -0.22 * width), linear(ctx, [[0, css(WHITE, 0.32)], [0.42, css(WHITE, 0)]], start, end), width * 0.17);
  }

  bridge(inner, y, rise) {
    const left = this.placement(-1).apply([-inner, y]), right = this.placement(1).apply([-inner, y]);
    return new Shape().move(left).quad(right, [(left[0] + right[0]) / 2, (left[1] + right[1]) / 2 - rise]);
  }

  drawGlasses(ctx) {
    const { frame, arm, bridge, bar, rim } = {
      roundGlasses: { frame: material([0.95, 0.62, 0.36], [0.55, 0.26, 0.15], [0.28, 0.1, 0.09]), arm: 4.4, bridge: [15.5, -4, 7], bar: 4.4, rim: 5 },
      sunglasses: { frame: Material.coal, arm: 5, bridge: [13.5, -7, 3], bar: 5.4, rim: 4.6 },
      heartGlasses: { frame: Material.rose, arm: 4.4, bridge: [19, -5, 3.5], bar: 4.4, rim: 4.8 },
    }[this.kind];
    inside(ctx, this.head, () => { const arms = this.temples; if (arms.parts.length) this.tube(ctx, arms, arm, frame); });
    this.tube(ctx, this.bridge(...bridge), bar, frame);
    for (const side of [-1, 1]) {
      const lens = this.placed(side), box = lens.bounds;
      if (this.kind === "sunglasses") fill(ctx, lens, linear(ctx, [css([0.07, 0.05, 0.14]), css([0.3, 0.25, 0.46])], [0, box.y], [0, box.bottom]));
      if (this.kind === "heartGlasses") fill(ctx, lens, css(frame.base, 0.14));
      this.gleam(ctx, lens, this.kind === "sunglasses" ? 0.85 : 0.2);
      this.tube(ctx, lens, rim, frame);
    }
  }

  // MARK: Monocle

  /** From the rim down across the cheek and around the side, always the same length. */
  get chain() {
    const start = this.placement(1).apply([11.5, 12.5]), end = add(this.edge(1, 14), [2, 0]);
    const sag = clamp(46 - (end[0] - start[0]), 12, 34);
    return new Shape().move(start).curve(end, [mix(start[0], end[0], 0.15), start[1] + sag], [mix(start[0], end[0], 0.7), end[1] + sag]);
  }

  drawMonocle(ctx) {
    // Deeper in the shade than other gold, or it gets lost on yellow goo.
    const gold = material(Material.gold.light, Material.gold.base, [0.74, 0.34, 0.02]), lens = this.placed(1);
    inside(ctx, this.head, () => {
      ctx.setLineDash([0.1, 3.1]);
      for (const [width, tone, shift] of [[3, gold.deep, 0], [2.2, gold.base, -0.2], [1, gold.light, -0.5]]) {
        stroke(ctx, this.chain.offset(shift, shift), css(tone), width);
      }
    });
    this.gleam(ctx, lens, 0.2);
    this.tube(ctx, lens, 5, gold);
    ball(ctx, this.placement(1).apply([11.5, 12.5]), 2.8, gold);
  }

  // MARK: Eyepatch

  /** Tilted around the head: low past the patch, clear of the open eye even when it looks up. */
  get strap() {
    const top = Math.min(0, ...this.outline.map((point) => point[1])), ring = this.ringAt(-8, Math.max(-31, top * 0.76)).grown(2.5);
    ring.tip = 0.12;
    return ring;
  }

  get patchPlacement() { return this.placement(-1).scale(-1, 1).rotate(-0.08); }

  drawEyepatch(ctx) {
    const { coal: leather, rose } = Material;
    inside(ctx, this.head, () => this.tube(ctx, Shape.polyline(this.strap.front), 4.6, leather));
    ctx.save();
    ctx.transform(...this.patchPlacement.m);
    fill(ctx, patch, radial(ctx, lit(leather), [-6, -9], 30));
    inside(ctx, patch, () => {
      const edge = patch.offset(-1, -1.5);
      for (let i = 1; i <= 6; i++) stroke(ctx, edge, css(leather.deep, 0.8 / 6), 9 * Math.pow(i / 6, 1.4));
    });
    ctx.setLineDash([2.4, 2.93]);
    stroke(ctx, patch.transform(new Transform().scale(0.8, 0.8)), css(blend(leather.light, WHITE, 0.3), 0.8), 1.2);
    ctx.setLineDash([]);
    fill(ctx, Shape.heart([0.2, 0.9], 5.6), css(leather.deep, 0.8));
    fill(ctx, Shape.heart([0, 0], 5.6), linear(ctx, lit(rose), [-4, -7], [4, 9]));
    ctx.restore();
  }
}
