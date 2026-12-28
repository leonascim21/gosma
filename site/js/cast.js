import { Slime } from "./slime/character.js";
import { Spring } from "./slime/math.js";
import { Stage, isCalm } from "./stage.js";

/** The size of the letters in slime units, which makes a slime about as wide as one of them. */
const EM = 300;
const TRACKING = -0.02 * EM;
/** How far the letters hide the slimes behind them. */
const SUNK = 42;
/** The first letter is a tall one, and so are some hats. */
const ROOM = 380;
const RISE = 0.55;

/** Narrower than usual, so that the round letters hide its feet. */
const NARROW = { scale: [0.8, 1.15] };

/** 0 to 1, and a little past it on the way. */
const popUp = (t) => 1 + 2.7 * (t - 1) ** 3 + 1.7 * (t - 1) ** 2;

/**
 * The name of the app across the whole page, with slimes standing behind its letters.
 * `cast` is one list of looks per letter.
 */
export class Cast {
  constructor(canvas, word, cast) {
    this.canvas = canvas;
    this.family = getComputedStyle(document.body).fontFamily;
    this.letters = [...word].map((text) => ({ text, dip: new Spring() }));
    this.members = this.letters.flatMap((letter, i) => cast[i].map((look, k) => {
      const slime = new Slime(look, { seed: i * 3 + k, posed: NARROW, facing: (i / (word.length - 1) - 0.5) * -0.7 });
      slime.isCalm = isCalm;
      return { slime, letter, along: (k + 1) / (cast[i].length + 1) };
    }));
    // From the outside in, never two at once.
    this.members.forEach((member, i) => { member.start = 0.1 + ((i * 5) % this.members.length) * 0.13; });
    this.time = isCalm ? 10 : 0;
    this.measure();
    this.stage = new Stage(canvas, {
      camera: (width) => ({ x: width * 0.03 - this.left * this.scaleFor(width), y: ROOM * this.scaleFor(width), scale: this.scaleFor(width) }),
      slimes: () => this.members.map(({ slime }) => slime),
      advance: (dt) => this.advance(dt),
      draw: (ctx) => this.draw(ctx),
    }).touchable();
    // The letters have other shapes until the font is there.
    document.fonts.load(this.font).then(() => {
      this.measure();
      this.fit();
      this.stage.resize();
    });
  }

  get font() { return `900 ${EM}px ${this.family}`; }

  scaleFor(width) { return (width * 0.94) / (this.right - this.left); }

  /** Finds where each letter is and how high it reaches. */
  measure() {
    const ctx = document.createElement("canvas").getContext("2d");
    ctx.font = this.font;
    let x = 0;
    for (const letter of this.letters) {
      const box = ctx.measureText(letter.text);
      Object.assign(letter, { x, from: x - box.actualBoundingBoxLeft, to: x + box.actualBoundingBoxRight, top: -box.actualBoundingBoxAscent });
      x += box.width + TRACKING;
    }
    this.left = this.letters[0].from;
    this.right = this.letters.at(-1).to;
    this.place();
  }

  /** The canvas is as tall as the letters need at this width. */
  fit() {
    const height = `${Math.ceil((ROOM + 26) * this.scaleFor(this.canvas.offsetWidth))}px`;
    if (this.canvas.style.height !== height) this.canvas.style.height = height;
  }

  place() {
    for (const { slime, letter, along, start } of this.members) {
      const risen = popUp(Math.min(Math.max((this.time - start) / RISE, 0), 1));
      slime.direction.root = [letter.from + (letter.to - letter.from) * along, letter.top + SUNK + letter.dip.value + 210 * (1 - risen)];
      if (this.time === 0 || isCalm) slime.root = slime.direction.root;
    }
  }

  advance(dt) {
    // They wait until there is enough of the letters to hide behind.
    if (this.time === 0 && this.canvas.getBoundingClientRect().top > innerHeight - this.canvas.offsetHeight * 0.6) return;
    const before = this.time;
    this.time += dt;
    for (const { letter, start } of this.members) {
      if (before >= start || this.time < start) continue;
      letter.dip.velocity += 300;
    }
    const step = Math.min(dt, 1 / 30);
    for (const { dip } of this.letters) dip.step(0, 17, 0.28, step);
    this.place();
    for (const { slime } of this.members) slime.advance(dt);
  }

  draw(ctx) {
    for (const { slime, letter } of this.members) {
      // What is lower than this is behind the word, also where the letters have holes.
      ctx.save();
      ctx.beginPath();
      ctx.rect(this.left - EM, -2 * EM, this.right - this.left + 2 * EM, 2 * EM + letter.top + letter.dip.value + SUNK);
      ctx.clip();
      slime.draw(ctx, { shadow: false });
      ctx.restore();
    }
    ctx.font = this.font;
    ctx.fillStyle = "#17161c";
    for (const { text, x, dip } of this.letters) ctx.fillText(text, x, dip.value);
  }
}
