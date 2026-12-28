import { Slime } from "./slime/character.js";
import { sub } from "./slime/math.js";

export const isCalm = matchMedia("(prefers-reduced-motion: reduce)").matches;

/** Sharp enough for any screen, without painting four times the pixels on the densest. */
const density = () => Math.min(devicePixelRatio || 1, 2);

// MARK: One clock for the whole page

const tickers = new Set();
let last = 0;

function frame(now) {
  const dt = Math.min((now - last) / 1000, 0.1);
  last = now;
  for (const tick of tickers) tick(dt);
  requestAnimationFrame(frame);
}
requestAnimationFrame((now) => { last = now; requestAnimationFrame(frame); });

/** Calls `tick` with the seconds since the last frame, for as long as the page is open. */
export const everyFrame = (tick) => tickers.add(tick);

// MARK: Stages

/**
 * A canvas with living slimes on it, which only move while it can be seen.
 * `camera(width, height)` says where the floor is and how large a slime unit is.
 */
export class Stage {
  isVisible = false;
  isPaused = false;
  held = null;

  constructor(canvas, { camera, advance, draw, slimes = () => [], canTouch = () => true }) {
    Object.assign(this, { canvas, ctx: canvas.getContext("2d"), findCamera: camera, advance, paint: draw, slimes, canTouch });
    new ResizeObserver(() => this.resize()).observe(canvas);
    new IntersectionObserver(([entry]) => { this.isVisible = entry.isIntersecting; }).observe(canvas);
    this.resize();
    everyFrame((dt) => {
      if (!this.isVisible || this.isPaused) return;
      this.advance(dt);
      this.draw();
    });
  }

  resize() {
    this.width = this.canvas.offsetWidth;
    this.height = this.canvas.offsetHeight;
    this.canvas.width = Math.round(this.width * density());
    this.canvas.height = Math.round(this.height * density());
    if (!this.width || !this.height) return;
    this.camera = this.findCamera(this.width, this.height);
    this.draw();
  }

  draw() {
    if (!this.camera) return;
    const { ctx, camera } = this, scale = density();
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, this.canvas.width, this.canvas.height);
    ctx.setTransform(scale * camera.scale, 0, 0, scale * camera.scale, scale * camera.x, scale * camera.y);
    this.paint(ctx);
  }

  // MARK: Touch

  /** Where the pointer is, in slime space. */
  locate(event) {
    const box = this.canvas.getBoundingClientRect();
    return [(event.clientX - box.left - this.camera.x) / this.camera.scale, (event.clientY - box.top - this.camera.y) / this.camera.scale];
  }

  slimeAt(event) {
    if (!this.camera || !this.isVisible || this.isPaused || !this.canTouch() || event.target.closest?.("a, button")) return null;
    const point = this.locate(event);
    return this.slimes().find((slime) => slime.contains(point)) ?? null;
  }

  /** Slimes on this stage can be poked and pulled. `area` hears the pointer, since the canvas may lie over text. */
  touchable(area = this.canvas) {
    let start = null, startedAt = 0;
    area.addEventListener("pointerdown", (event) => {
      const slime = event.button === 0 ? this.slimeAt(event) : null;
      if (!slime) return;
      this.held = slime;
      start = this.locate(event);
      startedAt = event.timeStamp;
      slime.grab(start);
      if (event.pointerType === "mouse") event.preventDefault();
      document.body.classList.add("holding");
    });
    addEventListener("pointermove", (event) => {
      if (this.held) return this.held.pull(sub(this.locate(event), start));
      if (event.pointerType !== "mouse" || !this.isVisible) return;
      area.classList.toggle("holds", Boolean(this.slimeAt(event)));
      // Whoever has nothing better to do watches the pointer.
      const point = this.camera && this.locate(event);
      for (const slime of this.slimes()) slime.glanceAt = point ? slime.gazeToward(point, 130) : null;
    });
    const end = (event) => {
      if (!this.held) return;
      const moved = Math.hypot(...sub(this.locate(event), start)) * this.camera.scale;
      // A poke is brief and in one place. Anything else was a pull.
      if (event.type === "pointerup" && event.timeStamp - startedAt < 350 && moved < 10) this.held.tickle();
      this.held.release();
      this.held = null;
      document.body.classList.remove("holding");
    };
    addEventListener("pointerup", end);
    // The finger turned out to be scrolling.
    addEventListener("pointercancel", end);
    return this;
  }
}

/** The room a single slime needs, hat and hop included, so every look keeps the same scale. */
export function portraitCamera(width, height) {
  const scale = Math.min(width / 208, height / 190);
  return { x: width / 2, y: height / 2 + 77 * scale, scale };
}

/** A stage for one slime. */
export function portrait(canvas, look, { camera = portraitCamera, ...options } = {}) {
  const slime = new Slime(look, options);
  slime.isCalm = isCalm;
  const stage = new Stage(canvas, {
    camera, slimes: () => [slime], advance: (dt) => slime.advance(dt), draw: (ctx) => slime.draw(ctx, options),
  });
  return { slime, stage };
}

/** A picture of a slime that holds still. */
export function still(canvas, look, { camera = portraitCamera, mood = "idle", facing = 0, seed = 0 } = {}) {
  const width = canvas.offsetWidth, height = canvas.offsetHeight, scale = density();
  if (!width || !height) return;
  canvas.width = Math.round(width * scale);
  canvas.height = Math.round(height * scale);
  const slime = new Slime(look, { mood, facing, seed }), ctx = canvas.getContext("2d"), view = camera(width, height);
  // Long enough for the goo to settle, and past any blink.
  for (let i = 0; i < 12; i++) slime.advance(1 / 30);
  slime.face.openness = 1;
  ctx.setTransform(scale * view.scale, 0, 0, scale * view.scale, scale * view.x, scale * view.y);
  slime.draw(ctx);
}
