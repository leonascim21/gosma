import { blend, css } from "./draw.js";

// Everything a player can pick, with the names the app gives it.

export const HATS = {
  none: "No hat", sprout: "Sprout", crown: "Crown", partyHat: "Party hat", beanie: "Beanie",
  wizard: "Wizard hat", bow: "Bow", halo: "Halo", headphones: "Headphones",
};
export const EYEWEAR = {
  none: "No eyewear", roundGlasses: "Round glasses", sunglasses: "Sunglasses", heartGlasses: "Heart glasses",
  monocle: "Monocle", eyepatch: "Eyepatch",
};
export const NECKWEAR = { none: "Nothing around the neck", bowtie: "Bow tie", scarf: "Scarf", medal: "Medal", bell: "Bell" };

/** `light` and `deep` shift hue instead of adding white or black, which is what keeps the goo juicy. */
const tones = (base, light, deep, ink) => ({
  base, light, deep, ink,
  body: [css(blend(base, light, 0.3)), css(base), css(blend(base, deep, 0.22))],
});

export const TONES = {
  grape: tones([0.66, 0.42, 0.98], [0.85, 0.71, 1], [0.46, 0.2, 0.92], [0.17, 0.06, 0.38]),
  bubblegum: tones([1, 0.46, 0.75], [1, 0.77, 0.89], [0.94, 0.2, 0.63], [0.38, 0.03, 0.24]),
  cherry: tones([1, 0.32, 0.38], [1, 0.64, 0.61], [0.88, 0.07, 0.34], [0.36, 0.01, 0.11]),
  tangerine: tones([1, 0.56, 0.18], [1, 0.8, 0.46], [0.98, 0.34, 0.1], [0.38, 0.09, 0.02]),
  lemon: tones([1, 0.82, 0.15], [1, 0.95, 0.55], [1, 0.61, 0.05], [0.38, 0.18, 0.02]),
  lime: tones([0.53, 0.85, 0.22], [0.81, 0.97, 0.5], [0.18, 0.71, 0.25], [0.04, 0.24, 0.09]),
  mint: tones([0.16, 0.84, 0.68], [0.61, 0.98, 0.86], [0, 0.64, 0.68], [0, 0.22, 0.27]),
  sky: tones([0.24, 0.66, 1], [0.63, 0.89, 1], [0.16, 0.4, 0.97], [0.03, 0.11, 0.4]),
};
export const COLORS = Object.keys(TONES);

export const look = (color, hat = "none", eyewear = "none", neckwear = "none") => ({ color, hat, eyewear, neckwear });

/** Dark enough to stand out on white, even for a lemon slime. */
export const onWhite = (color) => css(blend(TONES[color].deep, [0.09, 0.086, 0.11], 0.4));
