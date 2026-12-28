import { STEP, pose, squash } from "./body.js";
import { Shape, WHITE, blend, css, fill, linear } from "./draw.js";
import { Slime, direction, hop } from "./character.js";
import { TONES } from "./look.js";
import { add, clamp, hash01, length, mix, mixPt, mul, smoothstep, sub } from "./math.js";

const { PI } = Math;

// MARK: The attack

const BEATS = { launch: 0.28, impact: 0.7, burst: 0.77, flat: 0.88, rebound: 1, landing: 1.36, finish: 1.95 };
/** For people who asked for less motion: nobody leaves the floor. */
const CALM = { launch: 0.25, impact: 0.3, burst: 0.3, flat: 0.5, rebound: 0.62, landing: 0.62, finish: 1.1 };

/** The attack as a function of time. The soft bodies chase these poses, which is where the jiggle comes from. */
class Attack {
  time = 0;
  done = new Set();

  constructor({ from, attacker, victim, isKnockout, isCalm }) {
    Object.assign(this, { from, isKnockout, isCalm });
    this.beats = isCalm ? CALM : isKnockout ? { ...BEATS, finish: 2.35 } : BEATS;
    this.attackerHome = attacker.direction.root;
    this.victimHome = victim.direction.root;
    this.contact = add(this.victimHome, [0, -victim.height * 0.86]);
    this.perch = add(this.victimHome, [0, -22]);
    this.side = this.victimHome[0] > this.attackerHome[0] ? 1 : -1;
  }

  /** True once, the first time a beat has been reached. */
  reaches(beat) {
    if (this.time < this.beats[beat] || this.done.has(beat)) return false;
    this.done.add(beat);
    return true;
  }

  /** How fast physics runs; almost frozen while the blow sinks in. */
  get pace() { return !this.isCalm && this.time >= this.beats.impact && this.time < this.beats.burst ? 0.06 : 1; }

  get shake() {
    const age = this.time - this.beats.burst;
    return this.isCalm || age <= 0 || age >= 0.4 ? 0 : (this.isKnockout ? 6 : 4) * Math.exp(-age * 11) * Math.cos(age * 62);
  }

  /** A ballistic arc, stretched along the direction of travel. */
  fly(start, end, rise, flight) {
    const velocity = add(sub(end, start), [0, -4 * rise * (1 - 2 * flight)]);
    return {
      root: add(mixPt(start, end, flight), [0, -4 * rise * flight * (1 - flight)]),
      pose: pose({
        air: smoothstep(0, 0.18, flight),
        stretch: 0.2 * clamp(Math.abs(velocity[1] / (4 * rise)), 0, 1),
        // Mostly upright: a slime that travels lying down reads as a sausage, not as a jump.
        stretchAngle: Math.atan2(velocity[1], velocity[0] * 0.4),
      }),
    };
  }

  get attacker() {
    const { time, beats, side, attackerHome, contact, perch, isKnockout } = this;
    const cue = direction({ mood: "attacking", root: attackerHome, lookAt: [side, 0], isStaged: true });
    if (this.isCalm) {
      cue.pose = { ...squash(time < beats.impact ? mix(1, 0.86, smoothstep(0, beats.launch, time)) : 1), lean: 0.1 * side };
      if (time > beats.landing) cue.mood = isKnockout ? "victorious" : "happy";
    } else if (time < beats.launch) {
      // Sink back like a loaded spring.
      const load = smoothstep(0, beats.launch * 0.85, time);
      cue.pose = { ...squash(mix(1, 0.68, load)), lean: -0.2 * load * side };
    } else if (time < beats.impact) {
      const flight = (time - beats.launch) / (beats.impact - beats.launch);
      Object.assign(cue, this.fly(attackerHome, contact, 78, flight), { lookAt: [side * 0.4, flight > 0.5 ? 1 : 0.2] });
    } else if (time < beats.burst) {
      Object.assign(cue, { root: contact, pose: { ...squash(0.8), air: 0.8 } });
    } else if (time < beats.rebound) {
      const sink = 1 - Math.pow(1 - Math.min((time - beats.burst) / (beats.flat - beats.burst), 1), 3);
      Object.assign(cue, { root: mixPt(contact, perch, sink), pose: { ...squash(mix(0.8, 0.74, sink)), air: 0.35 } });
    } else if (time < beats.landing) {
      Object.assign(cue, this.fly(perch, attackerHome, 62, (time - beats.rebound) / (beats.landing - beats.rebound)), { mood: "happy" });
    } else {
      cue.mood = isKnockout ? "victorious" : "happy";
      const phase = time - beats.landing - 0.16;
      if (isKnockout && phase > 0) {
        const leap = hop(phase, 40);
        Object.assign(cue, { pose: leap.pose, root: add(attackerHome, [0, -leap.hop]) });
      }
    }
    return cue;
  }

  get victim() {
    const { time, beats, side, isCalm } = this, fallen = this.isKnockout && time >= beats.burst;
    const cue = direction({ root: this.victimHome, isStaged: true });
    if (time < 0.12 && !isCalm) {
      cue.isStaged = false;
    } else if (time < beats.impact) {
      // Sees it coming and shrinks away.
      const fear = smoothstep(0.12, beats.impact - 0.05, time);
      Object.assign(cue, { mood: "worried", pose: { ...squash(mix(1, 0.88, fear)), lean: 0.12 * fear * side } });
    } else if (time < beats.burst) {
      Object.assign(cue, { mood: "hurt", pose: squash(0.72) });
    } else if (time < beats.rebound) {
      cue.mood = "hurt";
      cue.pose = isCalm ? (fallen ? pose({ melt: 1 }) : squash(0.66)) : pose({ scale: [1, 0.72], melt: 0.85 });
    } else {
      cue.mood = fallen ? "knockedOut" : "hurt";
      if (fallen) cue.pose = pose({ melt: 1 });
      cue.isStaged = fallen || time < beats.landing;
    }
    return cue;
  }
}

// MARK: Goo in the air

const GRAVITY = 1700, STRAND_LIFE = 0.24, SPLAT_LIFE = 0.75;

/** Goo knocked out of a slime: droplets and strands that fly, fall and splat on the floor. */
class GooBurst {
  age = 0;

  constructor(center, { count, power, reach, tones, seed }) {
    this.tones = tones;
    this.droplets = Array.from({ length: count }, (_, i) => {
      const random = (salt) => hash01(i + 1, seed + salt);
      // Fan out evenly, with some disorder.
      const fan = ((i + 0.2 + 0.6 * random(1)) / count) * 2 - 1, start = add(center, [fan * 62, -14 - 20 * random(2)]);
      const up = (260 + 330 * random(3)) * power * (1 - 0.35 * Math.abs(fan)), flight = (2 * up) / GRAVITY + 0.06;
      const target = clamp(center[0] + fan * (70 + 95 * random(4)) * power, -reach, reach), isStrand = i % 3 === 0;
      return {
        position: start,
        velocity: [(target - start[0]) / flight, -up],
        radius: isStrand ? 7 + 4.5 * random(5) : 2.6 + 6 * random(5) * random(6),
        ground: 1 + 11 * random(7),
        root: isStrand ? add(center, [fan * 56, -12]) : null,
        landedAt: null,
      };
    });
  }

  get isOver() { return this.droplets.every((drop) => drop.landedAt !== null && this.age - drop.landedAt > SPLAT_LIFE); }
  get airborne() { return this.droplets.filter((drop) => drop.landedAt === null); }

  step(dt) {
    this.age += dt;
    for (const drop of this.airborne) {
      drop.velocity[1] += GRAVITY * dt;
      drop.position = add(drop.position, mul(drop.velocity, dt));
      if (drop.velocity[1] > 0 && drop.position[1] >= drop.ground) {
        drop.position[1] = drop.ground;
        drop.landedAt = this.age;
      }
    }
  }

  /** Small puddles that spread and dry out. */
  drawSplats(ctx) {
    for (const { position: [x, floor], radius, landedAt } of this.droplets) {
      if (landedAt === null) continue;
      const time = this.age - landedAt, fade = 1 - smoothstep(SPLAT_LIFE * 0.4, SPLAT_LIFE, time);
      if (fade <= 0) continue;
      const rx = radius * (1 + 1.1 * (1 - Math.exp(-time * 22))), ry = radius * (0.42 + 0.5 * Math.exp(-time * 26)), y = floor - ry * 0.4;
      ctx.save();
      ctx.globalAlpha *= fade;
      fill(ctx, Shape.ellipse([x, y], rx, ry), linear(ctx, [css(this.tones.base), css(blend(this.tones.base, this.tones.deep, 0.3))], [0, y - ry], [0, y + ry * 1.3]));
      fill(ctx, Shape.ellipse([x - rx * 0.35, y - ry * 0.35], rx * 0.28, ry * 0.2), css(WHITE, 0.3));
      ctx.restore();
    }
  }

  /** Airborne goo. All of it is one shape, so droplets close together fuse and strands stay hooked to the body. */
  drawGoo(ctx) {
    const airborne = this.airborne;
    if (!airborne.length) return;
    const goo = new Path2D(), life = this.age / STRAND_LIFE;
    for (const { position: [x, y], velocity, radius, root } of airborne) {
      const long = 1 + Math.min(length(velocity) / 1100, 0.6), angle = Math.atan2(velocity[1], velocity[0]);
      goo.moveTo(x, y);
      goo.ellipse(x, y, radius * long, radius / Math.sqrt(long), angle, 0, 2 * PI);
      if (!root || life >= 1) continue;
      // Thins out in the middle until it snaps.
      for (let i = 0; i < 22; i++) {
        const t = i / 22, thick = mix(10, radius * 0.8, t) * (1 - life * (0.45 + 0.9 * Math.sin(t * PI)));
        if (thick <= 1) continue;
        const [sx, sy] = add(mixPt(root, [x, y], t), [0, 10 * Math.sin(t * PI) * life]);
        goo.moveTo(sx + thick, sy);
        goo.arc(sx, sy, thick, 0, 2 * PI);
      }
    }
    ctx.fillStyle = linear(ctx, [css(this.tones.base), css(blend(this.tones.base, this.tones.deep, 0.3))], [0, -110], [0, 6]);
    ctx.fill(goo);
    for (const { position: [x, y], radius } of airborne) {
      if (radius > 3.5) fill(ctx, Shape.ellipse([x - radius * 0.3, y - radius * 0.35], radius * 0.28, radius * 0.24), css(WHITE, 0.38));
    }
  }
}

// MARK: The scene

export const HOME = 92;

/** The fight: both slimes, the attack being acted out, those waiting, and the goo in the air. */
export class Arena {
  queue = [];
  bursts = [];
  current = null;
  remainder = STEP / 2;
  count = 0;

  constructor(left, right, { isCalm = false, spread = HOME, onImpact = null, onFinished = null } = {}) {
    Object.assign(this, { isCalm, spread, onImpact, onFinished });
    this.left = new Slime(left, { facing: 0.8, seed: 3, root: [-spread, 0] });
    this.right = new Slime(right, { facing: -0.8, seed: 7, root: [spread, 0] });
    for (const slime of this.slimes) slime.isCalm = isCalm;
  }

  get slimes() { return [this.left, this.right]; }
  get isFighting() { return Boolean(this.current || this.queue.length); }
  get shake() { return this.current?.shake ?? 0; }

  /** `from` is "left" or "right". */
  attack(from, { isKnockout = false } = {}) {
    for (const slime of this.slimes) slime.release();
    this.queue.push({ from, isKnockout });
  }

  /** Both slimes back on their feet. */
  reset() {
    this.queue = [];
    this.current = null;
    this.standDown();
    for (const slime of this.slimes) Object.assign(slime, { mood: "idle", vitality: 1 });
  }

  standDown() {
    this.left.direction = direction({ root: [-this.spread, 0] });
    this.right.direction = direction({ root: [this.spread, 0] });
  }

  advance(dt) {
    this.remainder += Math.min(dt, 0.1);
    while (this.remainder >= STEP) {
      this.remainder -= STEP;
      this.step(STEP);
    }
  }

  step(dt) {
    if (!this.current && this.queue.length) {
      const { from, isKnockout } = this.queue.shift(), [attacker, victim] = from === "left" ? this.slimes : [this.right, this.left];
      this.current = new Attack({ from, attacker, victim, isKnockout, isCalm: this.isCalm });
    }
    const pace = this.current?.pace ?? 1;
    if (this.current) this.perform(dt);
    for (const slime of this.slimes) slime.advance(dt * pace);
    for (const burst of this.bursts) burst.step(dt * pace);
    this.bursts = this.bursts.filter((burst) => !burst.isOver);
  }

  perform(dt) {
    const show = this.current, isLeft = show.from === "left", [attacker, victim] = isLeft ? this.slimes : [this.right, this.left];
    show.time += dt;
    attacker.direction = show.attacker;
    victim.direction = show.victim;
    if (show.time < show.beats.impact && victim.direction.isStaged) {
      const toward = add(sub(attacker.root, victim.root), [0, -40]);
      victim.direction.lookAt = mul(toward, 1 / Math.max(length(toward), 1));
    }
    if (show.reaches("impact")) {
      attacker.squish(this.isCalm ? 0 : 200);
      victim.squish(this.isCalm ? 160 : 260);
      this.onImpact?.(show);
    }
    if (show.reaches("burst")) {
      this.bursts.push(new GooBurst(victim.root, {
        count: this.isCalm ? 9 : show.isKnockout ? 56 : 44, power: this.isCalm ? 0.45 : show.isKnockout ? 1.25 : 1.1,
        reach: this.spread + 103, tones: TONES[victim.look.color], seed: ++this.count * 3.7,
      }));
      if (!this.isCalm) {
        victim.squish(180);
        victim.hat.pop(show.isKnockout ? 720 : 560, isLeft ? 170 : -170);
      }
    }
    if (show.reaches("landing")) attacker.squish(this.isCalm ? 0 : 380);
    if (show.time < show.beats.finish) return;
    this.current = null;
    if (show.isKnockout) {
      attacker.mood = "victorious";
      victim.mood = "knockedOut";
    }
    this.standDown();
    this.onFinished?.(show);
  }

  draw(ctx) {
    ctx.save();
    ctx.translate(0, this.shake);
    for (const burst of this.bursts) burst.drawSplats(ctx);
    for (const burst of this.bursts) burst.drawGoo(ctx);
    // The attacker lands on top, so it goes last.
    for (const slime of this.current?.from === "left" ? [this.right, this.left] : this.slimes) slime.draw(ctx);
    ctx.restore();
  }
}
