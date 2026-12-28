import { Cast } from "./cast.js";
import { qrCode } from "./qr.js";
import { Arena } from "./slime/arena.js";
import { Slime } from "./slime/character.js";
import { css, blend } from "./slime/draw.js";
import { COLORS, EYEWEAR, HATS, NECKWEAR, TONES, look } from "./slime/look.js";
import { Spring, clamp, hash01, mix, smoothstep } from "./slime/math.js";
import { Stage, everyFrame, isCalm, portrait, still } from "./stage.js";

const $ = (selector, root = document) => root.querySelector(selector);
const $$ = (selector, root = document) => [...root.querySelectorAll(selector)];
const title = (text) => text[0].toUpperCase() + text.slice(1);

/** The visitor's slime. Every place that shows it adds itself to `wearers`. */
let mine = look("grape");
const RIVAL = look("tangerine", "beanie");
const wearers = [];

// MARK: Layout, measured once and again on resize

/** Distance from the top of the page, unmoved by any transform on the element itself. */
function pageTop(element) {
  let top = 0;
  for (let node = element; node; node = node.offsetParent) top += node.offsetTop;
  return top;
}

const measures = [];
/** Runs `measure` now and whenever the page changes size. */
function onLayout(measure) {
  measures.push(measure);
  measure();
}
let lastWidth = innerWidth;
new ResizeObserver(() => {
  const isNewWidth = innerWidth !== lastWidth;
  lastWidth = innerWidth;
  for (const measure of measures) measure({ isNewWidth });
}).observe(document.body);

// MARK: Hero

const hero = $(".hero");
const heroArena = new Arena(mine, RIVAL, { isCalm, spread: 98, onImpact: () => meter.land() });
const heroStage = new Stage($(".hero-stage"), {
  // As large as fits under the words; a jump may pass in front of them.
  camera: (width, height) => ({ x: width / 2, y: height * 0.9, scale: Math.min(width / 400, (height * 0.29) / 125) }),
  slimes: () => heroArena.slimes,
  canTouch: () => !heroArena.isFighting,
  advance: (dt) => heroArena.advance(dt),
  draw: (ctx) => heroArena.draw(ctx),
}).touchable(hero);
wearers.push(() => { heroArena.left.look = mine; });

if (!isCalm && scrollY < 40) {
  // They plop in, one after the other.
  heroArena.slimes.forEach((slime, i) => {
    slime.direction.root = [slime.root[0], -420];
    slime.root = slime.direction.root;
    const start = 0.25 + i * 0.22, fall = 0.42;
    let time = 0;
    const drop = (dt) => {
      if (time > start + fall || !heroStage.isVisible) return;
      time += dt;
      const t = clamp((time - start) / fall, 0, 1);
      if (!heroArena.current) slime.direction.root = [slime.direction.root[0], -420 * (1 - t * t)];
      if (t === 1) slime.squish(420);
    };
    everyFrame(drop);
  });
}

// MARK: The visitor's own health: the page is one of the apps

const meter = {
  root: $("#meter"),
  note: $("#meter-note"),
  health: 100,
  /** Hits taken so far, and the scroll position that costs each. */
  taken: 0,
  prices: [],
  slime: portrait($(".meter-slime"), mine, { camera: (w, h) => ({ x: w / 2, y: h * 0.88, scale: Math.min(w / 172, h / 138) }) }).slime,

  measure() {
    // The first comes at once, the last knocks the slime out at the very end.
    const first = innerHeight * 0.12, end = document.documentElement.scrollHeight - innerHeight;
    const last = Math.min(finale.start - innerHeight * 0.12, end - 8);
    this.prices = Array.from({ length: 10 }, (_, i) => mix(first, last, i / 9));
  },

  /** Charges for how far down the page is now. What is lost stays lost. */
  charge() {
    const due = this.prices.filter((price) => scrollY >= price).length;
    if (due <= this.taken) return;
    const isFirst = this.taken === 0, isLast = due === 10;
    this.taken = due;
    if (isFirst) this.explain();
    if (isLast) {
      finale.knockOut();
      // Whoever rushed past the last blow pays for it all the same.
      return void setTimeout(() => this.land(), 2000);
    }
    // While the big slimes are in view, the blow is theirs to deal.
    if (scrollY < innerHeight * 0.6 && !heroArena.isFighting) heroArena.attack("right");
    else this.land();
  },

  /** The blow lands: the bar drops to what the hits so far have cost. */
  land() {
    const health = 100 - this.taken * 10;
    if (health >= this.health) return;
    const lost = this.health - health;
    this.show(health);
    this.slime.squish(isCalm ? 160 : 460);
    this.slime.direction.mood = "hurt";
    clearTimeout(this.recovery);
    this.recovery = setTimeout(() => { this.slime.direction.mood = null; }, 700);
    const number = document.createElement("span");
    number.className = "meter-hit";
    number.textContent = `−${lost}`;
    number.addEventListener("animationend", () => number.remove());
    this.root.append(number);
  },

  show(health) {
    this.health = health;
    this.root.style.setProperty("--health", health / 100);
    this.root.setAttribute("aria-label", `Your slime: ${health} of 100 health`);
    $(".meter-number", this.root).textContent = health;
    this.slime.vitality = health / 100;
    this.slime.mood = health === 0 ? "knockedOut" : health <= 30 ? "worried" : "idle";
  },

  explain() {
    this.note.classList.add("shown");
    setTimeout(() => this.note.classList.remove("shown"), 3200);
  },

  heal() {
    this.taken = 0;
    this.show(100);
    this.slime.tickle();
  },
};
wearers.push(() => { meter.slime.look = mine; });

// MARK: How a duel works

const how = {
  section: $(".how"),
  steps: $$(".step"),
  screens: $$(".screen"),
  phone: $(".phone"),
  buddies: $$(".phone-buddy"),
  step: -1,

  measure() {
    this.start = pageTop(this.section);
    this.length = this.section.offsetHeight - innerHeight;
  },

  scroll() {
    const progress = clamp((scrollY - this.start) / this.length, 0, 1);
    this.show(Math.min(Math.floor(progress * 4), 3));
    if (isCalm) return;
    // It turns to face you in the middle of every step, and away between them.
    const within = (progress * 4) % 1, turn = progress === 1 ? 1 : within, away = Math.sin((turn - 0.5) * Math.PI);
    const arriving = clamp((this.start - scrollY) / innerHeight, -0.2, 1);
    this.phone.style.transform = `translateY(${arriving * 14}vh) rotateY(${-7 - away * 9}deg) rotateX(${3 - progress * 6}deg) rotate(${arriving * 7}deg)`;
    // Beside the phone there is less room on a phone.
    const drift = innerWidth > 860 ? 1 : 0.3;
    this.buddies[0].style.transform = `translateY(${mix(26, -14, progress) * drift + arriving * 30}vh) rotate(${mix(9, 3, progress)}deg)`;
    this.buddies[1].style.transform = `translateY(${mix(10, -34, progress) * drift + arriving * 55}vh) rotate(${mix(-8, 5, progress)}deg)`;
  },

  show(step) {
    if (step === this.step) return;
    this.step = step;
    this.steps.forEach((element, i) => element.classList.toggle("on", i === step));
    this.screens.forEach((element, i) => element.classList.toggle("on", i === step));
    blocked.stage.isPaused = step !== 1;
    countdown.stage.isPaused = step !== 2;
    duelStage.isPaused = step !== 3;
    if (step === 3) bout.wait = 0.7;
  },
};

const blocked = portrait($(".block-slime"), mine, { mood: "worried", seed: 2 });
const countdown = portrait($(".activity-slime"), mine, {
  mood: "worried", seed: 4, camera: (w, h) => ({ x: w / 2, y: h * 0.86, scale: Math.min(w / 172, h / 138) }),
});
wearers.push(() => { blocked.slime.look = mine; countdown.slime.look = mine; });

// The clock on the Lock Screen runs for real, from wherever it is.
let secondsLeft = 14 * 60 + 59;
const clock = $(".clock"), clockBar = $(".activity-bar i");
everyFrame((dt) => {
  if (how.step !== 2) return;
  secondsLeft = secondsLeft > 1 ? secondsLeft - dt : 15 * 60;
  const whole = Math.floor(secondsLeft), text = `${Math.floor(whole / 60)}:${String(whole % 60).padStart(2, "0")}`;
  if (clock.textContent === text) return;
  clock.textContent = text;
  clockBar.style.transform = `scaleX(${secondsLeft / 900})`;
});

/** A duel that goes on by itself on the phone's last screen. */
const MIA = look("sky", "crown");
const bout = {
  left: 60, right: 50, wait: 1, turn: 0, log: [],
  arena: new Arena(mine, MIA, { isCalm, onImpact: (hit) => bout.land(hit), onFinished: (hit) => { bout.wait = hit.isKnockout ? 4 : 1.4; } }),

  advance(dt) {
    this.arena.advance(dt);
    if (this.arena.isFighting) return;
    this.wait -= dt;
    if (this.wait > 0) return;
    if (!this.left || !this.right) {
      this.arena.reset();
      Object.assign(this, { left: 60, right: 50, wait: 1.6, log: [] });
      return this.show();
    }
    const from = hash01(this.turn++, 4) > 0.52 ? "left" : "right", victim = from === "left" ? "right" : "left";
    this.arena.attack(from, { isKnockout: this[victim] <= 10 });
  },

  land({ from }) {
    const victim = from === "left" ? "right" : "left";
    this[victim] -= 10;
    this.log = [victim, ...this.log].slice(0, 3);
    this.show();
  },

  show() {
    for (const side of ["left", "right"]) {
      const health = this[side], fighter = $(`.${side}-health`).parentElement, slime = this.arena[side];
      $("b", fighter).textContent = health;
      $(".health i", fighter).style.width = `${health}%`;
      fighter.style.setProperty("--color", css(TONES[slime.look.color].base));
      slime.vitality = health / 100;
      if (health) slime.mood = health <= 30 ? "worried" : "idle";
    }
    $(".duel-log").replaceChildren(...this.log.map((side) => {
      const row = document.createElement("li"), when = document.createElement("span");
      row.style.setProperty("--color", css(TONES[this.arena[side].look.color].base));
      when.textContent = "just now";
      row.append(`${side === "left" ? "You" : "Mia"} −10`, when);
      return row;
    }));
    $(".duel-note").textContent = !this.left ? "You’re a puddle. Mia wins this one."
      : !this.right ? "You win! Mia is a puddle now." : "Every 15 min in your apps costs 10 health.";
  },
};
const duelStage = new Stage($(".duel-stage"), {
  camera: (width, height) => ({ x: width / 2, y: height * 0.92, scale: width / 400 }),
  advance: (dt) => bout.advance(dt),
  draw: (ctx) => bout.arena.draw(ctx),
});
wearers.push(() => { bout.arena.left.look = mine; bout.show(); });

// MARK: The giant

const giantCanvas = $(".giant");
/** Where the page cuts it off, in slime space. Its body goes on as the section below. */
const CUT = -21;
// Squat, so that it fills a wide screen without its face leaving it.
const giant = portrait(giantCanvas, mine, {
  seed: 11, posed: { scale: [1.24, 0.86] }, shadow: false,
  camera: (width, height) => ({ x: width / 2, y: height - CUT * (width / 158), scale: width / 158 }),
});
giant.stage.touchable();
onLayout(() => {
  // Room for the tallest hat, which reaches up into the section before.
  const unit = innerWidth / 158, hat = Math.round(unit * 48), height = `${Math.round(unit * (112 + CUT)) + hat}px`;
  if (giantCanvas.style.height === height) return;
  giantCanvas.style.height = height;
  giantCanvas.style.marginTop = `${-hat}px`;
});

const RULES = { minutes: [5, 10, 15, 30, 60], damage: [10, 20, 25, 50], cooldown: [15, 30, 60] };
const rules = { minutes: 15, damage: 10, cooldown: 30 };
const asTime = (minutes) => {
  if (minutes < 60) return `${minutes}\u00a0min`;
  return minutes % 60 ? `${Math.floor(minutes / 60)}h\u00a0${minutes % 60}m` : `${minutes / 60}h`;
};
const ruleText = (rule) => (rule === "damage" ? `${rules.damage}` : rule === "minutes" && rules.minutes === 60 ? "hour" : asTime(rules[rule]));
const RULE_NAMES = { minutes: "Time per hit", damage: "Damage per hit", cooldown: "Time away to reset the timer" };

for (const button of $$("[data-rule]")) {
  const { rule } = button.dataset;
  const label = () => button.setAttribute("aria-label", `${RULE_NAMES[rule]}: ${ruleText(rule)}. Change it.`);
  label();
  button.addEventListener("animationend", () => button.classList.remove("bump"));
  button.addEventListener("click", () => {
    const choices = RULES[rule];
    rules[rule] = choices[(choices.indexOf(rules[rule]) + 1) % choices.length];
    button.textContent = ruleText(rule);
    button.classList.remove("bump");
    void button.offsetWidth;
    button.classList.add("bump");
    label();
    giant.slime.squish(isCalm ? 80 : 260);
    foretell();
  });
}

/** How long the visitor would last, with the rival closing in the more time they spend. */
const daily = {
  input: $("#daily"),
  bar: $(".track-bar i"),
  slime: new Slime(RIVAL, { seed: 9 }),
  at: new Spring(),

  get share() { return (this.input.value - this.input.min) / (this.input.max - this.input.min); },

  /** From one end of the bar to the other, in slime space. The browser keeps the thumb inside it, too. */
  place() {
    const { width, camera } = this.stage, thumb = parseFloat(getComputedStyle(this.input.parentElement).getPropertyValue("--thumb")) * 16;
    const x = mix(thumb / 2, width - thumb / 2, this.at.value);
    this.slime.direction.root = [x / camera.scale, 0];
    this.bar.style.transform = `scaleX(${x / width})`;
  },

  advance(dt) {
    if (isCalm) this.at.value = this.share; else this.at.step(this.share, 16, 0.8, Math.min(dt, 1 / 30));
    this.slime.facing = clamp(this.at.velocity * 1.4, -1, 1);
    this.place();
    this.slime.advance(dt);
  },
};
daily.slime.isCalm = isCalm;
daily.at.value = daily.share;
daily.stage = new Stage($(".track-slime"), {
  camera: (width, height) => ({ x: 0, y: height - 16, scale: height / 178 }),
  advance: (dt) => daily.advance(dt),
  draw: (ctx) => daily.slime.draw(ctx, { shadow: false }),
});
// It must not be lost against a section of its own color.
wearers.push(() => { daily.slime.look = mine.color === RIVAL.color ? MIA : RIVAL; });

function foretell() {
  const hits = Math.ceil(100 / rules.damage), total = hits * rules.minutes, minutes = daily.input.value * 60, day = Math.ceil(total / minutes);
  $("#total").textContent = `${hits} hits and your slime is a puddle, ${asTime(total)} in all.`;
  $("#daily-time").textContent = asTime(minutes);
  $("#last-day").textContent = `day\u00a0${day}`;
  daily.input.setAttribute("aria-valuetext", `${asTime(minutes)} a day`);
  // Harsh terms are its problem too, and good news for the rival.
  giant.slime.mood = total <= 60 || day === 1 ? "worried" : "idle";
  daily.slime.mood = day === 1 ? "victorious" : day >= 7 ? "worried" : "idle";
}
daily.input.addEventListener("input", foretell);
foretell();

/** The goo hangs from the end of the section, further the more of it has gone by. */
const drips = {
  svg: $(".drips"),
  path: $(".drips path"),
  sway: new Spring(),

  measure() {
    this.top = pageTop(this.svg.parentElement) + this.svg.parentElement.offsetHeight;
    this.width = this.svg.parentElement.offsetWidth;
    const count = Math.max(4, Math.round(this.width / 150));
    this.hanging = Array.from({ length: count }, (_, i) => ({
      x: ((i + 0.5 + (hash01(i, 1) - 0.5) * 0.4) / count) * this.width,
      half: mix(16, 34, hash01(i, 2)) * Math.min(1, this.width / 900 + 0.35),
      reach: mix(0.18, 1, hash01(i, 3) ** 1.4),
    }));
    this.draw(0);
  },

  draw(dt) {
    const seen = clamp((scrollY + innerHeight - this.top) / innerHeight, 0, 1.15), longest = Math.min(330, this.width * 0.42);
    if (dt && (seen <= 0 || scrollY > this.top + 400)) return;
    if (!isCalm && dt) this.sway.step(clamp(velocity / 2600, -1, 1), 9, 0.22, Math.min(dt, 1 / 30));
    const edge = 12;
    let line = `M0,-2 L0,${edge}`;
    for (const { x, half, reach } of this.hanging) {
      // A wide foot narrows into a neck, which ends in a heavier drop.
      const neck = half * 0.78, foot = half * 1.9, shoulder = edge + half * 1.5;
      const low = shoulder + half * 0.5 + longest * reach * (isCalm ? 0.6 : smoothstep(0, 1.1, seen)) * (1 - this.sway.value * 0.35);
      const side = (s) => [x + s * foot, x + s * neck * 1.05, x + s * neck, x + s * half];
      const [l0, l1, l2, l3] = side(-1), [r0, r1, r2, r3] = side(1), swell = mix(shoulder, low, 0.5);
      line += ` L${l0},${edge} C${l1 - half * 0.25},${edge} ${l2},${edge + half * 0.5} ${l2},${shoulder}`
        + ` C${l2},${swell} ${l3},${swell} ${l3},${low} A${half},${half} 0 0 0 ${r3},${low}`
        + ` C${r3},${swell} ${r2},${swell} ${r2},${shoulder} C${r2},${edge + half * 0.5} ${r1 + half * 0.25},${edge} ${r0},${edge}`;
    }
    this.path.setAttribute("d", `${line} L${this.width},${edge} L${this.width},-2 Z`);
  },
};

// MARK: Dressing up

const mirror = portrait($(".mirror-stage"), mine, { seed: 6 });
mirror.stage.touchable();
wearers.push(() => { mirror.slime.look = mine; giant.slime.look = { ...mine, neckwear: "none" }; });

const swatches = $(".colors");
for (const color of COLORS) {
  const button = document.createElement("button");
  button.type = "button";
  button.dataset.color = color;
  button.style.setProperty("--swatch", css(TONES[color].base));
  button.setAttribute("aria-label", title(color));
  button.addEventListener("click", () => wear({ color }));
  swatches.append(button);
}

/** Close enough to see what is worn, whatever the slot. */
const CLOSE_UP = {
  hat: (w, h) => ({ x: w / 2, y: h * 1.16, scale: w / 150 }),
  eyewear: (w, h) => ({ x: w / 2, y: h * 1.12, scale: w / 112 }),
  neckwear: (w, h) => ({ x: w / 2, y: h * 0.86, scale: w / 132 }),
};
const slots = Object.entries({ hat: HATS, eyewear: EYEWEAR, neckwear: NECKWEAR }).flatMap(([slot, items]) =>
  Object.entries(items).map(([item, name]) => {
    const button = document.createElement("button"), canvas = document.createElement("canvas");
    button.type = "button";
    button.setAttribute("aria-label", name);
    button.title = name;
    button.append(canvas);
    button.addEventListener("click", () => wear({ [slot]: item }));
    $(`[data-slot="${slot}"]`).append(button);
    return { slot, item, button, canvas };
  }));

function paintSlots() {
  for (const { slot, item, canvas } of slots) still(canvas, { ...look(mine.color), [slot]: item }, { camera: CLOSE_UP[slot] });
}

function wear(changes) {
  const isNewColor = changes.color && changes.color !== mine.color;
  mine = { ...mine, ...changes };
  dress();
  if (isNewColor) paintSlots();
  mirror.slime.tickle();
}

function dress() {
  const tones = TONES[mine.color], style = document.documentElement.style;
  style.setProperty("--you", css(tones.base));
  style.setProperty("--you-light", css(blend(tones.base, tones.light, 0.3)));
  style.setProperty("--you-low", css(blend(tones.base, tones.deep, 0.22)));
  style.setProperty("--you-ink", css(tones.ink));
  // It has to reach the color of the section exactly where that takes over.
  giant.slime.gradient = { colors: [css(blend(tones.base, tones.light, 0.35)), css(tones.base)], bottom: CUT - 1 };
  for (const update of wearers) update();
  for (const button of swatches.children) if (button.dataset.color) button.setAttribute("aria-pressed", button.dataset.color === mine.color);
  for (const { slot, item, button } of slots) button.setAttribute("aria-pressed", mine[slot] === item);
}

const anyOf = (items) => items[Math.floor(Math.random() * items.length)];
$("#shuffle").addEventListener("click", () => wear(look(
  anyOf(COLORS.filter((color) => color !== mine.color)), anyOf(Object.keys(HATS)), anyOf(Object.keys(EYEWEAR)), anyOf(Object.keys(NECKWEAR)))));

const PARADES = [
  ["lemon,wizard", "sky,none,sunglasses", "cherry,partyHat,none,bell", "mint,headphones", "bubblegum,crown,heartGlasses", "lime,sprout,none,scarf",
    "grape,halo,roundGlasses", "tangerine,none,eyepatch,medal", "sky,bow,none,bell", "lemon,beanie,monocle", "cherry,none,none,scarf", "mint,partyHat", "bubblegum,none,roundGlasses,bowtie"],
  ["lime,crown,sunglasses", "grape,wizard,none,scarf", "tangerine,sprout", "sky,headphones,heartGlasses", "lemon,none,none,bowtie", "cherry,halo,eyepatch",
    "bubblegum,beanie,none,medal", "mint,none,monocle,bowtie", "lime,partyHat,roundGlasses", "grape,bow,none,bell", "tangerine,crown,none,medal", "sky,none,none,scarf", "lemon,sprout,sunglasses"],
];
$$(".parade > div").forEach((row, i) => {
  for (const wanted of PARADES[i]) {
    const canvas = document.createElement("canvas");
    canvas.dataset.still = wanted;
    row.append(canvas);
  }
});

// MARK: Privacy

// Too big for its corner, and trying to look like nobody in particular.
const incognito = portrait($(".private-slime"), look("mint", "none", "sunglasses", "scarf"), {
  seed: 8, facing: 0.7, camera: (w, h) => ({ x: w * 0.36, y: h * 0.94, scale: Math.min(w / 150, h / 136) }),
});
incognito.stage.touchable();

// MARK: The end

const finale = {
  section: $(".finale"),
  arena: new Arena(mine, RIVAL, {
    isCalm, spread: 98,
    onImpact: () => meter.land(),
  }),
  measure() { this.start = pageTop(this.section); },
  knockOut() { this.arena.attack("right", { isKnockout: true }); },
};
finale.arena.left.vitality = 0.1;
finale.arena.left.health = 0.1;
finale.arena.left.mood = "worried";
new Stage($(".finale-stage"), {
  camera: (width, height) => ({ x: width / 2, y: height * 0.94, scale: Math.min(width / 400, (height * 0.27) / 125) }),
  slimes: () => finale.arena.slimes,
  canTouch: () => !finale.arena.isFighting,
  advance: (dt) => finale.arena.advance(dt),
  draw: (ctx) => finale.arena.draw(ctx),
}).touchable(finale.section);
wearers.push(() => { finale.arena.left.look = mine; });

$("#again").addEventListener("click", () => {
  let isHome = false;
  const wait = () => {
    if (isHome || scrollY > 4) return;
    isHome = true;
    removeEventListener("scroll", wait);
    meter.heal();
    heroArena.reset();
    finale.arena.reset();
    Object.assign(finale.arena.left, { vitality: 0.1, mood: "worried" });
  };
  addEventListener("scroll", wait, { passive: true });
  scrollTo({ top: 0, behavior: isCalm ? "auto" : "smooth" });
});

/** For whoever reads this on a computer. Made from the link, so there is only one place to change it. */
const code = qrCode($("[data-app-store]").href);
if (code) {
  const scan = $("#scan");
  $("svg", scan).setAttribute("viewBox", `0 0 ${code.length} ${code.length}`);
  $("path", scan).setAttribute("d", code.flatMap((row, y) => row.map((isDark, x) => (isDark ? `M${x},${y}h1v1h-1z` : ""))).join(""));
  scan.hidden = false;
  portrait($(".scan-slime"), look("bubblegum", "headphones"), { seed: 5, facing: -0.6 }).stage.touchable();
}

const cast = new Cast($(".cast"), "Gosma", [
  [mine], [RIVAL], [look("sky", "crown", "roundGlasses")], [look("bubblegum", "bow"), look("lime", "sprout")], [look("lemon", "partyHat")],
]);
wearers.push(() => { cast.members[0].slime.look = mine; });

// MARK: Parallax

const floating = $$("[data-depth]").map((element) => ({ element, depth: Number(element.dataset.depth) }));
const sliding = $$("[data-slide]").map((element) => ({ element, speed: Number(element.dataset.slide) }));
let velocity = 0, lastScroll = scrollY;

function moveLayers() {
  if (isCalm) return;
  if (scrollY < innerHeight * 1.5) {
    for (const { element, depth } of floating) element.style.transform = `translate3d(0, ${scrollY * depth}px, 0)`;
  }
  for (const { element, speed, top } of sliding) {
    const passed = scrollY + innerHeight - top;
    if (passed > -200 && passed < innerHeight * 2) element.style.transform = `translate3d(${(passed - innerHeight * 0.6) * speed}px, 0, 0)`;
  }
}

// MARK: Go

const stills = $$("canvas[data-still]");
const paintStills = () => stills.forEach((canvas, i) => still(canvas, look(...canvas.dataset.still.split(",")), { seed: i, facing: (hash01(i, 6) - 0.5) * 1.2 }));

dress();
paintStills();
paintSlots();
onLayout((change) => {
  cast.fit();
  finale.measure();
  meter.measure();
  how.measure();
  drips.measure();
  for (const slide of sliding) slide.top = pageTop(slide.element.parentElement);
  if (change?.isNewWidth) {
    paintStills();
    paintSlots();
  }
  how.scroll();
  moveLayers();
});

// Opened halfway down: that much has been paid already, so no blow for it.
meter.taken = Math.min(meter.prices.filter((price) => scrollY >= price).length, 9);
meter.show(100 - meter.taken * 10);

everyFrame((dt) => {
  if (dt > 0) velocity = mix(velocity, (scrollY - lastScroll) / dt, 0.2);
  drips.draw(dt);
  if (scrollY === lastScroll) return;
  lastScroll = scrollY;
  meter.charge();
  how.scroll();
  moveLayers();
});
