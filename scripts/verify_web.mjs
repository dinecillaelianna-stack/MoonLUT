// First run: moon build cmd/web --release --target js
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import "../_build/js/release/build/cmd/web/web.js";

const lut = globalThis.MoonLUT;
const fixture = name => readFileSync(new URL("../examples/" + name, import.meta.url), "utf8");
const middle = new Uint8ClampedArray([128, 128, 128, 64]);
assert.throws(() => lut.apply(middle, false), /Load a .cube table/);
assert.throws(() => lut.load(null), TypeError);
assert.equal(lut.load(fixture("white-corner.cube")), 2);
assert.deepEqual(lut.apply(middle, false), Uint8Array.of(32, 32, 32, 64));
assert.deepEqual(lut.apply(middle, true), Uint8Array.of(128, 128, 128, 64));

// Reject bad inputs without replacing the previous table.
assert.throws(() => lut.load("LUT_3D_SIZE 2\n0 0 0"), /Line 3: expected 8 rows/);
assert.throws(() => lut.load("# test\nLUT_3D_SIZE 257"), /Line 2:/);
assert.throws(() => lut.apply(new Uint8Array(3), true), /multiple of four/);
assert.throws(() => lut.apply(new Uint16Array(4), true), TypeError);
assert.throws(() => lut.apply(middle, "false"), TypeError);
assert.deepEqual(lut.apply(middle, false), Uint8Array.of(32, 32, 32, 64));
assert.deepEqual(Array.from(middle), [128, 128, 128, 64]);

// Use a single load for two independent images. Exercise a subarray whose
// backing buffer has spare bytes on both sides, plus a browser-style input.
assert.equal(lut.load(fixture("swap.cube")), 2);
const full = Uint8Array.of(1, 22, 33, 44, 0, 255, 0, 1, 211, 2);
const first = full.subarray(1, 9);
const second = new Uint8ClampedArray([13, 100, 3, 255]);
for (const tetrahedral of [false, true]) {
  const out = lut.apply(first, tetrahedral);
  assert.deepEqual(out, Uint8Array.of(44, 33, 22, 0, 1, 0, 255, 211));
  assert.deepEqual(lut.apply(second, tetrahedral), Uint8Array.of(3, 100, 13, 255));
  assert.notEqual(out.buffer, first.buffer);
}
assert.deepEqual(full, Uint8Array.of(1, 22, 33, 44, 0, 255, 0, 1, 211, 2));
assert.deepEqual(Array.from(second), [13, 100, 3, 255]);

// Check the warm preset's two endpoint colors, including independent alpha.
assert.equal(lut.load(fixture("warm.cube")), 2);
const extremes = Uint8Array.of(0, 0, 0, 21, 255, 255, 255, 203);
for (const tetrahedral of [false, true]) {
  assert.deepEqual(lut.apply(extremes, tetrahedral), Uint8Array.of(11, 16, 28, 21, 255, 243, 208, 203));
}
console.log("MoonLUT JS passed: three presets, both samplers, repeated images, alpha, invalid inputs and cache.");
