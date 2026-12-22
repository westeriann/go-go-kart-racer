// Renders the soundtrack and every sound effect to WAV files, ready for pack_audio.gd.
//
//   node tools/bake_audio.mjs <output folder>
//   godot --headless --path . --script res://tools/pack_audio.gd -- <output folder>
//
// All of it is original and generated here: nine sequenced tunes in the style of an early
// 2000s console racer, and synthesised effects. Baking them means the game only plays files
// back, instead of computing every sample while you race.
import fs from 'node:fs';
import path from 'node:path';

const SR = 32000;
const TAU = Math.PI * 2;
const out = process.argv[2];
if (!out) { console.error('usage: node bake_audio.mjs <output folder>'); process.exit(1); }
fs.mkdirSync(path.join(out, 'music'), { recursive: true });
fs.mkdirSync(path.join(out, 'sfx'), { recursive: true });

// ---------------------------------------------------------------- helpers

let seed = 1;
const srand = (s) => { seed = s >>> 0 || 1; };
const rnd = () => { seed ^= seed << 13; seed >>>= 0; seed ^= seed >>> 17; seed ^= seed << 5; seed >>>= 0; return seed / 4294967296; };
const noise = () => rnd() * 2 - 1;
const hz = (m) => 440 * 2 ** ((m - 69) / 12);
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));

// State-variable filter: returns [low, band, high].
function svf() {
  let s1 = 0, s2 = 0;
  return (x, fc, q = 0.7) => {
    const g = Math.tan(Math.PI * Math.min(fc, SR * 0.45) / SR), k = 1 / q;
    const a1 = 1 / (1 + g * (g + k)), a2 = g * a1, a3 = g * a2;
    const v3 = x - s2, v1 = a1 * s1 + a2 * v3, v2 = s2 + a2 * s1 + a3 * v3;
    s1 = 2 * v1 - s1; s2 = 2 * v2 - s2;
    return [v2, v1, x - k * v1 - v2];
  };
}

// Band-limited saw and pulse (polyBLEP), so high notes stay clean.
function blep(t, dt) {
  if (t < dt) { t /= dt; return t + t - t * t - 1; }
  if (t > 1 - dt) { t = (t - 1) / dt; return t * t + t + t + 1; }
  return 0;
}
function saw(phase0 = 0) {
  let p = phase0;
  return (f) => { const dt = f / SR; p += dt; if (p >= 1) p -= 1; return 2 * p - 1 - blep(p, dt); };
}
function pulse(duty = 0.5) {
  let p = 0;
  return (f) => {
    const dt = f / SR; p += dt; if (p >= 1) p -= 1;
    return (p < duty ? 1 : -1) + blep(p, dt) - blep((p + 1 - duty) % 1, dt);
  };
}
function sine(p0 = 0) { let p = p0; return (f, pm = 0) => { p += f / SR; if (p >= 1) p -= 1; return Math.sin(TAU * p + pm); }; }

// Attack / decay / sustain / release envelope for a note held for `len` seconds.
function env(t, len, a, d, s, r) {
  const hold = t < a ? t / a : t < a + d ? 1 - (1 - s) * (t - a) / d : s;
  return t < len ? hold : hold * Math.max(0, 1 - (t - len) / r);
}

// ---------------------------------------------------------------- instruments
// Each returns { tail, fn(t, len, f) -> sample }.

const I = {
  // Bright pulse lead with late vibrato.
  pulse: () => { const a = pulse(0.25), b = pulse(0.5), f1 = svf(); return { tail: 0.12, fn: (t, len, f) => {
    const v = f * (1 + 0.007 * Math.sin(TAU * 5.8 * t) * clamp((t - 0.16) * 6, 0, 1));
    return f1(a(v) * 0.6 + b(v * 1.004) * 0.4, 4600 + 2500 * Math.exp(-t * 9))[0] * env(t, len, 0.004, 0.12, 0.7, 0.1) * 0.5; } }; },
  // Twangy surf guitar: a plucked string with tremolo and a little drive.
  surf: () => { let line = null, i = 0, last = 0; return { tail: 0.45, fn: (t, len, f) => {
    if (!line) { line = new Float64Array(Math.max(2, Math.round(SR / f - 0.5))); let lp = 0; for (let k = 0; k < line.length; k++) { lp += (noise() - lp) * 0.65; line[k] = lp; } }
    const x = line[i]; const y = x * 0.5 + last * 0.5; last = x; line[i] = y * 0.9975; i = (i + 1) % line.length;
    const trem = 1 - 0.28 * (0.5 + 0.5 * Math.sin(TAU * 7.5 * t));
    return Math.tanh(x * 3.2) * trem * (t < len ? 1 : Math.exp(-(t - len) * 11)) * 0.62; } }; },
  // Synth brass: the filter opens as the note speaks.
  brass: () => { const a = saw(), b = saw(0.3), c = saw(0.6), f1 = svf(); return { tail: 0.12, fn: (t, len, f) => {
    const cut = 500 + 3600 * (1 - Math.exp(-t * 32)) * (0.55 + 0.45 * Math.exp(-t * 3));
    const v = f * (1 + 0.005 * Math.sin(TAU * 5.2 * t) * clamp((t - 0.22) * 5, 0, 1));
    return f1((a(v) + b(v * 1.006) + c(v * 0.995)) / 3, cut, 0.9)[0] * env(t, len, 0.018, 0.1, 0.8, 0.09) * 0.78; } }; },
  // Trance supersaw.
  super: () => { const s = [0, 0.2, 0.45, 0.7, 0.9].map(saw), d = [0.988, 0.995, 1, 1.006, 1.013], f1 = svf(); return { tail: 0.2, fn: (t, len, f) => {
    let x = 0; for (let k = 0; k < 5; k++) x += s[k](f * d[k]);
    return f1(x / 5, 1800 + 5200 * Math.exp(-t * 5))[0] * env(t, len, 0.005, 0.18, 0.65, 0.18) * 0.85; } }; },
  // Glassy FM bell.
  bell: () => { const c = sine(), m = sine(); return { tail: 0.9, fn: (t, len, f) =>
    c(f, m(f * 3.5) * 2.4 * Math.exp(-t * 6)) * Math.exp(-t * 3.6) * (t < 0.002 ? t / 0.002 : 1) * 0.6 }; },
  // Wooden marimba.
  marimba: () => { const a = sine(), b = sine(), c = sine(); return { tail: 0.35, fn: (t, len, f) =>
    (a(f) * Math.exp(-t * 6.5) + b(f * 3.98) * Math.exp(-t * 19) * 0.38 + c(f * 9.9) * Math.exp(-t * 45) * 0.16) * (t < 0.0015 ? t / 0.0015 : 1) * 0.72 }; },
  // Haunted fairground organ with a slow wobble.
  organ: () => { const h = [1, 2, 3, 4, 6].map(() => sine(rnd())), g = [0.5, 1, 0.32, 0.5, 0.2], r = [0.5, 1, 1.5, 2, 3]; return { tail: 0.06, fn: (t, len, f) => {
    let x = 0; const v = f * (1 + 0.004 * Math.sin(TAU * 6.3 * t));
    for (let k = 0; k < 5; k++) x += h[k](v * r[k]) * g[k];
    return x / 2.5 * env(t, len, 0.008, 0.05, 0.92, 0.05) * (1 - 0.16 * Math.sin(TAU * 6.3 * t)) * 0.8; } }; },
  // Theremin: a wailing sine for the ghosts.
  theremin: () => { const a = sine(), b = sine(); return { tail: 0.18, fn: (t, len, f) => {
    const v = f * (1 - 0.06 * Math.exp(-t * 14)) * (1 + 0.017 * Math.sin(TAU * 5.4 * t));
    return (a(v) + b(v * 2) * 0.16) * env(t, len, 0.05, 0.1, 0.9, 0.16) * 0.5; } }; },
  // Driven lead for the battle arena.
  shred: () => { const a = saw(), b = saw(0.5), f1 = svf(); return { tail: 0.1, fn: (t, len, f) => {
    const v = f * (1 + 0.009 * Math.sin(TAU * 6 * t) * clamp((t - 0.14) * 7, 0, 1));
    return f1(Math.tanh((a(v) + b(v * 1.5) * 0.5) * 3.5), 3200, 0.8)[0] * env(t, len, 0.004, 0.08, 0.85, 0.08) * 0.42; } }; },
  // Short chord voice.
  stab: () => { const a = saw(rnd()), b = pulse(0.4), f1 = svf(); return { tail: 0.08, fn: (t, len, f) =>
    f1(a(f) * 0.6 + b(f * 1.005) * 0.4, 700 + 2600 * Math.exp(-t * 14))[0] * env(t, len, 0.003, 0.14, 0.35, 0.07) * 0.5 }; },
  // Clean strummed chop.
  chop: () => { let line = null, i = 0, last = 0; return { tail: 0.12, fn: (t, len, f) => {
    if (!line) { line = new Float64Array(Math.max(2, Math.round(SR / f - 0.5))); for (let k = 0; k < line.length; k++) line[k] = noise(); }
    const x = line[i]; const y = x * 0.55 + last * 0.45; last = x; line[i] = y * 0.99; i = (i + 1) % line.length;
    return x * (t < len ? 1 : Math.exp(-(t - len) * 40)) * 0.5; } }; },
  // Soft pad.
  pad: () => { const a = saw(rnd()), b = saw(rnd()), f1 = svf(); return { tail: 0.5, fn: (t, len, f) =>
    f1((a(f * 0.997) + b(f * 1.004)) * 0.5, 1100)[0] * env(t, len, 0.12, 0.2, 0.8, 0.45) * 0.45 }; },
  // Basses.
  finger: () => { const a = saw(), b = sine(), f1 = svf(); return { tail: 0.05, fn: (t, len, f) =>
    (f1(a(f), 260 + 1500 * Math.exp(-t * 16), 1.2)[0] * 0.7 + b(f) * 0.6) * env(t, len, 0.004, 0.16, 0.7, 0.05) * 0.8 }; },
  slap: () => { const c = sine(), m = sine(), s = sine(); return { tail: 0.05, fn: (t, len, f) =>
    (c(f, m(f * 2) * 3.2 * Math.exp(-t * 18)) * 0.7 + s(f) * 0.5) * env(t, len, 0.002, 0.2, 0.55, 0.05) * 0.85 }; },
  growl: () => { const a = saw(), b = pulse(0.5), s = sine(), f1 = svf(); return { tail: 0.05, fn: (t, len, f) =>
    (Math.tanh(f1(a(f) + b(f * 1.008), 380 + 1500 * Math.exp(-t * 9), 1.6)[0] * 1.8) * 0.55 + s(f) * 0.5) * env(t, len, 0.003, 0.12, 0.8, 0.05) * 0.78 }; },
};

const D = {
  kick: () => { let p = 0; return { len: 0.32, fn: (t) => { p += (46 + 190 * Math.exp(-t * 38)) / SR; return Math.tanh(Math.sin(TAU * p) * 1.6) * Math.exp(-t * 10) + noise() * Math.exp(-t * 260) * 0.3; } }; },
  snare: () => { const f = svf(), a = sine(), b = sine(); return { len: 0.26, fn: (t) => f(noise(), 2400, 0.6)[2] * Math.exp(-t * 17) * 0.62 + (a(188) + b(278) * 0.6) * Math.exp(-t * 26) * 0.42 }; },
  rim: () => { const a = sine(), f = svf(); return { len: 0.06, fn: (t) => (a(1650) * 0.5 + f(noise(), 3200, 2)[1] * 0.6) * Math.exp(-t * 90) }; },
  clap: () => { const f = svf(); return { len: 0.24, fn: (t) => { const n = f(noise(), 1500, 1.4)[1]; const e = t < 0.03 ? 1 - (t % 0.01) * 65 : Math.exp(-(t - 0.03) * 20); return n * Math.max(0, e) * 0.95; } }; },
  hat: () => { const f = svf(); return { len: 0.06, fn: (t) => f(noise(), 8200, 0.8)[2] * Math.exp(-t * 85) * 0.42 }; },
  open: () => { const f = svf(); return { len: 0.24, fn: (t) => f(noise(), 7600, 0.8)[2] * Math.exp(-t * 15) * 0.34 }; },
  shaker: () => { const f = svf(); return { len: 0.09, fn: (t) => f(noise(), 6400, 1)[1] * Math.sin(Math.PI * clamp(t / 0.085, 0, 1)) * 0.36 }; },
  sleigh: () => { const a = [5210, 6330, 7480, 8900].map(() => sine(rnd())), fr = [5210, 6330, 7480, 8900]; return { len: 0.14, fn: (t) => { let x = 0; for (let k = 0; k < 4; k++) x += a[k](fr[k]); return x * 0.07 * (Math.exp(-t * 30) + 0.5 * Math.exp(-Math.abs(t - 0.045) * 90)); } }; },
  tom: (f0 = 150) => { let p = 0; return { len: 0.3, fn: (t) => { p += f0 * (1 + 0.7 * Math.exp(-t * 22)) / SR; return Math.sin(TAU * p) * Math.exp(-t * 11) * 0.8 + noise() * Math.exp(-t * 90) * 0.15; } }; },
  crash: () => { const f = svf(); return { len: 1.6, fn: (t) => f(noise(), 5200, 0.6)[2] * Math.exp(-t * 2.9) * 0.42 }; },
};

// ---------------------------------------------------------------- mixer

class Mix {
  constructor(sec, loop) { this.n = Math.round(sec * SR); this.loop = loop; this.L = new Float64Array(this.n); this.R = new Float64Array(this.n); this.wetL = new Float64Array(this.n); this.wetR = new Float64Array(this.n); }
  // Notes that ring past the end wrap to the start, so loops have no seam.
  play(at, dur, fn, vol, pan = 0, wet = 0) {
    const i0 = Math.round(at * SR), m = Math.round(dur * SR);
    const l = vol * Math.cos((pan + 1) * Math.PI / 4) * 1.2, r = vol * Math.sin((pan + 1) * Math.PI / 4) * 1.2;
    for (let i = 0; i < m; i++) {
      let j = i0 + i; if (j >= this.n) { if (!this.loop) break; j %= this.n; }
      const x = fn(i / SR);
      this.L[j] += x * l; this.R[j] += x * r;
      if (wet) { this.wetL[j] += x * l * wet; this.wetR[j] += x * r * wet; }
    }
  }
  note(inst, at, len, midi, vol, pan, wet) { const v = I[inst](); const f = hz(midi); this.play(at, len + v.tail, (t) => v.fn(t, len, f), vol, pan, wet); }
  drum(kind, at, vol, pan = 0, wet = 0, arg) { const v = D[kind](arg); this.play(at, v.len, v.fn, vol, pan, wet); }
  // Ping-pong delay on the wet bus, run twice round the loop so it is already ringing.
  delay(time, fb, level) {
    const d = Math.round(time * SR), bl = new Float64Array(d), br = new Float64Array(d); let i = 0;
    for (let pass = 0; pass < (this.loop ? 2 : 1); pass++) for (let k = 0; k < this.n; k++) {
      const a = bl[i], b = br[i];
      bl[i] = this.wetL[k] + b * fb; br[i] = this.wetR[k] * 0.4 + a * fb; i = (i + 1) % d;
      if (pass === (this.loop ? 1 : 0)) { this.L[k] += a * level; this.R[k] += b * level; }
    }
  }
  // Small Schroeder room.
  room(level, decay = 0.78) {
    const mk = (n, g) => { const b = new Float64Array(n); let i = 0, lp = 0; return (x) => { const y = b[i]; lp += (y - lp) * 0.6; b[i] = x + lp * g; i = (i + 1) % n; return y; }; };
    const ap = (n) => { const b = new Float64Array(n); let i = 0; return (x) => { const y = b[i]; b[i] = x + y * 0.5; i = (i + 1) % n; return y - x * 0.5; }; };
    const cl = [1116, 1277, 1422, 1617].map((x) => mk(Math.round(x * SR / 44100 * 1.1), decay)), cr = [1139, 1300, 1445, 1640].map((x) => mk(Math.round(x * SR / 44100 * 1.1), decay));
    const al = [ap(403), ap(247)], ar = [ap(419), ap(263)];
    for (let pass = 0; pass < (this.loop ? 2 : 1); pass++) for (let k = 0; k < this.n; k++) {
      const x = this.wetL[k] + this.wetR[k]; let a = 0, b = 0;
      for (const c of cl) a += c(x); for (const c of cr) b += c(x);
      a = al[1](al[0](a)); b = ar[1](ar[0](b));
      if (pass === (this.loop ? 1 : 0)) { this.L[k] += a * level * 0.18; this.R[k] += b * level * 0.18; }
    }
  }
  // Soft-clip to a target loudness, so every song sits at the same level.
  master(rms) {
    let s = 0; for (let k = 0; k < this.n; k++) s += (this.L[k] ** 2 + this.R[k] ** 2) / 2;
    const g = rms / Math.sqrt(s / this.n);
    for (let k = 0; k < this.n; k++) { this.L[k] = Math.tanh(this.L[k] * g * 1.1) * 0.92; this.R[k] = Math.tanh(this.R[k] * g * 1.1) * 0.92; }
  }
  save(file, mono = false) {
    const ch = mono ? 1 : 2, b = Buffer.alloc(44 + this.n * ch * 2);
    b.write('RIFF', 0); b.writeUInt32LE(36 + this.n * ch * 2, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(ch, 22);
    b.writeUInt32LE(SR, 24); b.writeUInt32LE(SR * ch * 2, 28); b.writeUInt16LE(ch * 2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(this.n * ch * 2, 40);
    let peak = 0, sum = 0;
    for (let k = 0; k < this.n; k++) {
      const l = mono ? (this.L[k] + this.R[k]) / 2 : this.L[k], r = this.R[k];
      peak = Math.max(peak, Math.abs(l), mono ? 0 : Math.abs(r)); sum += l * l;
      b.writeInt16LE(Math.round(clamp(l, -1, 1) * 32767), 44 + k * ch * 2);
      if (!mono) b.writeInt16LE(Math.round(clamp(r, -1, 1) * 32767), 46 + k * 4);
    }
    fs.writeFileSync(path.join(out, file), b);
    return { peak, rms: Math.sqrt(sum / this.n), sec: this.n / SR };
  }
}

// ---------------------------------------------------------------- songs
// Melodies are scale degrees, one token per eighth note: "." holds, "-" rests, "a/b" is two
// sixteenths, ' is an octave up, a comma an octave down, # a semitone up. Chords are scale
// degrees too (M forces a major third). Drum, chord and bass patterns are 16 steps a bar.

const MAJOR = [0, 2, 4, 5, 7, 9, 11], MINOR = [0, 2, 3, 5, 7, 8, 10], MIXO = [0, 2, 4, 5, 7, 9, 10];

const SONGS = [
  { file: 'menu', bpm: 110, key: 67, scale: MIXO, swing: 0.12, lead: 'brass', echo: 'pulse', chord: 'chop', bass: 'slap',
    chords: { A: '1 7 4 1', B: '4 1 4 7' },
    A: ['- 5 . 6 1\' . 5 .', '- 4 . 7 2\' . 7 .', '- 6 . 1\' 4\' . 3\' 1\'', '1\' . 5 6 5 3 1 .'],
    A2: ['- 5 . 6 1\' . 5 .', '- 4 . 7 2\' . 7 .', '- 6 . 1\' 4\' . 3\' 1\'', '3\' . 2\' 1\' 5 . - -'],
    B: ['6 . . 5 6 1\' . .', '5 . . 3 5 1\' . .', '6 . . 1\' 4\' . 3\' 1\'', '2\' . 1\' 7 2\' . . -'],
    comp: '..x...x...x..xx.', bassp: '1..1..8.1.5.7.8.', k: 'x..x..x...x.....', s: '....x..o....x..o', h: 'x.xxx.xxx.xxx.x.', o: '..............x.' },
  { file: 'beach', bpm: 158, key: 72, scale: MAJOR, lead: 'surf', echo: 'brass', chord: 'chop', bass: 'finger',
    chords: { A: '1 4 5 1', B: '6 4 1 5' },
    A: ['5 . 5 6 5 3 1 3', '4 . 4 5 4 6 1\' .', '7 . 7 1\' 2\' 7 5 7', '1\' . 5 3 1 . - -'],
    A2: ['5 . 5 6 5 3 1 3', '4 . 4 5 4 6 1\' .', '7 . 7 1\' 2\' 7 5 7', '1\' . 2\' 1\' 3\' . - -'],
    B: ['6 . 1\' . 3\' . 1\' 6', '6 . 1\' . 4\' . 3\' 1\'', '5 . 1\' . 3\' . 2\' 1\'', '7 . 2\' . 5\' . . -'],
    comp: '..x...x...x...x.', bassp: '1.1.3.3.5.5.6.5.', k: 'x.......x.x.....', s: '....x..x....x...', h: 'x.x.x.x.x.x.x.x.', o: '................' },
  { file: 'gorge', bpm: 140, key: 69, scale: MINOR, lead: 'pulse', echo: 'bell', chord: 'pad', bass: 'growl', arp: true,
    chords: { A: '1 6 3 7', B: '4 1 6 5M' },
    A: ['1 . 3 5 . 4 3 1', '6, . 1 3 . 4 3 1', '3 . 5 7 . 5 3 5', '2 . 4 7, . 2 4 .'],
    A2: ['1 . 3 5 . 4 3 1', '6, . 1 3 . 4 3 1', '3 . 5 7 . 5 3 5', '7 . 4 2 2 . - -'],
    B: ['4 . 6 1\' . 6 4 6', '5 . 3 1 . 3 5 .', '6 . 1\' 3\' . 1\' 6 1\'', '5 . 7# 2\' . 7# 5 .'],
    comp: 'X...............', bassp: '1..1..1.1...8.5.', k: 'x.x.......xx....', s: '....x..o.o..x..o', h: 'x.x.x.x.x.x.x.x.', o: '......x.........' },
  { file: 'victory', bpm: 126, key: 72, scale: MAJOR, lead: 'brass', echo: 'bell', chord: 'stab', bass: 'finger',
    chords: { A: '1 4 5 1', B: '6 4 2 5' },
    A: ['1\' . 1\'/1\' 1\' 5 . 3 5', '6 . 6/6 6 1\' . 4\' .', '5\' . 4\' 2\' 7 . 2\' 5\'', '3\' . 1\' . 1\' . - -'],
    A2: ['1\' . 1\'/1\' 1\' 5 . 3 5', '6 . 6/6 6 1\' . 4\' .', '5\' . 4\' 2\' 7 . 2\' 5\'', '1\' . 3\' . 5\' . - -'],
    B: ['6 . 1\' 3\' . 1\' 6 .', '6 . 1\' 4\' . 3\' 1\' .', '2\' . 4\' 6\' . 4\' 2\' .', '5\' . 4\' 2\' 7 . - -'],
    comp: 'x...x.xxx...x...', bassp: '1...5...1...5.5.', k: 'x...x...x...x...', s: '..o.x.oo..o.x.xx', h: 'x.x.x.x.x.x.x.x.', o: '................' },
  { file: 'snow', bpm: 164, key: 74, scale: MAJOR, lead: 'bell', echo: 'pulse', chord: 'pad', bass: 'finger', arp: true,
    chords: { A: '1 5 6 4', B: '4 5 3 6' },
    A: ['3\' . 2\' 1\' 5 . 1\' .', '2\' . 1\' 7 5 . 7 .', '1\' . 7 6 3 . 6 .', '6 . 5 4 6 1\' . .'],
    A2: ['3\' . 2\' 1\' 5 . 1\' .', '2\' . 1\' 7 5 . 7 .', '1\' . 7 6 3 . 6 .', '4\' . 3\' 1\' 6 . - -'],
    B: ['4\' . 4\' 3\' 1\' . 6 .', '5\' . 5\' 4\' 2\' . 7 .', '3\' . 3\' 2\' 7 . 5 .', '6 . 1\' 3\' 6\' . . -'],
    comp: 'X.......X.......', bassp: '1...1.8.5...5.8.', k: 'x.........x.....', s: '....x.......x...', h: '................', o: '................', j: 'x.x.x.x.x.x.x.x.' },
  { file: 'candy', bpm: 146, key: 77, scale: MAJOR, swing: 0.22, lead: 'marimba', echo: 'pulse', chord: 'stab', bass: 'finger',
    chords: { A: '1 6 2 5', B: '4 1 2 5' },
    A: ['5 3 5 1\' . 5 3 .', '6 3 6 1\' . 6 3 .', '4 2 4 6 . 4 2 .', '5 2 5 7 . 5 2 .'],
    A2: ['5 3 5 1\' . 5 3 .', '6 3 6 1\' . 6 3 .', '4 2 4 6 . 4 2 .', '7 . 2\' 7 5 . - -'],
    B: ['6 . 1\' 6 4 . 6 1\'', '5 . 1\' 5 3 . 5 1\'', '4 . 6 4 2 . 4 6', '7 . 2\' 7 5 . - -'],
    comp: '....x.......x...', bassp: '1.......5.......', k: 'x.......x.......', s: '....r.r.....r...', h: 'x..xx..xx..xx..x', o: '................' },
  { file: 'neon', bpm: 142, key: 66, scale: MINOR, lead: 'super', echo: 'pulse', chord: 'pad', bass: 'growl', arp: true, pump: true,
    chords: { A: '1 6 3 7', B: '6 7 1 1' },
    A: ['1\' . 1\' 7 . 5 . 3', '1\' . 1\' 7 . 6 . 3', '3\' . 3\' 2\' . 7 . 5', '2\' . 2\' 1\' . 7 . 4'],
    A2: ['1\' . 1\' 7 . 5 . 3', '1\' . 1\' 7 . 6 . 3', '3\' . 3\' 2\' . 7 . 5', '2\' . 4\' . 7 . - -'],
    B: ['6 . . 1\' . . 3\' .', '7 . . 2\' . . 4\' .', '5\' . . 3\' . . 1\' .', '1\' . 3\' . 5\' . . -'],
    comp: 'X...............', bassp: '..1...1...1...8.', k: 'x...x...x...x...', s: '....c.......c..o', h: 'x.xxx.xxx.xxx.xx', o: '..x...x...x...x.' },
  { file: 'haunted', bpm: 128, key: 62, scale: MINOR, lead: 'organ', echo: 'theremin', chord: 'stab', bass: 'finger',
    chords: { A: '1 4 5M 1', B: '6 4 5M 5M' },
    A: ['1\' 3\' 5\' 3\' 1\'\' . 5\' .', '4\' 6\' 1\'\' 6\' 4\' . 1\' .', '5 7# 2\' 7# 5\' . 4\' .', '3\' 2\' 1\' 7# 1\' . - -'],
    A2: ['1\' 3\' 5\' 3\' 1\'\' . 5\' .', '4\' 6\' 1\'\' 6\' 4\' . 1\' .', '5 7# 2\' 7# 5\' . 4\' .', '1\'\' . 5\' 3\' 1\' . - -'],
    B: ['3\' . . 1\' 6 . . .', '4\' . . 1\' 6 . . .', '2\' . . 7# 5 . . .', '7# . 2\' . 5\' . 7#\' .'],
    leadB: 'theremin', comp: '....x.......x...', bassp: '1.......5.......', k: 'x.......x.......', s: '....r.......r.r.', h: '..x...x...x...x.', o: '................' },
  { file: 'battle', bpm: 170, key: 64, scale: MINOR, lead: 'shred', echo: 'brass', chord: 'stab', bass: 'growl',
    chords: { A: '1 1 6 7', B: '4 4 5M 5M' },
    A: ['1\' - 1\' 7 1\' . 5 .', '1\' - 1\' 7 3\' . 1\' .', '1\' - 6 . 3\' . 1\' .', '2\' . 7 . 4\' . 2\' .'],
    A2: ['1\' - 1\' 7 1\' . 5 .', '1\' - 1\' 7 3\' . 1\' .', '1\' - 6 . 3\' . 1\' .', '4\' . 2\' . 7 . - -'],
    B: ['4\' . . 3\' 1\' . 4 .', '4\' . . 6\' 4\' . 1\' .', '5\' . . 4\' 2\' . 7# .', '5\' . . . 7# . 2\' .'],
    comp: 'x..x..x.....x...', bassp: '1.111.1.1.111.8.', k: 'x.x.......x..x..', s: '....x..o....x..o', h: 'x.x.x.x.x.x.x.x.', o: '..............x.' },
];

function degree(song, tok) {
  const m = /^(\d)(#?)([',]*)$/.exec(tok);
  if (!m) throw new Error(`${song.file}: bad note "${tok}"`);
  let n = song.key + song.scale[+m[1] - 1] + (m[2] ? 1 : 0);
  for (const c of m[3]) n += c === "'" ? 12 : -12;
  return n;
}

function triad(song, tok) {
  const d = parseInt(tok) - 1, s = song.scale, at = (k) => s[k % 7] + 12 * Math.floor(k / 7);
  const t = [at(d), at(d + 2), at(d + 4)];
  if (tok.endsWith('M')) t[1] = t[0] + 4;
  return t;
}

let clashes = 0;
function renderSong(song, index) {
  srand(1000 + index * 77);
  const step = 60 / song.bpm / 4, bar = step * 16;
  const form = ['A', 'A2', 'B', 'A', 'A2', 'B', 'B'];
  const mix = new Mix(form.length * 4 * bar, true);
  const swing = (s) => (s % 4 === 2 ? step * 4 * (song.swing || 0) * 0.5 : 0);
  form.forEach((sec, si) => {
    const base = sec[0], chords = song.chords[base].split(' '), second = si >= 3, last = si === form.length - 1;
    for (let b = 0; b < 4; b++) {
      const t0 = (si * 4 + b) * bar, tri = triad(song, chords[b]);
      // --- melody, doubled an octave or a voice up the second time round
      const lead = base === 'B' && song.leadB ? song.leadB : song.lead;
      const toks = song[sec][b].trim().split(/\s+/);
      if (toks.length !== 8) throw new Error(`${song.file} ${sec} bar ${b + 1}: ${toks.length} tokens`);
      const notes = [];
      toks.forEach((tk, i) => {
        if (tk === '.') { if (notes.length && !notes.at(-1).cut) notes.at(-1).len += 2; return; }
        if (tk === '-') { if (notes.length) notes.at(-1).cut = true; return; }
        const parts = tk.split('/');
        parts.forEach((p, k) => notes.push({ s: i * 2 + k * (2 / parts.length), len: 2 / parts.length, m: degree(song, p) }));
      });
      for (const n of notes) {
        // Notes on the two strong beats should belong to the chord.
        if (n.s % 8 === 0 && !tri.some((c) => (n.m - song.key - c) % 12 === 0)) { clashes++; console.log(`  note check: ${song.file} ${sec} bar ${b + 1} step ${n.s} is outside chord ${chords[b]}`); }
        const at = t0 + n.s * step + swing(n.s), len = n.len * step * 0.92;
        mix.note(lead, at, len, n.m, 0.5, -0.08, 0.32);
        if (second && song.echo !== lead) mix.note(song.echo, at, len, n.m + (song.echo === 'bell' ? 12 : 0), 0.2, 0.35, 0.3);
      }
      // --- chords
      const root = song.key - 12;
      for (let s = 0; s < 16; s++) {
        const c = song.comp[s];
        if (c !== 'x' && c !== 'X') continue;
        let hold = 1; if (c === 'X') while (s + hold < 16 && song.comp[s + hold] === '.') hold++;
        tri.forEach((n, k) => {
          let m = root + n; while (m > 72) m -= 12; while (m < 55) m += 12;
          mix.note(song.chord, t0 + s * step + swing(s), hold * step * (c === 'X' ? 0.98 : 0.8), m, song.chord === 'pad' ? 0.2 : 0.26, (k - 1) * 0.5, 0.18);
        });
      }
      // --- a sixteenth-note arpeggio under the sections that want one
      if (song.arp && (second || base === 'B')) for (let s = 0; s < 16; s++) {
        const m = root + 12 + tri[[0, 1, 2, 1][s % 4]] + (s % 8 >= 4 ? 12 : 0);
        mix.note('pulse', t0 + s * step, step * 0.55, m, 0.085, s % 2 ? 0.55 : -0.55, 0.5);
      }
      // --- bass
      for (let s = 0; s < 16; s++) {
        const c = song.bassp[s]; if (c === '.') continue;
        let hold = 1; while (s + hold < 16 && song.bassp[s + hold] === '.' && hold < 4) hold++;
        const off = { 1: tri[0], 3: tri[1], 5: tri[2], 6: tri[0] + 9, 7: tri[0] + 10, 8: tri[0] + 12 }[c];
        let m = root - 12 + off; while (root - 12 + tri[0] > 50 && m > 40) m -= 12; while (m < 31) m += 12;
        mix.note(song.bass, t0 + s * step + swing(s), hold * step * 0.86, m, 0.5, 0, 0);
      }
      // --- drums, with a fill into each new section
      const fill = b === 3;
      for (let s = 0; s < 16; s++) {
        const at = t0 + s * step + swing(s);
        if (song.k[s] === 'x') mix.drum('kick', at, 0.72);
        if (fill && s >= 12) { mix.drum(s < 14 ? 'snare' : 'tom', at, 0.4 + (s - 12) * 0.06, (s - 13.5) * 0.3, 0.1, 170 - (s - 14) * 45); continue; }
        const sn = song.s[s];
        if (sn === 'x') mix.drum('snare', at, 0.55, 0.05, 0.12);
        if (sn === 'o') mix.drum('snare', at, 0.16, 0.05);
        if (sn === 'c') { mix.drum('clap', at, 0.6, 0, 0.2); mix.drum('snare', at, 0.3); }
        if (sn === 'r') mix.drum('rim', at, 0.55, 0.2, 0.2);
        if (song.h[s] === 'x') mix.drum('hat', at, s % 4 === 0 ? 0.42 : 0.3, 0.3);
        if (song.o[s] === 'x') mix.drum('open', at, 0.4, 0.3);
        if (song.j && song.j[s] === 'x') mix.drum('sleigh', at, s % 4 === 0 ? 0.75 : 0.45, -0.3, 0.1);
        if (second && !song.j && s % 2) mix.drum('shaker', at, 0.28, -0.4);
      }
      if (b === 0 && (si === 0 || base === 'B' || si === 3)) mix.drum('crash', t0, 0.42, -0.15, 0.1);
    }
  });
  mix.delay(step * 3, 0.34, 0.5);
  mix.room(0.55);
  // Dance-floor pump: everything dips with the kick.
  if (song.pump) for (let k = 0; k < mix.n; k++) { const t = (k / SR) % (step * 4); const g = 1 - 0.42 * Math.exp(-t * 11); mix.L[k] *= g; mix.R[k] *= g; }
  mix.master(0.16);
  const r = mix.save(`music/${song.file}.wav`);
  console.log(`music/${song.file.padEnd(8)} ${r.sec.toFixed(1)} s  rms ${r.rms.toFixed(3)}  peak ${r.peak.toFixed(2)}`);
}

// ---------------------------------------------------------------- effects

// The game's original effect voices: [kind, freq, seconds, volume, slide per second, delay, envelope].
// kind: 0 square, 1 noise, 2 sine, 3 triangle, 4 pitched noise, 5 drum roll. envelope: 0 hit, 1 swell, 2 held.
function vox(mix, kind, freq, dur, vol, slide = 1, delay = 0, e = 0) {
  let ph = 0, f = freq, held = 0; const sl = slide ** (1 / SR), sq = pulse(0.5);
  mix.play(delay, dur, (t) => {
    const x = t / dur, amp = e === 0 ? (1 - x) ** 2 : e === 1 ? x * x * Math.min(1, (1 - x) * 12) : 1 - x ** 3;
    f *= sl; const np = ph + f / SR, wrap = np >= 1; ph = np % 1;
    let w = 0;
    if (kind === 0) w = sq(Math.min(f, SR * 0.4)); else if (kind === 1) w = noise(); else if (kind === 2) w = Math.sin(ph * TAU);
    else if (kind === 3) w = Math.abs(ph * 4 - 2) - 1; else if (kind === 4) { if (wrap) held = noise(); w = held; } else w = noise() * (1 - ph) ** 2;
    return w * amp;
  }, vol, 0, 0.5);
}
const boom = (m, at, vol, f0 = 150, f1 = 38, dec = 5) => { let p = 0; m.play(at, 1.2, (t) => { p += (f1 + (f0 - f1) * Math.exp(-t * 14)) / SR; return Math.tanh(Math.sin(TAU * p) * 2) * Math.exp(-t * dec); }, vol, 0, 0.3); };
const sweep = (m, at, dur, vol, a, b, q = 1.6, shape = 0) => { const f = svf(); m.play(at, dur, (t) => { const x = t / dur; const e = shape ? x * x * Math.min(1, (1 - x) * 10) : Math.min(1, x * 20) * (1 - x) ** 1.4; return f(noise(), a * (b / a) ** x, q)[1] * e * 2; }, vol, 0, 0.5); };
const stab = (m, root, chord, vol, at = 0) => {
  for (const n of chord) { m.note('brass', at, 0.2, root + n, vol * 5, (n % 5 - 2) * 0.15, 0.6); vox(m, 0, hz(root + n), 0.3, vol * 0.6, 1, at); }
  vox(m, 3, hz(root - 12), 0.42, vol * 1.6, 1, at); m.drum('crash', at, vol * 3); boom(m, at, vol * 5, 130, 45, 7);
};

const SFX = {
  count: [0.4, (m) => { vox(m, 0, 440, 0.2, 0.18); boom(m, 0, 0.35, 160, 60, 12); }],
  go: [1.5, (m) => { vox(m, 0, 880, 0.55, 0.13); vox(m, 0, 1320, 0.55, 0.07); stab(m, 60, [0, 4, 7, 12], 0.045); sweep(m, 0, 0.8, 0.12, 600, 6000); }],
  boost: [1.0, (m) => { boom(m, 0, 0.34, 190, 50, 7); sweep(m, 0, 0.85, 0.42, 500, 5200, 1.1); vox(m, 0, 150, 0.5, 0.07, 5); vox(m, 3, 300, 0.5, 0.06, 4); }],
  item_get: [0.7, (m) => { [76, 80, 83, 88].forEach((n, i) => m.note('bell', i * 0.065, 0.1, n, 0.2, 0, 0.3)); vox(m, 0, 1040, 0.16, 0.05, 1, 0.16); }],
  roulette: [0.05, (m) => { vox(m, 0, 1400, 0.03, 0.09); vox(m, 1, 0, 0.012, 0.08); }],
  shoot: [0.8, (m) => { sweep(m, 0, 0.6, 0.45, 4200, 500, 1.3); vox(m, 0, 900, 0.3, 0.07, 0.1); boom(m, 0, 0.3, 220, 60, 11); }],
  drop: [0.35, (m) => { vox(m, 2, 420, 0.16, 0.26, 0.05); vox(m, 2, 210, 0.2, 0.14, 0.4, 0.08); }],
  hit: [1.2, (m) => { boom(m, 0, 0.6, 210, 36, 6); sweep(m, 0, 0.5, 0.6, 3800, 300, 0.7); m.drum('snare', 0, 0.5); vox(m, 0, 520, 0.6, 0.1, 0.12, 0.05); [0, 0.13, 0.27].forEach((d, i) => vox(m, 2, 1500 - i * 260, 0.13, 0.07, 2.5, 0.3 + d)); }],
  shield: [0.8, (m) => { vox(m, 3, 480, 0.4, 0.13, 3.5); [72, 79, 84].forEach((n, i) => m.note('bell', i * 0.04, 0.2, n, 0.16, 0, 0.5)); }],
  bump_0: [0.35, (m) => { boom(m, 0, 0.5, 150, 55, 13); m.drum('rim', 0, 0.5); vox(m, 1, 0, 0.09, 0.16); }],
  bump_1: [0.35, (m) => { boom(m, 0, 0.5, 125, 48, 12); vox(m, 1, 0, 0.12, 0.18); vox(m, 0, 210, 0.07, 0.06, 0.2); }],
  bump_2: [0.35, (m) => { boom(m, 0, 0.5, 175, 60, 14); m.drum('tom', 0, 0.3, 0, 0, 240); vox(m, 1, 0, 0.07, 0.16); }],
  trick: [0.5, (m) => { sweep(m, 0, 0.34, 0.24, 900, 5200, 2.4); vox(m, 0, 500, 0.3, 0.08, 5); }],
  lap: [0.8, (m) => { m.note('brass', 0, 0.12, 79, 0.24, 0, 0.4); m.note('brass', 0.14, 0.3, 84, 0.28, 0, 0.4); m.note('bell', 0.14, 0.3, 96, 0.12, 0, 0.4); }],
  final: [1.8, (m) => { [0, 1, 2, 3].forEach((k) => m.note('brass', k * 0.12, 0.1, 74 + [0, 3, 7, 10][k], 0.22, 0, 0.4)); sweep(m, 0, 0.5, 0.2, 400, 5000, 1.4, 1); stab(m, 62, [0, 3, 7, 10, 12], 0.05, 0.5); }],
  finish: [2.8, (m) => { [72, 76, 79, 84, 79, 84].forEach((n, k) => { const l = k < 5 ? 0.11 : 0.9; m.note('brass', k * 0.13, l, n, 0.26, -0.2, 0.5); m.note('brass', k * 0.13, l, n - 5 + (k % 2), 0.12, 0.25, 0.5); }); m.drum('crash', 0, 0.4); m.drum('crash', 0.65, 0.5); boom(m, 0.65, 0.4); }],
  select: [0.1, (m) => { vox(m, 0, 990, 0.05, 0.11); vox(m, 2, 1980, 0.04, 0.06); }],
  confirm: [0.5, (m) => { vox(m, 0, 660, 0.08, 0.11); vox(m, 0, 990, 0.18, 0.11, 1, 0.07); m.note('bell', 0.07, 0.2, 88, 0.12, 0, 0.4); }],
  wipeout: [1.1, (m) => { vox(m, 0, 700, 0.6, 0.12, 0.08); sweep(m, 0, 0.5, 0.3, 2600, 260, 1); boom(m, 0.42, 0.45, 160, 40, 8); m.drum('snare', 0.42, 0.35); }],
  whoosh: [0.25, (m) => sweep(m, 0, 0.2, 0.13, 900, 4200, 1.4)],
  letter: [0.08, (m) => vox(m, 0, 520, 0.05, 0.05, 1.6)],
  crash: [1.8, (m) => { m.drum('crash', 0, 0.62, 0, 0.3); vox(m, 1, 0, 0.12, 0.08); }],
  drumroll: [2.4, (m) => { for (let t = 0, i = 0; t < 2.3; t += 0.052, i++) m.drum('snare', t + rnd() * 0.004, (0.1 + 0.42 * (t / 2.3) ** 2) * (i % 2 ? 0.8 : 1), 0, 0.25); boom(m, 2.28, 0.4); }],
  boing: [0.7, (m) => { const s = sine(); m.play(0, 0.6, (t) => s(190 + 260 * t + 120 * Math.sin(TAU * 13 * t) * Math.exp(-t * 4)) * Math.exp(-t * 5), 0.34, 0, 0.2); boom(m, 0, 0.24, 200, 70, 14); }],
  fanfare: [2.8, (m) => { [[67, 0, 0.12], [72, 0.15, 0.12], [76, 0.3, 0.12], [79, 0.45, 0.34], [76, 0.85, 0.12], [79, 1.0, 1.1]].forEach(([n, at, l]) => { m.note('brass', at, l, n, 0.26, -0.25, 0.6); m.note('brass', at, l, n - 12, 0.16, 0.2, 0.4); if (at >= 0.45) m.note('brass', at, l, n - 3 - (n === 76 ? 1 : 0), 0.15, 0.3, 0.6); }); for (const at of [0, 0.45, 1.0]) m.drum('tom', at, 0.5, 0, 0.3, 90); m.drum('crash', 1.0, 0.45); }],
  airhorn: [1.4, (m) => { for (let b = 0; b < 3; b++) { const at = b * 0.2, l = b < 2 ? 0.14 : 0.7; for (const f of [455, 462, 690]) vox(m, 0, f, l, 0.055, 0.97, at, 2); } }],
  cheer: [3.4, (m) => { const a = svf(), b = svf(); m.play(0, 3.3, (t) => { const n = noise(), w = 0.75 + 0.25 * Math.sin(TAU * 6.5 * t) * Math.sin(TAU * 1.3 * t); return (a(n, 1150, 1.3)[1] + b(n, 2300, 1.6)[1] * 0.7) * w * Math.min(1, t * 5) * Math.max(0, 1 - (t / 3.3) ** 3); }, 0.24, 0, 0.5); [[0.5, 1700], [1.3, 1950], [2.0, 1600]].forEach(([d, f]) => vox(m, 2, f, 0.35, 0.05, 2, d)); for (let i = 0; i < 46; i++) m.drum('clap', rnd() * 2.8, 0.05 + rnd() * 0.06, rnd() * 1.6 - 0.8); }],
  firework: [2.0, (m) => { vox(m, 2, 700, 0.55, 0.05, 3.2); boom(m, 0.55, 0.5, 170, 34, 5); sweep(m, 0.55, 0.7, 0.4, 2400, 300, 0.6); for (let i = 0; i < 26; i++) vox(m, 1, 0, 0.012, 0.1 * rnd(), 1, 0.75 + rnd()); }],
  land: [0.4, (m) => { boom(m, 0, 0.55, 115, 42, 11); vox(m, 1, 0, 0.13, 0.12); }],
  nitro: [1.2, (m) => { sweep(m, 0, 1.1, 0.5, 300, 6500, 0.9); boom(m, 0, 0.4, 110, 45, 4); vox(m, 0, 95, 0.9, 0.06, 3); }],
  pass: [0.4, (m) => { m.note('bell', 0, 0.1, 84, 0.12, 0, 0.3); m.note('bell', 0.06, 0.1, 91, 0.13, 0, 0.3); }],
};
[660, 920, 1240].forEach((f, i) => { SFX[`tier_${i}`] = [0.4, (m) => { vox(m, 2, f, 0.12, 0.15, 1.4); vox(m, 3, f * 1.5, 0.12, 0.09, 1.3, 0.05); m.note('bell', 0.03, 0.1, 76 + i * 5, 0.1 + i * 0.03, 0, 0.4); }]; });
const ROOTS = [60, 63, 65, 67, 58], CH = [[0, 4, 7, 12], [0, 5, 9, 12], [0, 4, 9, 14], [0, 3, 7, 10]];
for (let i = 0; i < 8; i++) SFX[`callout_${i}`] = [0.7, (m) => { stab(m, ROOTS[i % 5], CH[i % 4], 0.026); vox(m, 2, i % 2 ? 1400 : 500, 0.28, 0.08, i % 2 ? 0.05 : 9); }];
for (let i = 0; i < 5; i++) SFX[`callout_big_${i}`] = [1.7, (m) => { sweep(m, 0, 0.2, 0.3, 500, 6000, 1.2, 1); stab(m, 60 + i, [0, 4, 7, 12], 0.042); stab(m, 67 + i, [0, 4, 7, 12], 0.05, 0.16); }];
// Cartoon gibberish: one syllable per mood, three takes each; the game pitches them per racer.
const VOWELS = [[730, 1090], [400, 1900], [500, 900]];
Object.entries({ happy: [1, 2.2, 0.08], excited: [1.2, 3.6, 0.08], angry: [0.8, 0.5, 0.1], hurt: [1.35, 0.3, 0.1], sad: [0.75, 0.6, 0.15] }).forEach(([mood, [mul, slide, dur]]) => VOWELS.forEach((v, i) => {
  SFX[`chat_${mood}_${i}`] = [dur + 0.05, (m) => { const s = saw(), a = svf(), b = svf(); let f = 240 * mul; const sl = slide ** (1 / SR); m.play(0, dur, (t) => { f *= sl; const x = s(f), e = Math.min(1, t * 140) * Math.min(1, (dur - t) * 60); return (x * 0.25 + a(x, v[0] * 1.2, 5)[1] * 0.5 + b(x, v[1] * 1.2, 6)[1] * 0.4) * e; }, 0.5); }];
}));
// Loops: a two-stroke engine note, a boost roar and a tyre squeal.
const LOOPS = {
  engine: [1.0, (m) => { const f1 = svf(); const f = 100; let w = 0; m.play(0, 1.0, (t) => { const c = (t * f) % 1, slow = (t * f / 2) % 1; const fire = Math.exp(-c * 7) * (slow < 0.5 ? 1 : 0.72); w = fire * 2 - 0.55 + 0.32 * Math.sin(TAU * f * 2 * t) + 0.2 * Math.sin(TAU * f * 0.5 * t) + 0.14 * Math.sin(TAU * f * 3 * t); return f1(Math.tanh(w * 1.4), 2100)[0]; }, 0.42); }],
  roar: [1.5, (m) => { const a = svf(), b = svf(); m.play(0, 1.5, (t) => { const n = noise(); return a(n, 700, 0.8)[1] * 0.9 + b(n, 2600, 1)[1] * 0.35; }, 0.42); }],
  skid: [1.5, (m) => { const a = svf(), b = svf(); m.play(0, 1.5, (t) => { const n = noise(), v = 1 + 0.03 * Math.sin(TAU * 8 * t); return a(n, 1180 * v, 9)[1] * 0.8 + b(n, 1830 * v, 11)[1] * 0.5 + n * 0.05; }, 0.4); }],
};

const only = process.argv[3];
if (!only || only === 'music') SONGS.forEach(renderSong);
if (!only || only === 'sfx') {
  let i = 0, clipped = [];
  for (const [name, [sec, fn]] of Object.entries(SFX)) {
    srand(5000 + i++ * 31); const m = new Mix(sec, false); fn(m); m.room(0.35, 0.7);
    // Fade the last few milliseconds so nothing ends on a click.
    const f = Math.min(m.n, 320); for (let k = 0; k < f; k++) { const g = k / f; m.L[m.n - 1 - k] *= g; m.R[m.n - 1 - k] *= g; }
    for (let k = 0; k < m.n; k++) { m.L[k] = Math.tanh(m.L[k] * 1.25); m.R[k] = Math.tanh(m.R[k] * 1.25); }
    const r = m.save(`sfx/${name}.wav`, true); if (r.peak > 0.985) clipped.push(name);
    console.log(`sfx/${name.padEnd(16)} ${r.sec.toFixed(2)} s  peak ${r.peak.toFixed(2)}`);
  }
  for (const [name, [sec, fn]] of Object.entries(LOOPS)) {
    srand(9000 + i++); const x = 0.25, m = new Mix(sec, false), long = new Mix(sec + x, false);
    fn(long); // Crossfade the end of a longer take into the start, so noise loops are seamless.
    const src = name === 'engine' ? null : long;
    if (!src) { const e = new Mix(sec * 2, false); let c = 0; const twice = { play: (at, d, g, v) => e.play(at, sec * 2, (t) => g(t), v) }; fn(twice); for (let k = 0; k < m.n; k++) { m.L[k] = e.L[k + m.n - 1] ?? 0; m.R[k] = e.R[k + m.n - 1] ?? 0; } } else {
      const take = new Mix(sec + x, false), wrap = { play: (at, d, g, v) => take.play(at, sec + x, g, v) }; fn(wrap); const xf = Math.round(x * SR);
      for (let k = 0; k < m.n; k++) { const g = k < xf ? Math.sqrt(k / xf) : 1, h = k < xf ? Math.sqrt(1 - k / xf) : 0; m.L[k] = take.L[k] * g + (h ? take.L[k + m.n] * h : 0); m.R[k] = m.L[k]; } }
    const r = m.save(`sfx/loop_${name}.wav`, true);
    console.log(`sfx/loop_${name.padEnd(11)} ${r.sec.toFixed(2)} s  peak ${r.peak.toFixed(2)}  rms ${r.rms.toFixed(3)}`);
  }
  if (clipped.length) console.log('near full scale:', clipped.join(', '));
}
console.log(`strong-beat notes outside their chord: ${clashes}`);
