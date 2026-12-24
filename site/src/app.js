{
const CMD = '{{CMD}}';
const root = document.documentElement, $ = id => document.getElementById(id);
const hero = $('hero'), cv = $('scene'), ctx = cv.getContext('2d', {alpha: false}), stage = $('stage');
const egg = $('mascot'), still = matchMedia('(prefers-reduced-motion: reduce)');
const HOT_REST = 5.9, COOL_REST = 21.28;
let mode = 'hot', began = 0, clock = 0, last = 0, seen = true, touched = 0, raf = 0;
let w = 0, h = 0, spot = {x: 0, y: 0, s: 1};

function measure() {
  const a = hero.getBoundingClientRect(), b = stage.getBoundingClientRect(), d = Math.min(2, devicePixelRatio || 1);
  w = a.width; h = a.height;
  cv.width = Math.round(w * d); cv.height = Math.round(h * d);
  ctx.setTransform(d, 0, 0, d, 0, 0);
  spot = {x: b.left - a.left + b.width / 2, y: b.top - a.top + b.height / 2, s: Math.min(b.width / 940, b.height / 1210)};
  paint();
}

// What happens when, in seconds after the button is pressed. `at` is when each
// stage starts; the page freezes over when "slow" does.
const AT = [1.7, 2.4, 3.0, 3.7, 5.0, 5.9, 6.6];
const part = (e, a, b) => Math.max(0, Math.min(1, (e - a) / (b - a)));
const stepAt = e => AT.slice(0, 6).reduce((n, a, i) => n + part(e, a, AT[i + 1]), 0);
function story(e) {
  if (e < AT[4]) return 9.7 + part(e, 0, AT[0]) * 2.5;
  if (e < AT[5]) return 12.2 + part(e, AT[4], AT[5]) * .8;
  if (e < AT[6]) return 13 + part(e, AT[5], AT[6]) * 5.6;
  return Math.min(COOL_REST, 18.61 + (e - AT[6]) * 1.2);
}

function paint() {
  const e = (performance.now() - began) / 1000;
  let hot = HOT_REST, cool = COOL_REST, k = mode === 'cool' ? 1 : 0, step = mode === 'hot' ? 0 : 6;
  if (mode === 'run') {
    hot = cool = story(e); step = stepAt(e); k = 1 - (1 - part(e, AT[4], AT[5])) ** 3;
    if (e >= AT[4]) setState('cool');
    if (cool >= COOL_REST) { mode = 'cool'; label(); }
  } else if (mode === 'undo') {
    k = (1 - part(e, 0, .7)) ** 2;
    if (e >= .7) mode = 'hot';
  }
  showStep(mode === 'undo' ? 0 : step);
  if (seen) frame(ctx, w, h, spot, clock, hot, cool, k, step);
}
let shown = -1;
function showStep(step) {
  const n = Math.floor(step), key = n + (step > n ? .5 : 0);
  if (key === shown) return;
  shown = key;
  root.dataset.step = n;
  document.querySelectorAll('.pipe li').forEach((li, i) => {
    li.className = i < n ? 'done' : step > i ? 'now' : '';
    li.toggleAttribute('aria-current', step > i && i >= n);
  });
}

// The cartoon rests when it is off screen, in a hidden tab, or left alone for
// 20 seconds. A page about busy background work should not be some.
function loop(now) {
  raf = 0;
  const busy = mode === 'run' || mode === 'undo';
  if (!busy && (still.matches || !seen || document.hidden || now - touched > 20000)) return;
  raf = requestAnimationFrame(loop);
  if (!busy && now - last < 32) return;
  clock += Math.min(.05, (now - last) / 1000); last = now;
  paint();
}
function wake() { touched = performance.now(); if (!raf) { last = touched; raf = requestAnimationFrame(loop); } }

function setState(s) {
  if (root.dataset.state === s) return;
  const chips = [...document.querySelectorAll('.chore')], from = chips.map(c => c.getBoundingClientRect());
  root.dataset.state = s;
  (s === 'cool' ? $('slow') : $('fast')).append(...chips);
  if (!still.matches) chips.forEach((c, i) => {
    const b = c.getBoundingClientRect();
    c.animate([{transform: `translate(${from[i].left - b.left}px,${from[i].top - b.top}px)`}, {transform: 'none'}],
      {duration: 650, delay: i * 60, easing: 'cubic-bezier(.3,1.3,.5,1)', fill: 'backwards'});
  });
  label(); drawEgg();
  $('say').textContent = s === 'cool' ? 'Slowed down, still running. Nothing was closed.' : 'Undone. Everything is back where it was.';
}
function label() {
  const cool = root.dataset.state === 'cool';
  document.querySelectorAll('.go').forEach(b => {
    b.disabled = mode === 'run';
    b.querySelector('b').textContent = cool && mode !== 'run' ? CMD + ' undo' : CMD;
    b.querySelector('span').textContent = mode === 'run' ? 'Running' : cool ? 'Put it back' : 'Try it on this page';
  });
}
function go() {
  const cool = root.dataset.state === 'cool';
  began = performance.now();
  if (still.matches) { mode = cool ? 'hot' : 'cool'; setState(mode); paint(); }
  else if (cool) { mode = 'undo'; setState('hot'); }
  else { mode = 'run'; if (!seen) began -= 1500; } // skip the typing nobody can see
  label(); wake();
}
function drawEgg() {
  const r = egg.getBoundingClientRect(), d = Math.min(2, devicePixelRatio || 1), c = egg.getContext('2d');
  egg.width = r.width * d; egg.height = r.height * d; c.setTransform(d, 0, 0, d, 0, 0);
  mascot(c, r.width, r.height, root.dataset.state === 'cool');
}

document.querySelectorAll('.go').forEach(b => b.addEventListener('click', go));
document.querySelectorAll('.copy').forEach(b => b.addEventListener('click', async () => {
  const code = $(b.dataset.for);
  try { await navigator.clipboard.writeText(code.textContent.trim()); b.textContent = 'Copied'; }
  catch { getSelection().selectAllChildren(code); b.textContent = 'Selected, press ⌘C'; }
  setTimeout(() => b.textContent = 'Copy', 2000);
}));
new IntersectionObserver(([e]) => { seen = e.intersectionRatio > .1; if (seen) wake(); }, {threshold: [0, .1, .2]}).observe(hero);
const sizes = new ResizeObserver(() => { measure(); drawEgg(); }); sizes.observe(hero); sizes.observe(egg);
['pointermove', 'scroll', 'keydown', 'touchstart'].forEach(n => addEventListener(n, wake, {passive: true}));
document.addEventListener('visibilitychange', wake);
Promise.all(['700 40px Bri', '40px JB'].map(f => document.fonts.load(f))).then(measure, measure);
label(); wake();
}
