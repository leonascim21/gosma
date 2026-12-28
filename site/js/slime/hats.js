import {
  Material, Ring, Shape, Transform, WHITE, at, ball, blend, css, fill, fillBand, glow, inside, linear, lit, material,
  pompom, radial, roundOff, shade, stroke,
} from "./draw.js";
import { add, clamp, length, mix, mixPt, mul, perp, rotate, smoothstep, sub } from "./math.js";

const { PI } = Math;
const FRONT = PI / 2;

/**
 * A hat worn by the head: the back of it goes behind the goo, the front over it. Fitted hats take their shape from
 * the head and are drawn in slime space through `worn`; what merely sits on top is drawn through `onHead`.
 */
class Hat {
  constructor(frame, physics, tones, time) {
    Object.assign(this, { frame, tones, time, offset: physics.offset, angle: physics.angle, room: frame.room });
  }

  worn(ctx, draw) {
    const pivot = this.frame.headTop;
    at(ctx, add(pivot, this.offset), this.angle - this.frame.headAngle * 0.8, null, () => {
      ctx.translate(-pivot[0], -pivot[1]);
      draw();
    });
  }

  onHead(ctx, draw) { at(ctx, add(this.frame.headTop, this.offset), this.angle, null, draw); }

  /** 1 resting on the goo, 0 once it has left it. */
  get contact() { return 1 - smoothstep(4, 26, -this.offset[1]); }
  /** How far down the forehead it reaches. The face keeps below it. */
  get brim() { return this.frame.headTop[1] + 4; }
  /** Goo that the hat pulls up out of the head, part of the body's silhouette. */
  get goo() { return null; }

  drawBehind() {}
  drawContact() {}
  drawFront() {}
}

class Sprout extends Hat {
  get rootAngle() { return this.frame.headAngle * 0.8; }

  get goo() {
    const { spots, headTop } = this.frame, count = spots.length, left = spots[count - 2], right = spots[2];
    const up = rotate([0, -1], this.rootAngle), across = perp(up), crest = add(headTop, mul(up, 7));
    const spot = (x, y) => add(add(crest, mul(across, x)), mul(up, y));
    return new Shape().move(left)
      .curve(spot(-4, 0), mixPt(left, spots[count - 1], 1.25), spot(-10, -1.8))
      .quad(spot(4, 0), spot(0, 1.2))
      .curve(right, spot(10, -1.8), mixPt(right, spots[1], 1.25))
      .line(add(headTop, mul(up, -14))).close();
  }

  rooted(ctx, draw) { at(ctx, add(this.frame.headTop, rotate([0, -5], this.rootAngle)), this.rootAngle, null, draw); }

  drawContact(ctx) { this.rooted(ctx, () => glow(ctx, this.tones.deep, 0.45, [1, 0.2], 9.5, 3.6, 0.3)); }

  drawFront(ctx) {
    const sway = clamp(this.angle * 1.2, -0.7, 0.7) + 0.06 * Math.sin(this.time * 1.9), top = [2.5 + sway * 16, -17];
    this.rooted(ctx, () => {
      this.drawStem(ctx, top);
      at(ctx, top, sway, null, () => {
        this.drawLeaf(ctx, 26, -0.6, -1);
        this.drawLeaf(ctx, 32, -0.38, 1);
      });
    });
  }

  drawStem(ctx, top) {
    const green = Material.leaf, bend = [0, -10], left = [], right = [];
    for (let i = 0; i <= 10; i++) {
      const t = i / 10, spot = mixPt(mul(bend, t), mixPt(bend, top, t), t), along = mixPt(bend, sub(top, bend), t);
      const side = mul(perp(along), mix(3.5, 1.9, t) / length(along));
      left.push(sub(spot, side));
      right.push(add(spot, side));
    }
    const stem = Shape.polyline([...left, ...right.reverse()]).quad(left[0], [0, 3.6]);
    fill(ctx, stem, linear(ctx, lit(green), [-5, -8], [6, -6]));
    inside(ctx, stem, () => {
      glow(ctx, green.deep, 0.7, top, 6, 4);
      glow(ctx, this.tones.deep, 0.35, [0, 3], 6, 5);
    });
  }

  drawLeaf(ctx, size, angle, side) {
    const green = Material.leaf;
    const spot = (x, y) => { const p = rotate([x * size, y * size], angle); return [p[0] * side, p[1]]; };
    const foot = spot(0, 0), tip = spot(1.02, 0.05), under = [spot(0.76, 0.46), spot(0.2, 0.52)];
    const leaf = new Shape().move(foot).curve(tip, spot(0.02, -0.68), spot(0.74, -0.5)).curve(foot, ...under);
    const rib = (thickness, back) =>
      new Shape().move(foot).curve(tip, spot(0.36, -0.15 - thickness), spot(0.72, -0.06 - thickness)).curve(foot, ...back);
    const box = leaf.bounds;
    fill(ctx, leaf, radial(ctx, lit(green), [box.x + box.width * 0.36, box.y + box.height * 0.2], size * 1.1));
    inside(ctx, leaf, () => {
      fill(ctx, rib(0, under), linear(ctx, [css(green.deep, 0.55), css(green.deep, 0.12), css(green.deep, 0.5)], spot(0.5, -0.1), spot(0.5, 0.36)));
      fill(ctx, rib(0.055, [spot(0.72, -0.06), spot(0.36, -0.15)]), css(green.light, 0.75));
      glow(ctx, green.deep, 0.6, foot, size * 0.36, size * 0.3);
      at(ctx, spot(0.44, -0.29), side * (angle - 0.05), null, () => glow(ctx, WHITE, 0.29, [0, 0], size * 0.24, size * 0.085, 0.3));
    });
  }
}

class Crown extends Hat {
  constructor(...args) {
    super(...args);
    // It would sink too far down a head stretched thin.
    const half = mix(32, 41, this.room * smoothstep(0.55, 0.85, this.frame.stretchX));
    this.lower = this.frame.seat(half).grown(2, 2);
    this.upper = this.lower.grown(0.5, -11);
  }

  get brim() { return this.lower.point(FRONT)[1]; }

  /** The wall seen at `turn`: tall at the points, low and round between them. */
  edge(turn) {
    const steps = (turn - FRONT) / ((2 * PI) / 5), near = 1 - Math.abs(steps - Math.round(steps)) * 2;
    const height = 2 + (21 * (Math.pow(near, 1.4) + smoothstep(0, 1, near))) / 2;
    return this.upper.grown(height * 0.2, -height).point(turn);
  }

  edges(start, end) { return Array.from({ length: 71 }, (_, i) => this.edge(mix(start, end, i / 70))); }

  drawTips(ctx, front) {
    for (let i = 0; i < 5; i++) {
      const turn = FRONT + (i * 2 * PI) / 5;
      if (Math.sin(turn) > 0 === front) ball(ctx, add(this.edge(turn), [0, -0.5]), 5.2, Material.gold);
    }
  }

  drawContact(ctx) {
    const alpha = 0.75 * this.contact, { deep } = this.tones;
    this.worn(ctx, () => {
      shade(ctx, Shape.polyline(this.lower.front), deep, alpha);
      shade(ctx, Shape.polyline(this.edges(PI, 0)), deep, alpha, { drop: [0, 0], width: 16 });
    });
  }

  drawBehind(ctx) {
    const { upper, lower } = this, { gold, cocoa } = Material;
    this.worn(ctx, () => {
      const back = this.edges(PI, 2 * PI), wall = Shape.polygon([...back, ...lower.front.reverse()]), foot = lower.point(1.5 * PI);
      fill(ctx, wall, linear(ctx, [css(blend(gold.deep, gold.base, 0.15)), css(blend(gold.deep, gold.base, 0.6))], upper.left, upper.right));
      fill(ctx, wall, linear(ctx, [css(cocoa.base, 0.22), css(cocoa.base, 0)], foot, add(foot, mul(sub(upper.center, lower.center), 2.2))));
      inside(ctx, wall, () => shade(ctx, Shape.polyline(back), gold.light, 0.7, { drop: [0, 0], width: 4 }));
      this.drawTips(ctx, false);
    });
  }

  drawFront(ctx) {
    const { upper, lower, tones } = this, { gold, ocean, ruby } = Material;
    this.worn(ctx, () => {
      const edge = this.edges(PI, 0), wall = Shape.polygon([...edge, ...lower.front.reverse()]);
      fill(ctx, wall, linear(ctx, [css(gold.base), css(gold.light), css(gold.base), css(blend(gold.deep, gold.base, 0.4))], upper.left, upper.right));
      inside(ctx, wall, () => {
        shade(ctx, Shape.polyline(edge), gold.light, 0.9, { drop: [0.5, 1], width: 5 });
        shade(ctx, Shape.polyline(upper.front), gold.deep, 0.7, { drop: [0, -1], width: 10 });
      });
      this.drawTips(ctx, true);

      const band = Shape.wrapping(upper, lower, 1.5);
      fillBand(ctx, band, upper, lower, gold);
      inside(ctx, band, () => {
        roundOff(ctx, band, lower.grown(3), gold);
        shade(ctx, Shape.polyline(lower.front), tones.base, 0.4, { drop: [0, 1], width: 7 });
      });
      [ocean, ruby, ocean].forEach((gem, i) => {
        const turn = FRONT + (1 - i) * 0.72, center = mixPt(upper.point(turn), lower.point(turn), 0.44);
        at(ctx, center, upper.angle + Math.cos(turn) * -0.2, [Math.sin(turn), 1], () => {
          fill(ctx, Shape.ellipse([0, 0.6], 5.2, 5), css(gold.deep, 0.6));
          ball(ctx, [0, 0], 4.4, gem);
        });
      });
    });
  }
}

class PartyHat extends Hat {
  static rimWidth = 6;

  constructor(...args) {
    super(...args);
    // Lower on one side than on the other, yet touching the goo on both.
    const high = this.frame.seat(27), low = this.frame.seat(37);
    const drop = Math.max(length(sub(low.center, high.center)), 0.001);
    this.rim = new Ring(high.left, this.frame.seat(mix(27, 37, Math.min(1, 9 / drop))).right);
    this.edge = this.rim.grown(0, PartyHat.rimWidth / 2);
  }

  get brim() { return this.edge.point(FRONT)[1]; }

  drawContact(ctx) {
    this.worn(ctx, () => shade(ctx, Shape.polyline(this.edge.front), this.tones.deep, 0.75 * this.contact));
  }

  drawRim(ctx, front) {
    const { rim, tones } = this, { gold } = Material, width = PartyHat.rimWidth, half = width / 2;
    const roll = Shape.polyline(rim.arc(0, 2.1 * PI, 50));
    /** The rim's own thickness, as an area to paint in. */
    const side = (points, out) => points.map((point, i) => {
      const along = sub(points[Math.min(i + 1, points.length - 1)], points[Math.max(i - 1, 0)]);
      return add(point, mul(perp(along), out / Math.max(length(along), 0.001)));
    });
    let area;
    if (front) {
      area = Shape.polygon([...side(rim.front, half), ...side(rim.front, -half).reverse()]);
    } else {
      const loop = rim.arc(0, 2 * PI, 50);
      area = Shape.polygon(side(loop, half)).join(Shape.polygon(side(loop, -half)));
    }
    inside(ctx, area, () => {
      stroke(ctx, roll, linear(ctx, [css(gold.base), css(gold.base), css(blend(gold.deep, gold.base, 0.3))], rim.left, rim.right), width + 2);
      shade(ctx, roll, gold.light, 0.9, { drop: [-0.4, -1.1], width: 4 });
      if (!front) return;
      const under = Shape.polyline(rim.arc(PI - 0.3, 0.3));
      shade(ctx, under, gold.deep, 0.55, { drop: [0.3, half + 0.7], width: 4 });
      shade(ctx, under, tones.base, 0.4, { drop: [0, half + 1.2], width: 4 });
    }, front ? "nonzero" : "evenodd");
  }

  drawFront(ctx) {
    const base = this.rim.grown(-1), { rose: paper, gold, cream } = Material;
    const tip = add(base.center, mul(perp(sub(base.left, base.right)), 58 / Math.max(base.half * 2, 0.001)));
    const edge = (climb) => new Ring(mixPt(base.left, tip, climb), mixPt(base.right, tip, climb)).front;
    this.worn(ctx, () => {
      // The cone stands inside the roll: it hides the far side and is hidden by the near one.
      this.drawRim(ctx, false);
      const cone = Shape.polygon([...edge(0), tip]);
      fill(ctx, cone, css(paper.base));
      for (const [low, tone] of [[0.15, cream.light], [0.39, gold.light], [0.63, cream.light]]) {
        fill(ctx, Shape.polygon([...edge(low), ...edge(low + 0.125).reverse()]), css(tone));
      }
      // Light runs down a cone in straight lines from its tip.
      const right = sub(base.right, tip), left = sub(base.left, tip);
      const start = Math.atan2(right[1], right[0]) - 0.1, sweep = (Math.atan2(left[1], left[0]) - start) / (2 * PI);
      const light = ctx.createConicGradient(start, tip[0], tip[1]);
      for (const [spot, tone, alpha] of [
        [0.08, paper.deep, 0.75], [0.24, paper.deep, 0.34], [0.4, paper.deep, 0.1], [0.56, paper.deep, 0], [0.56, WHITE, 0],
        [0.74, WHITE, 0.16], [0.9, WHITE, 0], [0.9, paper.deep, 0], [1, paper.deep, 0.25],
      ]) light.addColorStop(clamp(sweep * spot, 0, 1), css(tone, alpha));
      fill(ctx, cone, light);
      inside(ctx, cone, () => shade(ctx, Shape.polyline(base.front), paper.deep, 0.7, { drop: [0, -3], width: 10 }));
      this.drawRim(ctx, true);
      pompom(ctx, mixPt(base.center, tip, 0.97), 10,
        material(gold.light, blend(gold.base, gold.light, 0.3), blend(gold.deep, gold.base, 0.4)));
    });
  }
}

class Beanie extends Hat {
  constructor(...args) {
    super(...args);
    this.lower = this.frame.seat(mix(30, 47, this.room)).grown(3, 1);
    this.upper = this.lower.grown(-1.5, -11.5);
  }

  get brim() { return this.lower.point(FRONT)[1]; }

  drawContact(ctx) {
    this.worn(ctx, () => shade(ctx, Shape.polyline(this.lower.front), this.tones.deep, 0.75 * this.contact));
  }

  drawFront(ctx) {
    const { upper, lower, tones } = this, { ocean: blue, cream } = Material;
    // Wool stands a little proud of the head, with room to spare at the top.
    const top = add(this.frame.headTop, [0, -16]), rise = sub(top, upper.center);
    /** Seen as a globe: `turn` around the brim, `climb` toward the pompom. */
    const wool = (turn, climb) => add(add(upper.center,
      mul(sub(upper.point(turn), upper.center), Math.pow(Math.max(Math.cos(climb), 0), 0.85))), mul(rise, Math.sin(climb)));
    const climbs = Array.from({ length: 17 }, (_, i) => ((i / 16) * PI) / 2);
    this.worn(ctx, () => {
      pompom(ctx, [top[0], top[1] - 6], 11.5, cream);
      const dome = Shape.polygon([...climbs.map((c) => wool(PI, c)), ...[...climbs].reverse().map((c) => wool(0, c)), ...upper.front.reverse()]);
      fill(ctx, dome, radial(ctx, lit(blue), [upper.left[0] + upper.half * 0.62, top[1] + 6], upper.half * 1.75));
      inside(ctx, dome, () => {
        // Ribs run from the brim to the pompom like the lines of longitude on a globe.
        for (let i = 1; i < 14; i++) {
          const turn = (i / 14) * PI, rib = Shape.polyline(climbs.map((c) => wool(turn, c)));
          stroke(ctx, rib, css(blue.deep, 0.3), 1 + 1.6 * Math.sin(turn));
          stroke(ctx, rib.offset(1.6, 0), css(blue.light, 0.22), 0.6 + 1.2 * Math.sin(turn));
        }
        shade(ctx, Shape.polyline(upper.front), blue.deep, 0.7, { drop: [0, -1], width: 12 });
      });

      const cuff = Shape.wrapping(upper, lower, 3);
      fillBand(ctx, cuff, upper, lower, cream);
      inside(ctx, cuff, () => {
        for (let i = 0; i <= 22; i++) {
          const turn = ((i + 0.5) / 23) * PI;
          stroke(ctx, Shape.polyline([upper.point(turn), lower.point(turn)]), css(cream.deep, 0.62), 0.7 + 1.1 * Math.sin(turn));
        }
        roundOff(ctx, cuff, lower.grown(3), cream);
        shade(ctx, Shape.polyline(lower.front), tones.base, 0.4, { drop: [0, 1], width: 8 });
      });
    });
  }
}

class Wizard extends Hat {
  constructor(...args) {
    super(...args);
    this.seat = this.frame.seat(mix(27, 35, this.room)).grown(1.5, 1);
    this.front = this.edge(PI, 0);
  }

  get brim() { return this.front[18][1] + 6; }

  /** The outer edge of the brim: dips at the front and back, curls up at the sides. */
  edge(start, end) {
    return Array.from({ length: 37 }, (_, i) => {
      const turn = mix(start, end, i / 36);
      return this.seat.grown(mix(19, 25, this.room), 1.5 * this.room - 3 * Math.cos(2 * turn)).point(turn);
    });
  }

  drawContact(ctx) {
    this.worn(ctx, () => shade(ctx, Shape.polyline(this.front), this.tones.deep, 0.75 * this.contact, { drop: [2, 6], width: 20 }));
  }

  drawBrim(ctx) {
    const { seat, front } = this, felt = Material.midnight, brim = Shape.polygon([...front, ...this.edge(0, -PI).slice(1)]);
    // The thickness of the felt, seen where the brim faces us.
    const lip = front.map((spot, i) => add(spot, [0, 2.8 * Math.sin((i / 36) * PI)])), under = Shape.polygon([...front, ...lip.reverse()]);
    fill(ctx, under, css(felt.deep));
    fill(ctx, under, css(this.tones.deep, 0.15));
    fill(ctx, brim, linear(ctx, [css(felt.light), css(felt.base), css(blend(felt.deep, felt.base, 0.45))],
      seat.grown(30, -14).left, seat.grown(24, 10).right));
    inside(ctx, brim, () => {
      shade(ctx, Shape.polyline(front), felt.light, 0.75, { drop: [-1, -1], width: 7 });
      shade(ctx, Shape.polyline(seat.front), felt.deep, 0.7, { drop: [4, 1.5], width: 17 });
    });
  }

  /** Rings strung from the brim to the tip. All that is drawn on the point follows them. */
  get rings() {
    const { seat } = this, sway = this.angle * 12 + Math.sin(this.time * 1.6) * 1.2;
    const level = mul(sub(seat.right, seat.left), 1 / Math.max(seat.half * 2, 0.001)), up = mul(perp(level), -1);
    const spine = (climb) => {
      const rest = 1 - climb, early = 3 * rest * rest * climb, late = 3 * rest * climb * climb, end = climb ** 3;
      return add(add(seat.center, mul(level, early * -8 + late * (14 + sway * 0.6) + end * (41 + sway))),
        mul(up, early * 32 + late * 74 + end * 45));
    };
    return Array.from({ length: 41 }, (_, i) => {
      const climb = i / 40, along = sub(spine(climb + 0.01), spine(climb - 0.01));
      const across = mixPt(level, mul(perp(along), 1 / Math.max(length(along), 0.001)), smoothstep(0, 0.5, climb));
      const reach = mul(across, mix(2.5, seat.half, Math.pow(1 - climb, 1.5)));
      return new Ring(sub(spine(climb), reach), add(spine(climb), reach));
    });
  }

  drawFront(ctx) {
    const { rings } = this, { midnight: felt, gold, cream } = Material;
    const seam = (turn) => rings.map((ring) => ring.point(turn));
    this.worn(ctx, () => {
      this.drawBrim(ctx);
      const point = Shape.polygon([...rings[0].front, ...seam(0), ...seam(PI).reverse()]);
      fill(ctx, point, css(felt.base));
      inside(ctx, point, () => {
        shade(ctx, Shape.polyline(seam(0)), felt.deep, 0.9, { drop: [0, 0], width: 44 });
        shade(ctx, Shape.polyline(seam(PI)), felt.deep, 0.4, { drop: [0, 0], width: 12 });
        shade(ctx, Shape.polyline(seam(2.3)), felt.light, 0.6, { drop: [0, 0], width: 20 });
        for (const [turn, step, size] of [[2.05, 16, 5.6], [1.15, 13, 4.2], [1.45, 24, 3.8]]) {
          at(ctx, rings[step].point(turn), rings[step].angle * 0.5, [Math.sin(turn), 1], () => {
            const star = Shape.star([0, 0], size, 0.55);
            fill(ctx, star, css(gold.light));
            stroke(ctx, star, css(gold.light), 1.6);
          });
        }
      });
      ball(ctx, rings[40].center, 5, gold);

      const lower = rings[0].grown(0.5), upper = rings[7].grown(0.5), band = Shape.wrapping(upper, lower, 1.5);
      fillBand(ctx, band, upper, lower, gold);
      const buckle = Shape.roundedRect(-9, -7.5, 18, 15, 5), clasp = mixPt(upper.point(FRONT), lower.point(FRONT), 0.5);
      inside(ctx, band, () => {
        roundOff(ctx, band, lower, gold);
        at(ctx, clasp, lower.angle, null, () => shade(ctx, buckle, gold.deep, 0.9, { drop: [0.8, 1], width: 4 }));
      });
      at(ctx, clasp, lower.angle, null, () => {
        fill(ctx, buckle, linear(ctx, [css(cream.light), css(gold.light), css(gold.base)], [-6, -9], [7, 10]));
        fill(ctx, Shape.roundedRect(-5.2, -3.9, 10.4, 7.8, 2.6), css(felt.deep));
      });
    });
  }
}

class Bow extends Hat {
  constructor(...args) {
    super(...args);
    // Smaller and higher on a puddle, whose eyes are right below it.
    const { spots } = this.frame, slope = sub(spots[4], spots[1]), along = mul(slope, 1 / Math.max(length(slope), 0.001));
    this.spot = add(mixPt(spots[2], spots[3], 0.35), mul(perp(along), mix(1, 5, this.room)));
    this.slope = Math.atan2(slope[1], slope[0]) * 0.8;
    this.size = mix(0.7, 1, this.room);
  }

  get brim() { return this.spot[1] + 21 * this.size; }
  pinned(ctx, draw) { at(ctx, this.spot, this.slope, [this.size, this.size], draw); }

  /** Loops flap a little as the slime moves. */
  flap(side) { return side * 0.05 + clamp((this.angle - this.frame.headAngle) * 0.5, -0.25, 0.25); }

  /** The near half of the ribbon, or the far one, which shows the inside of the loop. */
  loop(side, far = false) {
    const loop = new Shape().move([1, -4]);
    if (far) loop.curve([18, -19.5], [5, -12], [11, -19]).curve([28, 1], [26, -20], [30.5, -9]);
    else loop.curve([20, -13], [7, -8.5], [13, -13.5]).curve([28, 1], [27, -12.5], [30, -7]);
    return loop.curve([19, 11], [26.8, 6.5], [24, 11]).curve([1, 4], [13, 11], [7, 8]).close()
      .transform(new Transform().rotate(this.flap(side)).scale(side, 1));
  }

  tail(side) {
    const reach = side > 0 ? 0.82 : 1.17, turn = side > 0 ? 0.02 : 0.06;
    return new Shape().move([-3, 2]).curve([9, 21], [2, 8], [3.5, 15]).line([12.6, 17.8]).line([18, 17.5])
      .curve([5, 1], [12.5, 13], [11, 6]).close()
      .transform(new Transform().rotate(this.flap(side) * 0.6 + side * turn).scale(side * reach, reach));
  }

  drawContact(ctx) {
    this.pinned(ctx, () => {
      for (const side of [-1, 1]) {
        shade(ctx, this.loop(side), this.tones.deep, 0.68, { drop: [2, 4], width: 10 });
        shade(ctx, this.tail(side), this.tones.deep, 0.53, { drop: [0.8, 1.8], width: 5 });
      }
    });
  }

  drawFront(ctx) {
    const satin = Material.ruby;
    this.pinned(ctx, () => {
      for (const side of [-1, 1]) {
        fill(ctx, this.tail(side), linear(ctx, [css(satin.deep), css(blend(satin.base, satin.deep, 0.35)), css(satin.base)], [side * 4, 5], [side * 15, 20]));
      }
      for (const side of [-1, 1]) this.drawLoop(ctx, side, satin);
      const knot = new Shape().move([-5, -7]).quad([5, -7], [0, -9]).curve([5, 7], [8.5, -4], [8.5, 4])
        .quad([-5, 7], [0, 9]).curve([-5, -7], [-8.5, 4], [-8.5, -4]);
      fill(ctx, knot, radial(ctx, lit(satin), [-2.5, -4], 15));
      inside(ctx, knot, () => glow(ctx, WHITE, 0.27, [-2, -4.2], 3.4, 2.2, 0.3));
    });
  }

  drawLoop(ctx, side, satin) {
    fill(ctx, this.loop(side, true), linear(ctx, [css(satin.deep), css(blend(satin.deep, satin.base, 0.55))], [side * 6, -4], [side * 25, -16]));
    const near = this.loop(side), box = near.bounds;
    fill(ctx, near, radial(ctx, lit(satin), [box.midX - 4, box.y + box.height * 0.3], 27));
    inside(ctx, near, () => {
      glow(ctx, satin.deep, 1, [side * 3, 0], 14, 12, 0.2);
      // A fold gathered by the knot.
      const fold = new Shape().move([side * 3, -2]).curve([side * 22, 2], [side * 9, -3], [side * 16, -1.5])
        .curve([side * 3, 5], [side * 16, 2], [side * 11, 4.5]);
      fill(ctx, fold, linear(ctx, [css(satin.deep, 0.8), css(satin.deep, 0)], [side * 6, 0], [side * 21, 1]));
      at(ctx, [side * 17, -8], side * -0.15, null, () => glow(ctx, WHITE, 0.27, [0, 0], 8, 2.6, 0.25));
    });
  }
}

class Halo extends Hat {
  drawContact(ctx) {
    const strength = 1 - smoothstep(5, 60, -this.offset[1]), { light } = this.tones;
    // Added to the goo's own colour, as light is; mixing yellow into purple would only make grey.
    const warm = [Math.min(light[0] + 0.36, 1), Math.min(light[1] + 0.19, 1), light[2] * 0.93];
    at(ctx, this.frame.headTop, this.frame.headAngle, null, () => glow(ctx, warm, 0.35 * strength, [0, 1], 46, 16));
  }

  drawFront(ctx) {
    const { gold } = Material, ring = Ring.around([0, -25 + 2 * Math.sin(this.time * 2.2)], 31), [, y] = ring.center;
    const hoop = Shape.polyline(ring.arc(0, 2 * PI, 64));
    const paint = (far, near, width, rise) => stroke(ctx, hoop.offset(0, -rise), linear(ctx, [far, near], [0, y - 7], [0, y + 6]), width, "butt");
    this.onHead(ctx, () => {
      glow(ctx, gold.light, 0.3, ring.center, 52, 23, 0.15);
      paint(css(blend(gold.deep, gold.base, 0.55)), css(blend(gold.deep, gold.base, 0.8)), 7.4, 0);
      // Rounder toward the top of the tube, where the light falls.
      for (let i = 1; i <= 9; i++) paint(css(gold.base, 0.28), css(gold.light, 0.28), mix(7.2, 1.6, i / 9), (i / 9) * 1.3);
      const shine = ring.arc(2.75, 1.6);
      stroke(ctx, Shape.polyline(shine).offset(0, -1.3), linear(ctx, [css(WHITE, 0.5), css(WHITE, 0)], shine[8], shine[24]), 1.9);
    });
  }
}

class Headphones extends Hat {
  constructor(...args) {
    super(...args);
    this.size = mix(0.8, 1, this.room);
    // Eye height, and a little toward us from the side of the head.
    const ring = this.frame.ring(-52), cup = (turn, lean) => ({ center: ring.point(turn), angle: ring.angle + lean });
    this.cups = [[cup(PI - 0.3, 0.06), -1], [cup(0.3, -0.06), 1]];
  }

  /** Over the head from ear to ear, `gap` away from the goo and a little more at its shoulders. */
  arch(gap) {
    const { spots } = this.frame, spot = (i) => spots[(i + spots.length) % spots.length];
    return [-4, -2, 0, 2, 4].map((i) => {
      const along = sub(spot(i + 2), spot(i - 2));
      return sub(spot(i), mul(perp(along), (gap + Math.abs(i) * 0.4) / Math.max(length(along), 0.001)));
    });
  }

  /** The springy band: every point that hangs below a line between two others is lifted to it. */
  band(gap) {
    const hinge = ([cup, side], y) => add(cup.center, mul(rotate([side * (2.5 + gap), y], cup.angle), this.size));
    const [left, right] = this.cups, points = [hinge(left, -8), ...this.arch(gap), hinge(right, -8)];
    const taut = points.map(([x, y], i) => {
      for (const a of points.slice(0, i)) {
        for (const b of points.slice(i + 1)) if (b[0] - a[0] > 1) y = Math.min(y, mix(a[1], b[1], (x - a[0]) / (b[0] - a[0])));
      }
      return [x, y];
    });
    return Shape.bending([hinge(left, 6), ...taut, hinge(right, 6)]);
  }

  drawBehind(ctx) {
    const { coal, rose } = Material, shell = this.band(8.5), bright = this.band(9.3);
    // The pad fills whatever room there is between the band and the goo.
    fill(ctx, shell, css(rose.base));
    shade(ctx, shell, rose.deep, 0.8, { drop: [0, 3.5], width: 9 });
    stroke(ctx, shell, css(coal.base), 8);
    for (let i = 1; i <= 7; i++) stroke(ctx, bright, css(coal.light, 0.2), 6 * Math.pow(i / 7, 1.4));
    const top = this.band(10).sample(12), start = Math.round(top.length * 0.26), end = Math.round(top.length * 0.42);
    stroke(ctx, Shape.polyline(top.slice(start, end)), css(WHITE, 0.27), 1.8);
  }

  drawContact(ctx) {
    shade(ctx, Shape.bending(this.arch(0)), this.tones.deep, 0.45, { drop: [0, 1], width: 9 });
    this.eachCup(ctx, (side) => shade(ctx, this.puck(9, 17, 0, side * 6), this.tones.deep, 0.75, { drop: [0, 2], width: 15 }));
  }

  eachCup(ctx, draw) {
    for (const [cup, side] of this.cups) at(ctx, cup.center, cup.angle, [this.size, this.size], () => draw(side));
  }

  /** A round slab seen in three-quarter view: an ellipse pushed along x. */
  puck(rx, ry, start, end) {
    const low = Math.min(start, end), high = Math.max(start, end), bx = rx * 0.5523, by = ry * 0.5523;
    return new Shape().move([low, -ry]).line([high, -ry])
      .curve([high + rx, 0], [high + bx, -ry], [high + rx, -by]).curve([high, ry], [high + rx, by], [high + bx, ry])
      .line([low, ry]).curve([low - rx, 0], [low - bx, ry], [low - rx, by]).curve([low, -ry], [low - rx, -by], [low - bx, -ry]);
  }

  drawFront(ctx) {
    const { coal, rose } = Material;
    this.eachCup(ctx, (side) => {
      const cushion = this.puck(9, 17, 0, side * 5), shell = this.puck(8, 15.5, side * 5, side * 11);
      fill(ctx, cushion, linear(ctx, [css(coal.light), css(coal.base)], [0, -18], [0, 16]));
      inside(ctx, cushion, () => {
        glow(ctx, this.tones.base, 0.5, [side * -3, 15], 13, 9);
        shade(ctx, shell, coal.deep, 0.7, { drop: [0, 1], width: 6 });
      });
      fill(ctx, shell, linear(ctx, [css(rose.base), css(rose.deep)], [0, -14], [0, 13]));
      fill(ctx, Shape.ellipse([side * 11, 0], 8, 15.5), radial(ctx, lit(rose), [side * 11 - 3, -7], 24));
      glow(ctx, WHITE, 0.3, [side * 11 - 2.5, -7.5], 2.8, 5, 0.3);
    });
  }
}

const KINDS = {
  none: Hat, sprout: Sprout, crown: Crown, partyHat: PartyHat, beanie: Beanie, wizard: Wizard, bow: Bow, halo: Halo, headphones: Headphones,
};

export const hatArt = (kind, frame, physics, tones, time) => new KINDS[kind](frame, physics, tones, time);
