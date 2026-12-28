import {
  Material, Ring, Shape, Transform, WHITE, at, blend, css, fill, fillBand, glow, inside, linear, lit, radial, roundOff, shade, stroke,
} from "./draw.js";
import { add, clamp, length, mix, mixPt, mul, rotate, smoothstep, sub } from "./math.js";

const { PI } = Math;
const FRONT = PI / 2;

/** A strip lying around the body between two rings. */
class Band {
  /** Something heavy at the turn `front` can pull it down there, into a V. */
  front = FRONT;
  pull = 0;

  constructor(upper, lower) { Object.assign(this, { upper, lower }); }

  /** `turn` as on a `Ring`; `height` 0 is the upper edge, 1 the lower. */
  point(turn, height) {
    const across = Math.cos(turn), peak = Math.cos(this.front);
    const slack = across > peak ? (across - peak) / (1 - peak) : (peak - across) / (1 + peak);
    return add(mixPt(this.upper.point(turn), this.lower.point(turn), height), rotate([0, this.pull * (1 - slack)], this.upper.angle));
  }

  points(height, start, end) { return Array.from({ length: 25 }, (_, i) => this.point(mix(start, end, i / 24), height)); }
  line(height, start = PI, end = 0) { return Shape.polyline(this.points(height, start, end)); }

  /** All that shows of it, rounding the sides of the goo and standing `bulge` proud of them. */
  outline(bulge = 0) {
    const end = 0.22, out = mul(sub(this.upper.right, this.upper.left), bulge / Math.max(this.upper.half * 2, 0.001));
    return this.line(0, PI - end, end)
      .curve(this.point(end, 1), add(this.point(0, 0.15), out), add(this.point(0, 0.75), out))
      .linesOn(this.points(1, end, PI - end))
      .curve(this.point(PI - end, 0), sub(this.point(PI, 0.75), out), sub(this.point(PI, 0.15), out)).close();
  }

  /** Part of the strip, between two turns and two heights. `slant` turns its lower edge further. */
  strip(start, end, low = 0, high = 1, slant = 0) {
    return Shape.polygon([...this.points(low, start, end), ...this.points(high, start + slant, end + slant).reverse()]);
  }
}

/** Neckwear around the slime's "neck", the ring of goo just under the smile. */
class Neckwear {
  constructor(frame, tones, chin, facing, sway) {
    this.frame = frame;
    this.tones = tones;
    /** 0 standing, 1 melted to a puddle. */
    this.melt = 1 - smoothstep(0.44, 0.66, frame.stretchY);
    // The tongue lolls out below the mouth.
    this.chin = chin + 6.5 * this.melt;
    this.sway = sway * (1 - this.melt);
    this.squash = clamp(frame.stretchY, 0.7, 1.08);
    this.floor = Math.min(frame.max[1], frame.spots[frame.spots.length / 2][1] + 1) + 2 * this.melt;
    this.front = mix(FRONT - 0.14 * facing, 1, this.melt);
  }

  /** Things that hang shrink a touch with a squashed body, which has less belly to hang against. */
  get hangingSize() { return mix(0.45 + 0.55 * Math.min(this.squash, 1), 0.86, this.melt); }

  /** Cloth around the neck from the resting height `restY` down, clear of the chin and off the floor. */
  band(restY, thickness, growth, gap = 5) {
    const { frame, melt, chin, floor } = this, dip = (ring) => ring.point(FRONT)[1];
    // A puddle has no room to spare below its tongue.
    gap = mix(gap, 2, melt);
    const ringAt = (y) => frame.ring(y).grown(growth);
    // It slides down the goo rather than covering the mouth.
    const height = Math.min(restY + Math.max(0, chin + gap - dip(ringAt(restY))), -18);
    // A puddle has no neck: there it lies around the foot.
    const foot = frame.foot.grown(growth), flat = thickness * 0.68;
    const melted = (ring, drop) => {
      const low = foot.grown(0, drop);
      return new Ring(mixPt(ring.left, low.left, melt), mixPt(ring.right, low.right, melt), mix(Ring.tip * Math.min(frame.stretchY, 1), 0.05, melt));
    };
    const upper = melted(ringAt(height), -flat / 2);
    let lower = melted(ringAt(height + thickness), flat / 2);
    // Where the goo caves in below, cloth hangs straight down instead of folding to a point.
    lower = new Ring([Math.min(lower.left[0], upper.left[0] + 1), lower.left[1]], [Math.max(lower.right[0], upper.right[0] - 1), lower.right[1]], lower.tip);
    const tall = dip(lower) - dip(upper), start = Math.max(dip(upper), chin + gap);
    const bottom = Math.min(start + tall, floor), top = Math.min(start, bottom - tall * 0.7);
    upper.tip += (top - dip(upper)) / Math.max(upper.half, 1);
    lower.tip += (bottom - dip(lower)) / Math.max(lower.half, 1);
    return new Band(upper, lower);
  }

  /** A slim, slightly padded collar. `load` is the outline of what hangs in front of it, for its shade. */
  drawCollar(ctx, band, m, load) {
    const strap = band.outline(1);
    fill(ctx, strap, css(m.base));
    inside(ctx, strap, () => {
      shade(ctx, band.line(0.3), m.light, 0.75, { drop: [0, 0], width: 5, steps: 8 });
      shade(ctx, band.line(1), m.deep, 0.85, { drop: [0, 0], width: 6, steps: 8 });
      roundOff(ctx, strap, band.lower.grown(2), m);
      shade(ctx, load, m.deep, 0.7, { drop: [0.8, 0.8], width: 7 });
      this.reflect(ctx, band.line(1));
    });
  }

  /** The goo throws a little of its colour back up. */
  reflect(ctx, edge, width = 4) { shade(ctx, edge, this.tones.base, 0.35, { drop: [0, 0.5], width }); }

  /** A gold loop closed around the band at `spot`, for something to hang from. */
  drawLoop(ctx, band, spot) {
    const top = band.point(spot, 0), bottom = band.point(spot, 1), reach = length(sub(bottom, top)) / 2 + 1.2, half = 2.7;
    at(ctx, mixPt(top, bottom, 0.5), band.upper.angle, null, () => {
      fill(ctx, Shape.roundedRect(-half, -reach, half * 2, reach * 2, half), linear(ctx, lit(Material.gold), [-half, -reach], [half * 1.2, reach * 0.8]));
      stroke(ctx, Shape.polyline([[-0.8, 2.6 - reach], [-0.8, reach - 4]]), css(WHITE, 0.28), 1.1);
    });
  }
}

class Bowtie extends Neckwear {
  /** One puffed-out loop, gathered at the knot. */
  static wing(side) {
    return new Shape().move([1, -3.4]).curve([16.5, -12.6], [5, -4.2], [9.5, -11.4]).curve([25.6, -5], [22.4, -13.6], [26.2, -10.4])
      .curve([25.6, 5], [25.2, -1.6], [25.2, 1.6]).curve([16.5, 12.6], [26.2, 10.4], [22.4, 13.6]).curve([1, 3.4], [9.5, 11.4], [5, 4.2])
      .close().transform(new Transform().scale(side, 1));
  }

  draw(ctx, body) {
    const { tones, squash, melt } = this, satin = Material.ocean, band = this.band(-40, 7, 1.2, 9);
    const spot = band.point(this.front, 0.5), center = [spot[0], Math.min(spot[1], this.floor + melt - 12.5 * squash)];
    const angle = this.sway * 0.35 + mix(this.frame.tilt * 0.5, -0.06, melt);
    const bow = Bowtie.wing(-1).join(Bowtie.wing(1)).transform(new Transform().translate(...center).rotate(angle).scale(1, squash));
    inside(ctx, body, () => {
      shade(ctx, band.line(1), tones.deep, 0.7, { drop: [1, 2.5], width: 10 });
      shade(ctx, bow, tones.deep, 0.6, { drop: [1.5, 3], width: 9 });
    });
    this.drawCollar(ctx, band, satin, bow);
    at(ctx, center, angle, [1, squash], () => {
      for (const side of [-1, 1]) this.drawWing(ctx, side, satin);
      const knot = new Shape().move([-4.6, -5.5]).quad([4.6, -5.5], [0, -8.2]).quad([4.6, 5.5], [7, 0])
        .quad([-4.6, 5.5], [0, 8.2]).quad([-4.6, -5.5], [-7, 0]).close();
      fill(ctx, knot, radial(ctx, lit(satin), [-2, -3], 13));
      inside(ctx, knot, () => {
        for (const x of [-1.8, 2.2]) stroke(ctx, new Shape().move([x, -7]).quad([x, 7], [x * 1.9, 0]), css(satin.deep, 0.35), 1.1);
      });
    });
  }

  drawWing(ctx, side, satin) {
    const wing = Bowtie.wing(side);
    fill(ctx, wing, linear(ctx, lit(satin), [side * 13 - 6, -15], [side * 13 + 4, 15]));
    inside(ctx, wing, () => {
      // Light catches the swell; folds run out from the knot and fade.
      at(ctx, [side * 16, -7.5], side * -0.2, null, () => glow(ctx, satin.light, 0.95, [0, 0], 9.5, 5, 0.1));
      for (const [x, y] of [[12.8, -6.6], [21.4, -6.4], [17.6, 0.4], [13, 7], [21.6, 7]]) {
        fill(ctx, Shape.ellipse([x * side, y], 1.8), css(WHITE, y > 5 ? 0.8 : 0.95));
      }
      glow(ctx, satin.deep, 0.9, [side * 3, 0.5], 9.5, 8.5, 0.25);
      for (const [x, y] of [[13.5, -3.2], [13.5, 4]]) {
        stroke(ctx, new Shape().move([side * 4, y * 0.3]).quad([side * x, y], [side * 9, y * 0.4]),
          linear(ctx, [css(satin.deep), css(satin.deep, 0)], [side * 5, 0], [side * 13.5, 0]), 1.8);
      }
      shade(ctx, wing, satin.deep, 0.4, { drop: [-0.8, -1.2], width: 5 });
    });
  }
}

class Scarf extends Neckwear {
  /** One end of the scarf, hanging from the knot at the origin. */
  static tail = new Shape().move([-5, 2]).quad([-7.5, 27], [-7.5, 14]).quad([7.5, 27], [0, 28.5]).quad([5, 2], [7.5, 14]).close();

  draw(ctx, body) {
    const { tones, melt, floor, squash } = this, wool = Material.ruby, band = this.band(-41, 14.5, 3.5);
    const spot = band.point(this.front - mix(0.55, 0.1, melt), 0.5), knot = [spot[0], Math.min(spot[1], floor - 11 * squash)];
    // Long ends hang down; with the floor close they fan out, and beside a puddle they lie along it.
    const lie = Math.max(melt, 0.7 * (1 - smoothstep(14, 25, floor - knot[1])));
    const tails = [[0.4, 0.88], [-0.12, 1]].map(([rest, size]) => {
      const angle = rest - this.sway * 0.6, room = (floor - knot[1] - 1 - 7.5 * Math.abs(Math.sin(angle))) / Math.cos(angle);
      return [mix(angle, angle > 0 ? 1.5 : -1.5, lie), mixPt([1, Math.min(squash * size, room / 32)], [0.6, 0.85 * size], lie)];
    });
    inside(ctx, body, () => {
      shade(ctx, band.line(1), tones.deep, 0.75);
      for (const [angle, scale] of tails) at(ctx, knot, angle, scale, () => shade(ctx, Scarf.tail, tones.deep, 0.45, { width: 9 }));
    });
    const wrap = Shape.wrapping(band.upper, band.lower, 4);
    this.drawWrap(ctx, band, wrap, wool);
    inside(ctx, wrap, () => glow(ctx, wool.deep, 0.45, add(knot, [1, 1]), 15, 13 * squash, 0.4));
    for (const [angle, scale] of tails) at(ctx, knot, angle, scale, () => this.drawTail(ctx, wool));
    at(ctx, knot, -0.12 - this.sway * 0.3, [1, squash], () => this.drawKnot(ctx, wool));
  }

  drawWrap(ctx, band, wrap, wool) {
    const { cream } = Material;
    fillBand(ctx, wrap, band.upper, band.lower, wool);
    inside(ctx, wrap, () => {
      roundOff(ctx, wrap, band.lower.grown(4), wool);
      for (let i = 0; i < 7; i++) {
        const turn = ((i + 0.35) / 7) * PI, away = Math.abs(Math.cos(turn + 0.13)) ** 3 * (turn < FRONT ? 0.95 : 0.6);
        fill(ctx, band.strip(turn + 0.17, turn, -0.1, 1.1, mix(0.09, 0.03, this.melt)), css(blend(cream.base, cream.deep, away)));
      }
      shade(ctx, band.line(1), wool.deep, 0.45, { drop: [0, 0], width: 11 });
      this.reflect(ctx, band.line(1));
    });
  }

  /** The end wound once over the scarf and tucked under: a plump loop, creased where it is pulled tight. */
  drawKnot(ctx, wool) {
    const knot = new Shape().move([-7, -10.4]).curve([7.5, -10.2], [-3, -12.2], [3.5, -12.2]).curve([6.8, 8.8], [13.5, -7], [11, 5])
      .curve([-6.8, 8.8], [3.5, 11.6], [-3.5, 11.6]).curve([-7, -10.4], [-11, 5], [-13.5, -7]).close();
    fill(ctx, knot, radial(ctx, lit(wool), [-5, -6], 22));
    inside(ctx, knot, () => {
      for (const [top, bow, bottom] of [[[-3.5, -13], [-6.5, -1], [-2, 12]], [[4.5, -13], [6.5, -1], [2.8, 12]]]) {
        const fold = new Shape().move(top).quad(bottom, bow);
        for (const [width, strength] of [[4.2, 0.22], [2.6, 0.3], [1.2, 0.45]]) {
          stroke(ctx, fold, linear(ctx, [css(wool.deep, strength * 0.35), css(wool.deep, strength)], top, bottom), width, "butt");
        }
      }
      shade(ctx, Shape.polyline([[-7, 12], [8, 12]]), wool.deep, 0.5, { drop: [0, 0], width: 9 });
    });
  }

  drawTail(ctx, wool) {
    const { tail } = Scarf;
    for (let x = -6; x <= 6; x += 3) stroke(ctx, Shape.polyline([[x, 25], [x * 1.06, 30.7]]), css(blend(wool.deep, wool.base, 0.35)), 2.4);
    fill(ctx, tail, linear(ctx, [css(wool.deep), css(wool.base), css(wool.base)], [0, 3], [0, 27]));
    inside(ctx, tail, () => {
      ctx.fillStyle = css(Material.cream.base);
      ctx.fillRect(-10, 17, 20, 5);
      fill(ctx, tail, linear(ctx, [css(WHITE, 0.07), css(WHITE, 0), css(wool.deep, 0.3)], [-8, 0], [8, 0]));
    });
  }
}

class Medal extends Neckwear {
  draw(ctx, body) {
    const { tones, melt, front, floor, chin } = this, ribbon = Material.ocean, radius = 11, drop = [0, radius + mix(3.6, 1.2, melt)];
    // Tipped over onto the floor beside a puddle, seen flatter.
    const turn = mix(this.sway * 0.6 + this.frame.tilt * 0.5, -1.35, melt), size = this.hangingSize, scale = [size, mix(1, 0.62, melt) * size];
    // Only the point of the V hangs near the mouth, so the rest may stay up.
    const band = this.band(-48.5, 7.5, 0.9, -14);
    band.front = front;
    const disc = rotate(drop, turn), lowest = floor + mix(-1.5, 2, melt) - (disc[1] + radius + 2) * scale[1];
    band.pull = Math.max(Math.min(lowest - band.point(front, 0.5)[1], 24), (chin + 3 - band.point(front, 0)[1]) * (1 - melt), 0);
    const spot = band.point(front, 0.5), hook = [spot[0], Math.min(spot[1], lowest)];
    inside(ctx, body, () => {
      shade(ctx, band.line(1), tones.deep, 0.6, { drop: [1, 2], width: 8 });
      at(ctx, hook, 0, scale, () => shade(ctx, Shape.ellipse(disc, radius), tones.deep, 0.65, { drop: [2, 2.5], width: 9 }));
    });
    this.drawRibbon(ctx, band, ribbon);
    at(ctx, hook, 0, scale, () => at(ctx, disc, 0, null, () => this.drawDisc(ctx, radius, turn)));
    this.drawLoop(ctx, band, front);
  }

  drawRibbon(ctx, band, ribbon) {
    const { front } = this, light = css(Material.cream.light), dusk = css([0.68, 0.74, 0.93]);
    inside(ctx, band.outline(), () => {
      // The far strap first; the near one crosses over it above the medal.
      for (const [start, end] of [[front, 0], [PI, front]]) {
        const strap = band.strip(start, end);
        fill(ctx, strap, css(ribbon.base));
        roundOff(ctx, strap, band.upper, ribbon);
        fill(ctx, band.strip(start, end, 0.32, 0.68), linear(ctx, [[0, dusk], [0.25, light], [0.6, light], [1, dusk]], band.upper.left, band.upper.right));
        if (end === 0) {
          inside(ctx, strap, () => shade(ctx, Shape.polyline([band.point(front, 0), band.point(front, 1)]), ribbon.deep, 0.5, { drop: [0, 0], width: 11 }));
        }
      }
      shade(ctx, band.line(1), ribbon.deep, 0.6, { drop: [0, 0], width: 3.5, steps: 4 });
    });
  }

  /** `turn` rolls the star; the light on the gold stays where it is. */
  drawDisc(ctx, radius, turn) {
    const { gold } = Material, origin = [0, 0];
    const light = (tones, reach) => linear(ctx, tones.map((tone) => css(tone)), [-reach * 0.6, -reach * 0.8], [reach * 0.6, reach * 0.8]);
    // Its edge, then a raised rim around a dished face.
    const edge = Shape.ellipse([0.6, 1.8], radius);
    fill(ctx, edge, css(blend(gold.deep, [0.6, 0.25, 0.05], 0.35)));
    inside(ctx, edge, () => this.reflect(ctx, edge, 3));
    fill(ctx, Shape.ellipse(origin, radius), light([gold.light, gold.base, gold.deep], radius));
    fill(ctx, Shape.ellipse(origin, radius - 2.6), light([gold.deep, gold.base, gold.light], radius));
    fill(ctx, Shape.ellipse([0.3, 0.5], radius - 3.5), light([blend(gold.light, gold.base, 0.4), gold.base], radius));
    fill(ctx, Shape.star([0.5, 1.1], 7.2, 0.52, turn), css(gold.deep, 0.75));
    fill(ctx, Shape.star([0, 0.3], 7.2, 0.52, turn), light([WHITE, gold.light], 6));
  }
}

class Bell extends Neckwear {
  draw(ctx, body) {
    const { tones, melt, front, floor, chin } = this, radius = 10.5, drop = [0, radius + mix(3.5, 1, melt)];
    // Small enough to fit between the mouth and the floor on a squat body.
    const size = Math.min(this.hangingSize, Math.max(0.62, (floor - chin - 2) / (radius * 2)));
    // It swings from the collar, and rolls onto its side beside a puddle.
    const turn = mix(this.sway * 1.1 + this.frame.tilt * 0.5, -1.45, melt), band = this.band(-41, 8, 1.6), fall = rotate(drop, turn);
    const spot = band.point(front, 0.5), hook = [spot[0], Math.min(spot[1], floor + mix(-1.5, 1.5, melt) - (fall[1] + radius) * size)];
    inside(ctx, body, () => {
      shade(ctx, band.line(1), tones.deep, 0.7, { drop: [1, 2.5], width: 10 });
      at(ctx, hook, turn, [size, size], () => shade(ctx, Shape.ellipse(drop, radius), tones.deep, 0.65, { drop: rotate([2, 3], -turn), width: 9 }));
    });
    const center = add(hook, mul(fall, size));
    this.drawCollar(ctx, band, Material.ruby, Shape.ellipse(center, radius * size));
    at(ctx, center, turn, [size, size], () => this.drawBall(ctx, radius, rotate([-3.6, -4.8], -turn)));
    this.drawLoop(ctx, band, front);
  }

  drawBall(ctx, radius, light) {
    const { gold, cocoa } = Material, round = Shape.ellipse([0, 0], radius), dark = css(cocoa.deep);
    fill(ctx, round, radial(ctx, lit(gold), light, radius * 1.6));
    inside(ctx, round, () => {
      this.reflect(ctx, Shape.polyline([[-9, 9], [0, 12], [9, 9]]), 7);
      // The slit, then the seam where the two halves meet, both on the round of the ball.
      fill(ctx, Shape.ellipse([0, 6], 2, 1.8), dark);
      stroke(ctx, Shape.polyline([[0, 6], [0, 12]]), dark, 1.7);
      const seam = new Shape().move([-11, -2.2]).quad([11, -2.2], [0, 3.6]);
      stroke(ctx, seam.offset(0, 1.3), css(gold.deep), 1.8);
      stroke(ctx, seam, css(gold.light), 1.3);
      at(ctx, light, Math.atan2(light[1], light[0]) + FRONT, null, () => glow(ctx, WHITE, 0.36, [0, 0], 3.6, 2.3, 0.4));
    });
  }
}

const KINDS = { bowtie: Bowtie, scarf: Scarf, medal: Medal, bell: Bell };

export function drawNeckwear(ctx, kind, { frame, tones, chin, facing, sway, body }) {
  if (KINDS[kind]) new KINDS[kind](frame, tones, chin, facing, sway).draw(ctx, body);
}
