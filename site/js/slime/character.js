import { BodyFrame, STEP, SoftBody, headOf, pose, squash } from "./body.js";
import { Shape, WHITE, at, css, fill, glow, inside, linear, stroke } from "./draw.js";
import { EYE_SPACING, EyewearArt } from "./eyewear.js";
import { hatArt } from "./hats.js";
import { TONES } from "./look.js";
import { Spring, add, clamp, hash01, limit, mix, mul, polar, rotate, smoothstep, sub } from "./math.js";
import { drawNeckwear } from "./neckwear.js";

const { PI } = Math;

// MARK: Face

const RESTING = {
  eyes: "open", eyeScale: 1, lid: 0, lidSlant: 0, brow: 0, browLift: 0, browSlant: 0,
  smile: 0.7, mouthOpen: 0, mouthWidth: 8, wave: 0, tongue: 0, tooth: 0, sweat: 0,
};
const EXPRESSIONS = {
  idle: RESTING,
  happy: { ...RESTING, eyes: "joy", smile: 1, mouthOpen: 0.62, mouthWidth: 9.5, tongue: 1, tooth: 1 },
  attacking: { ...RESTING, eyeScale: 1.04, lid: 0.3, lidSlant: 0.5, brow: 1, browSlant: 0.42, smile: 0.62, mouthOpen: 0.34, mouthWidth: 10, tooth: 1 },
  hurt: { ...RESTING, eyes: "squeezed", smile: -0.7, mouthOpen: 0.45, wave: 0.5 },
  worried: { ...RESTING, eyeScale: 1.06, brow: 1, browLift: 3, browSlant: -0.4, smile: -0.35, mouthWidth: 8.5, wave: 1, sweat: 1 },
  knockedOut: { ...RESTING, eyes: "dizzy", smile: -0.1, mouthOpen: 0.3, wave: 0.3, tongue: 1 },
  victorious: { ...RESTING, eyes: "joy", smile: 1, mouthOpen: 1, mouthWidth: 11, tongue: 1, tooth: 1 },
};

/** The live face: the current expression, where it looks, and its blinks. */
class FaceState {
  gaze = [0, 0];
  /** 1 open, 0 shut. Dips to hide every change of eye style. */
  openness = 1;
  styleSwap = 1;

  constructor(mood) { this.expression = { ...EXPRESSIONS[mood] }; }

  step({ mood, facing, lookAt, glanceAt, time, seed }, dt) {
    const target = EXPRESSIONS[mood], now = this.expression, amount = 1 - Math.exp(-dt * 16);
    for (const key in target) if (key !== "eyes") now[key] += (target[key] - now[key]) * amount;
    if (now.eyes !== target.eyes) {
      this.styleSwap -= dt / 0.05;
      if (this.styleSwap <= 0) now.eyes = target.eyes;
    } else {
      this.styleSwap = Math.min(this.styleSwap + dt / 0.09, 1);
    }
    const wander = lookAt ?? glanceAt
      ?? add(mul(FaceState.glance(time * (mood === "worried" ? 2.4 : 1), seed), 1 - 0.4 * Math.abs(facing)), [facing * 0.6, 0]);
    this.gaze = add(this.gaze, mul(sub(wander, this.gaze), 1 - Math.exp(-dt * 11)));
    const blink = now.eyes === "open" && !lookAt ? FaceState.blink(time, seed) : 1;
    this.openness = Math.min(Math.max(this.styleSwap, 0), blink);
  }

  /** One blink per cell of time, sometimes a double. */
  static blink(time, seed) {
    const cell = Math.floor(time / 2.8), local = time - cell * 2.8, start = 0.4 + hash01(cell, seed) * 1.9;
    const closed = (from) => { const phase = (local - from) / 0.17; return phase > 0 && phase < 1 ? Math.sin(phase * PI) : 0; };
    return 1 - Math.max(closed(start), hash01(cell, seed + 9) > 0.72 ? closed(start + 0.21) : 0);
  }

  static glance(time, seed) {
    const cell = Math.floor(time / 1.9);
    return hash01(cell, seed + 3) > 0.5 ? [hash01(cell, seed + 4) * 2 - 1, (hash01(cell, seed + 5) * 2 - 1) * 0.5] : [0, 0];
  }
}

// MARK: Hat physics

/** A loose hat: rides the head, tips with a lag, hops off when the head drops faster than gravity. */
class HatPhysics {
  tilt = new Spring();
  drift = new Spring();
  spin = new Spring();
  fall = 0;
  isKnockedOff = false;
  offset = [0, 0];

  constructor(head) { this.height = head.top[1]; }
  get angle() { return this.tilt.value + this.spin.value; }

  step(head, push, dt) {
    this.tilt.step(head.angle * 0.8 + clamp(push[0] * 0.00004, -0.4, 0.4), 15, 0.28, dt);
    this.drift.step(0, 7, 0.7, dt);
    this.spin.step(0, 8, 0.6, dt);
    this.fall += (2000 + push[1] * 0.5) * dt;
    this.height += this.fall * dt;
    const top = head.top[1];
    if (this.height >= top) {
      this.fall = clamp(Math.min(((top - this.height) / dt) * 0.2, 0), -500, 0);
      this.height = top;
      this.isKnockedOff = false;
    }
    this.height = clamp(this.height, top - (this.isKnockedOff ? 150 : 12), top);
    this.offset = [this.drift.value, this.height - top];
  }

  pop(up, sideways) {
    this.fall = -up;
    this.isKnockedOff = true;
    this.drift.velocity += sideways;
    this.spin.velocity += sideways * 0.045;
  }
}

// MARK: Slime

/** Crouch, jump, land; `phase` in seconds, one cycle lasting 0.86. */
export function hop(phase, height) {
  const takeoff = 0.3, landing = 0.72;
  if (phase <= takeoff || phase >= landing) return { pose: squash(1 - 0.17 * (phase <= takeoff ? Math.sin((phase / takeoff) * PI) : 0)), hop: 0 };
  const flight = (phase - takeoff) / (landing - takeoff);
  return {
    pose: pose({ air: 0.7 * Math.sin(flight * PI), stretch: 0.09 * Math.abs(1 - 2 * flight), stretchAngle: -PI / 2 }),
    hop: 4 * height * flight * (1 - flight),
  };
}

/** What a scene imposes on top of a slime's own mood. */
export const direction = (changes) => ({ mood: null, root: [0, 0], pose: pose(), lookAt: null, isStaged: false, ...changes });

/** One living slime: goo, face and hat, advanced together in fixed steps. */
export class Slime {
  root = [0, 0];
  rootVelocity = [0, 0];
  remainder = STEP / 2;
  finger = null;
  /** Where it looks when it has nothing better to do, unlike a stare still blinking. */
  glanceAt = null;
  happyUntil = -1;
  moodStart = 0;
  isCalm = false;
  /** Replaces the turn of colour over the body, for a slime that shows only in part. */
  gradient = null;

  constructor(look, { mood = "idle", vitality = 1, facing = 0, seed = 0, root = [0, 0], posed = null } = {}) {
    Object.assign(this, { look, vitality, facing, seed, posed, currentMood: mood });
    this.health = vitality;
    this.time = seed * 1.7;
    this.direction = direction({ root });
    this.root = root;
    this.face = new FaceState(mood);
    this.pose = pose(posed ?? { melt: mood === "knockedOut" ? 1 : 0 });
    this.body = new SoftBody(this.pose);
    this.head = headOf(this.body.points);
    this.hat = new HatPhysics(this.head);
  }

  get mood() { return this.currentMood; }
  set mood(mood) {
    if (mood === this.currentMood) return;
    this.currentMood = mood;
    this.moodStart = this.time;
    this.happyUntil = this.time;
  }

  get shownMood() {
    if (this.direction.mood) return this.direction.mood;
    return this.time < this.happyUntil && this.mood !== "knockedOut" ? "happy" : this.mood;
  }

  /** Overall size, shrinking a little as health drains. */
  get size() { return mix(0.84, 1, this.health); }
  /** Between the eyes, on the resting body. */
  get faceCenter() { return [this.facing * 9, -55]; }
  /** How tall it stands in its pose, hat not included. */
  get height() { return -headOf(new SoftBody(this.pose).points).top[1] * this.size; }

  advance(dt) {
    this.remainder += Math.min(dt, 0.1);
    while (this.remainder >= STEP) {
      this.remainder -= STEP;
      this.step(STEP);
    }
  }

  step(dt) {
    this.time += dt;
    this.health += (clamp(this.vitality, 0, 1) - this.health) * (1 - Math.exp(-dt * 5));
    let next = this.direction.pose, target = this.direction.root;
    if (!this.direction.isStaged) {
      const own = this.ownMotion();
      next = own.pose;
      target = add(target, [0, -own.hop]);
    }
    if (this.posed) next = { ...next, scale: [next.scale[0] * this.posed.scale[0], next.scale[1] * this.posed.scale[1]] };
    next = { ...next, melt: Math.max(next.melt, (1 - this.health) * 0.16 * (1 - next.air)), scale: [next.scale[0], next.scale[1] * mix(0.9, 1, this.health)] };

    const velocity = mul(sub(target, this.root), 1 / dt);
    const push = limit(mul(sub(velocity, this.rootVelocity), -0.55 / dt), 5200);
    this.root = target;
    this.rootVelocity = velocity;
    this.pose = next;
    this.body.step(next, push, next.air > 0.5 ? null : 8);
    this.head = headOf(this.body.points);
    this.hat.step(this.head, push, dt);
    this.face.step({
      mood: this.shownMood, facing: this.facing, lookAt: this.direction.lookAt ?? this.fingerGaze, glanceAt: this.glanceAt,
      time: this.time, seed: this.seed,
    }, dt);
  }

  /** The motion a slime makes when nobody directs it. */
  ownMotion() {
    const { time, facing } = this, calm = this.isCalm ? 0.4 : 1, breath = Math.sin((time * 2 * PI) / 3.1), wave = (period) => Math.sin((time * 2 * PI) / period);
    const still = (height, lean) => ({ pose: { ...squash(height), lean }, hop: 0 });
    switch (this.shownMood) {
      case "happy": return still(1 + 0.045 * wave(0.62) * calm, 0.05 * wave(1.24) * calm);
      case "attacking": return still(0.93 + 0.03 * wave(0.55) * calm, 0.12 * facing);
      case "hurt": return still(0.86, 0.03 * Math.sin(time * 47) * calm);
      case "worried": return still(0.92 + 0.02 * wave(1.5) * calm, (0.012 * Math.sin(time * 39) - 0.03 * facing) * calm);
      case "knockedOut": return { pose: pose({ melt: 1, scale: [1 - 0.012 * breath * calm, 1 + 0.03 * breath * calm] }), hop: 0 };
      case "victorious": return this.isCalm ? still(1 + 0.03 * breath, 0) : hop((time - this.moodStart) % 0.86, 15);
      default: return still(1 + 0.02 * breath * calm, 0.018 * wave(5.3) * calm);
    }
  }

  // MARK: Touch

  /** The eyes follow whatever holds it. */
  get fingerGaze() {
    if (!this.finger) return null;
    return this.gazeToward(add(this.finger.start, this.finger.travel));
  }

  gazeToward(point, reach = 60) { return limit(mul(sub(mul(sub(point, this.root), 1 / this.size), this.faceCenter), 1 / reach), 1); }

  grab(point) {
    this.finger = { start: point, travel: [0, 0] };
    const local = mul(sub(point, this.root), 1 / this.size);
    this.body.grab(local);
    this.body.impulse(mul(limit(sub(local, [0, -45]), 40), -4), local, 26);
  }

  pull(translation) {
    if (this.finger) this.finger.travel = translation;
    this.body.pull(mul(translation, 1 / this.size));
  }

  release() {
    this.finger = null;
    this.body.release();
  }

  /** A friendly poke: squish down, bounce back, grin. */
  tickle() {
    this.body.squish(this.mood === "knockedOut" ? 200 : 420);
    if (this.mood === "knockedOut") return;
    this.hat.pop(240, 0);
    if (this.mood !== "victorious") this.happyUntil = this.time + 1.3;
  }

  squish(strength) { this.body.squish(strength); }

  // MARK: Drawing

  /** Whether a spot, in the slime's scene, is on the slime or close enough. */
  contains(point, slack = 12) {
    const local = mul(sub(point, this.root), 1 / this.size), xs = this.body.points.map((p) => p[0]), ys = this.body.points.map((p) => p[1]);
    return local[0] > Math.min(...xs) - slack && local[0] < Math.max(...xs) + slack
      && local[1] > Math.min(...ys) - slack * 2 && local[1] < Math.max(...ys) + slack;
  }

  draw(ctx, { shadow = true } = {}) {
    const { look } = this, tones = TONES[look.color], frame = new BodyFrame(this.body.points);
    if (shadow) this.drawShadow(ctx, frame, tones);
    at(ctx, this.root, 0, [this.size, this.size], () => {
      const hat = hatArt(look.hat, frame, this.hat, tones, this.time);
      // One silhouette, so the light runs over the body and what rises from it without a seam.
      const outline = Shape.smooth(frame.outline), bump = look.hat === "none" ? this.curl(frame) : hat.goo;
      if (bump) outline.join(bump);
      hat.drawBehind(ctx);
      this.drawBody(ctx, outline, frame, tones);
      inside(ctx, outline, () => hat.drawContact(ctx));
      const face = new FacePainter(this, frame, tones, hat);
      drawNeckwear(ctx, look.neckwear, { frame, tones, chin: face.chin, facing: this.facing, sway: this.hat.angle, body: outline });
      face.draw(ctx);
      hat.drawFront(ctx);
    });
  }

  drawShadow(ctx, frame, tones) {
    const height = clamp(-this.root[1] / 130, 0, 1), half = ((frame.max[0] - frame.min[0]) / 2) * this.size;
    const center = this.root[0] + ((frame.max[0] + frame.min[0]) / 2) * this.size;
    glow(ctx, tones.deep, 0.2 * mix(1, 0.6, height), [center, 5], half * mix(1.04, 0.72, height), 8 * mix(1, 0.72, height), 0.5);
  }

  /** The little lick of goo on a bare head, the slime's signature. */
  curl(frame) {
    const sway = this.hat.angle * 1.5 + 0.06 * Math.sin(this.time * 2.1), base = add(frame.headTop, [0, 3]), tall = clamp(frame.stretchY, 0.45, 1.2);
    const spot = (x, y) => add(base, rotate([x, y * tall], sway));
    return new Shape().move(spot(-25, 9)).curve(spot(-6, -11), spot(-17, 2), spot(-11, -1)).curve(spot(9, -19), spot(-2, -19), spot(4, -22))
      .curve(spot(10, -9.5), spot(15, -16), spot(15, -10)).curve(spot(25, 9), spot(7, -4), spot(14, 1.5)).close();
  }

  /** Almost flat: one quiet turn of colour from top to bottom, and a small glint to say it is wet. */
  drawBody(ctx, outline, frame, tones) {
    const { colors, bottom } = this.gradient ?? { colors: tones.body, bottom: frame.max[1] };
    fill(ctx, outline, linear(ctx, colors, [0, frame.min[1]], [0, bottom]));
    at(ctx, frame.map([-38, -73]), frame.tilt, [clamp(frame.stretchX, 0.6, 1.5), clamp(frame.stretchY, 0.4, 1.3)], () =>
      stroke(ctx, new Shape().move([-5, 6]).quad([6, -7], [-2.5, -2]), css(WHITE, 0.38), 5));
  }
}

// MARK: Painting the face

const LENS_REACH = { none: 0, roundGlasses: 20, monocle: 20, heartGlasses: 20, sunglasses: 16, eyepatch: 16 };
const MOUTH_ROOM = { roundGlasses: 2.6, monocle: 2.6, heartGlasses: 2.6 };
const HIDDEN_EYES = { sunglasses: [-1, 1], eyepatch: [-1] };

/** The face and whatever is worn on it, riding the deformed body. */
class FacePainter {
  constructor(slime, frame, tones, hat) {
    const { eyewear } = slime.look, face = slime.face.expression;
    Object.assign(this, { slime, frame, tones, eyewear, face, gaze: slime.face.gaze });
    this.ink = css(tones.ink);
    // Features keep more of their shape than the goo around them; glass and metal undo part of the rest.
    this.scale = [Math.sqrt(clamp(frame.stretchX, 0.4, 1.8)), Math.pow(clamp(frame.stretchY, 0.2, 1.8), 0.45)];
    this.relief = [1, clamp(this.scale[0] / this.scale[1], 0.8, 1.35)];
    // Brows rise above whatever covers the eyes, and the mouth makes way for the lower rims.
    this.browRoom = eyewear === "none" ? 0 : eyewear === "sunglasses" ? 5 : 8;
    this.mouthRoom = MOUTH_ROOM[eyewear] ?? 0;
    // The face makes way for the hat.
    const [x, y] = frame.map(slime.faceCenter), brows = 12 + (7 + this.browRoom * 1.4) * face.brow;
    this.origin = [x, Math.max(y, Math.min(hat.brim + Math.max(Math.max(12, brows) * this.scale[1], LENS_REACH[eyewear] * this.scale[1] * this.relief[1]), -17))];
    this.chin = this.origin[1] + (19 + this.mouthRoom + 9 * face.mouthOpen) * this.scale[1];
  }

  draw(ctx) {
    const { origin, scale, relief, eyewear } = this, angle = this.frame.tilt * 0.9, rigid = [scale[0] * relief[0], scale[1] * relief[1]];
    const worn = eyewear === "none" ? null : new EyewearArt(eyewear, this.slime.facing, this.frame.outline.map((point) => {
      const local = rotate(sub(point, origin), -angle);
      return [local[0] / rigid[0], local[1] / rigid[1]];
    }), this.tones);
    at(ctx, origin, angle, scale, () => {
      if (worn) at(ctx, [0, 0], 0, relief, () => worn.drawContact(ctx));
      for (const side of [-1, 1]) if (!HIDDEN_EYES[eyewear]?.includes(side)) this.drawEye(ctx, side);
      this.drawMouth(ctx);
      // The eyepatch strap runs where the open eye's brow would be.
      for (const side of eyewear === "eyepatch" ? [-1] : [-1, 1]) this.drawBrow(ctx, side);
      if (worn) at(ctx, [0, 0], 0, relief, () => worn.draw(ctx));
      this.drawSweat(ctx);
    });
  }

  eyeCenter(side) { return [side * EYE_SPACING * (1 - 0.05 * Math.abs(this.slime.facing)), 0]; }

  drawEye(ctx, side) {
    // The far eye is a touch smaller when the slime turns.
    const { face, gaze, ink } = this, open = this.slime.face.openness, size = (side * this.slime.facing < 0 ? 0.95 : 1) * face.eyeScale;
    const drift = face.eyes === "open" ? [gaze[0] * 3.4, gaze[1] * 3] : [0, 0];
    at(ctx, add(this.eyeCenter(side), drift), 0, [size, size], () => {
      if (face.eyes === "open") this.drawOpenEye(ctx, side, open);
      else if (face.eyes === "joy") {
        stroke(ctx, new Shape().move([-7.8, 3.6]).curve([7.8, 3.6], [-5.6, -8.5 * open], [5.6, -8.5 * open]), ink, 4.2);
      } else if (face.eyes === "squeezed") {
        stroke(ctx, Shape.polyline([[side * 6.4, -6.2 * open], [side * -5.4, 0.4], [side * 6.4, 6.2 * open]]), ink, 4.2);
      } else {
        stroke(ctx, Shape.polyline(Array.from({ length: 35 }, (_, i) => {
          const t = i / 34, [x, y] = polar(0.6 + 8.6 * t, side * (t * 4.6 * PI + this.slime.time * 3.2));
          return [x, y * open];
        })), ink, 2.7);
      }
    });
  }

  drawOpenEye(ctx, side, open) {
    const rx = 7.4, ry = 9.8, { face, gaze, ink } = this;
    if (open <= 0.18) return stroke(ctx, new Shape().move([-rx, 1.5]).quad([rx, 1.5], [0, 5.5]), ink, 3);
    at(ctx, [0, 0], 0, [1 + (1 - open) * 0.12, open], () => {
      if (face.lid > 0.01) {
        // A heavy lid that falls toward the nose.
        const middle = -ry + face.lid * ry * 0.9, slant = face.lidSlant * side * -rx * 1.8;
        ctx.clip(Shape.polygon([[-14, middle - slant], [14, middle + slant], [14, 20], [-14, 20]]).path);
      }
      fill(ctx, Shape.ellipse([0, 0], rx, ry), ink);
      fill(ctx, Shape.ellipse([-2.2 + gaze[0], -3.9 + gaze[1]], 2.3, 2.7), css(WHITE));
    });
  }

  drawBrow(ctx, side) {
    const { face, gaze } = this;
    if (face.brow <= 0.02) return;
    at(ctx, add(this.eyeCenter(side), [gaze[0] * 2, -15.5 - this.browRoom - face.browLift + gaze[1] * 1.5]), side * -face.browSlant, null, () =>
      stroke(ctx, new Shape().move([-6.5, 0.8]).quad([6.5, 0.8], [0, -2]), css(this.tones.ink, face.brow), 3.6));
  }

  drawSweat(ctx) {
    if (this.face.sweat <= 0.05) return;
    const phase = (this.slime.time / 1.7) % 1, side = this.slime.facing > 0 ? -1 : 1;
    const fade = smoothstep(0, 0.15, phase) * (1 - smoothstep(0.75, 1, phase)) * this.face.sweat;
    at(ctx, [side * (42 + 5 * phase), -20 + 20 * phase * phase], side * -0.25, null, () => {
      const drop = new Shape().move([0, -8]).curve([0, 6], [3, -3], [8, 6]).curve([0, -8], [-8, 6], [-3, -3]);
      fill(ctx, drop, linear(ctx, [css([0.86, 0.97, 1], fade), css([0.42, 0.78, 1], fade)], [0, -8], [0, 6]));
      stroke(ctx, drop, css(WHITE, 0.9 * fade), 1);
      fill(ctx, Shape.ellipse([-1.6, 1.5], 1.1, 1.7), css(WHITE, fade));
    });
  }

  drawMouth(ctx) {
    const { face, gaze, ink } = this, { mouthWidth: width, mouthOpen: open } = face;
    at(ctx, [gaze[0] * 2 + this.slime.facing, 13 + this.mouthRoom + gaze[1] * 1.5], 0, null, () => {
      const corner = -face.smile * 1.6, sag = face.smile * 5.4, ripple = face.wave * 3.2;
      const lip = new Shape().move([-width, corner])
        .curve([width, corner], [-width * 0.35, corner + sag * 1.25 - ripple * 1.6], [width * 0.35, corner + sag * 1.25 + ripple * 1.6]);
      if (open <= 0.08) {
        stroke(ctx, lip, ink, 3.2);
        return this.drawTooth(ctx, [width * 0.36, corner + sag * 0.72]);
      }
      const depth = 5 + open * 11.5 + Math.max(sag, 0) * 0.6;
      const mouth = lip.curve([-width, corner], [width * 0.92, corner + depth * 1.15], [-width * 0.92, corner + depth * 1.15]).close();
      fill(ctx, mouth, ink);
      inside(ctx, mouth, () => glow(ctx, [1, 0.42, 0.5], face.tongue, [0, corner + depth * 0.86 + 1], width * 0.72, depth * 0.42, 0.8));
      stroke(ctx, mouth, ink, 2.4);
      if (face.eyes === "dizzy") {
        at(ctx, [width * 0.25, corner + depth * 0.5], -0.2 + 0.06 * Math.sin(this.slime.time * 2), null, () => {
          fill(ctx, Shape.roundedRect(-5, -2, 10, 15, 5), linear(ctx, [css([1, 0.36, 0.46]), css([1, 0.56, 0.62])], [0, -2], [0, 13]));
          stroke(ctx, Shape.polyline([[0, 0], [0, 7]]), css([0.82, 0.18, 0.32]), 1.4);
        });
      }
      this.drawTooth(ctx, [width * 0.42, corner + sag * 0.66]);
    });
  }

  /** One tiny crooked tooth. */
  drawTooth(ctx, spot) {
    if (this.face.tooth <= 0.05) return;
    at(ctx, spot, 0, [1, this.face.tooth], () =>
      fill(ctx, new Shape().move([-2.6, 0]).quad([0.4, 5], [-2.2, 4.2]).quad([2.6, -0.6], [2.4, 3.6]).close(), css(WHITE)));
  }
}
