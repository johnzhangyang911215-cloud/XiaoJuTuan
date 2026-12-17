'use strict';

// Exercise the web demo with a fake clock, local HTML IDs and a small DOM stand-in.
// Run from the repository root using Node.js. No browser or network is required.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const read = file => fs.readFileSync(file, 'utf8');
const controls = {};
for (const [, id] of read('docs/index.html').matchAll(/ id="([^"]+)"/g)) {
  controls[id] = {
    style: {}, hidden: true, naturalWidth: 512,
    querySelector() { return this.label ||= {}; },
    setAttribute(k, v) { this[k] = v; },
    getAttribute(k) { return this[k]; },
    removeAttribute(k) { delete this[k]; },
    replaceChildren(...options) { this.options = options; }
  };
}
const document = {
  documentElement: {},
  getElementById: id => controls[id],
  querySelectorAll: () => [],
  querySelector: () => ({})
};
const reduce = { matches: false, addEventListener(k, fn) { this.listener = fn; } };
let now = 0, fire, delay;
vm.runInNewContext(read('docs/pet.js'), {
  document, URL, URLSearchParams, location: new URL('https://example.org/?lang=zh'),
  history: { replaceState() {} }, navigator: { language: 'en-GB' },
  matchMedia: q => q.includes('reduced-motion') ? reduce : { matches: false },
  performance: { now: () => now },
  setTimeout(fn, ms) { fire = fn; delay = ms; return 1; },
  clearTimeout() { fire = undefined; },
  Option: function (text, value) { this.text = text; this.value = value; }
});
const { scenes, prev, next, lang, motion, poster, animated, tour } = controls;
const current = () => scenes.options[scenes.selectedIndex].value;
function choose(name) {
  scenes.selectedIndex = scenes.options.findIndex(item => item.value === name);
  scenes.onchange();
}

assert.equal(document.documentElement.lang, 'zh-Hans');
assert.equal(current(), 'running');
assert.equal(scenes.options.length, 9);
for (const { value } of scenes.options) {
  for (const suffix of ['.webp', '-still.webp']) {
    assert.ok(fs.statSync('docs/media/' + value + suffix).size > 0);
  }
}
prev.onclick();
assert.equal(current(), 'unknown');
next.onclick();
next.onclick();
assert.equal(current(), 'input');
const oldLoad = animated.onload;
next.onclick();
oldLoad();
assert.equal(animated.hidden, true);
animated.onload();
assert.equal(animated.hidden, false);
lang.onclick();
assert.equal(document.documentElement.lang, 'en');
assert.equal(current(), 'approval');
assert.equal(scenes.options[scenes.selectedIndex].text, 'Approval');
motion.onclick();
assert.equal(animated.src, undefined);
motion.onclick();
assert.ok(animated.src.endsWith('approval.webp'));
tour.onclick();
assert.equal(current(), 'running');
assert.equal(delay, 4000);
next.onclick();
assert.equal(fire, undefined);

tour.onclick();
const actual = [[now, current()]];
while (fire && actual.length < 32) {
  now += Math.round(delay);
  fire();
  actual.push([now, current()]);
}
const expected = [...read('mac/Rehearsal.swift').matchAll(/\(([0-9.]+), \.(\w+), \d\)/g)]
  .map(([, seconds, name]) => [Number(seconds) * 1000, name]);
assert.deepEqual(actual, expected);
assert.equal(now, 39000);
assert.equal(tour['aria-pressed'], 'false');
assert.equal(actual.filter(([, name]) => name === 'done').length, 1);

reduce.matches = true;
reduce.listener();
assert.equal(animated.src, undefined);
lang.onclick();
assert.equal(controls.panel.src, 'media/panel-zh.png');
choose('done');
const oldPoster = poster.onload;
oldPoster();
assert.equal(poster.style.visibility, 'visible');
choose('failed');
oldPoster();
assert.equal(poster.style.visibility, 'hidden', 'Never show a previous checkmark while loading a failure');
poster.onload();
assert.equal(poster.style.visibility, 'visible');
console.log('PASS web demo assets, scene controls, motion, delayed loads and native tour timings');
