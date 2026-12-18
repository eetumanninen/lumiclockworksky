"""Synthesized soundtrack, SFX and dialogue voices (numpy/scipy -> ogg)."""
import numpy as np, os, subprocess, re
from scipy import signal

SR = 32000
OUT = "/home/claude/lumi/assets"
for d in ("music", "sfx", "voice"):
    os.makedirs(f"{OUT}/{d}", exist_ok=True)
rng = np.random.default_rng(42)

NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def midi(n):
    m = re.match(r'([A-G])([#b]?)(-?\d)', n)
    v = NOTE[m.group(1)] + (1 if m.group(2) == '#' else -1 if m.group(2) == 'b' else 0)
    return v + 12 * (int(m.group(3)) + 1)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def chord_notes(name, octave=3):
    m = re.match(r'([A-G][#b]?)(.*)', name)
    root = midi(m.group(1) + str(octave))
    q = m.group(2)
    if q.startswith('m') and not q.startswith('maj'):
        iv = [0, 3, 7]
        q = q[1:]
    elif q.startswith('dim'):
        iv = [0, 3, 6]
        q = q[3:]
    elif q.startswith('sus4'):
        iv = [0, 5, 7]
        q = q[4:]
    else:
        iv = [0, 4, 7]
    if q == '7':
        iv = iv + [10]
    elif q == 'maj7':
        iv = iv + [11]
    elif q == 'add9':
        iv = iv + [14]
    return [root + i for i in iv]


# ------------------------------------------------------------------ oscillators
def env(n, a=0.005, d=0.1, s=0.7, r=0.05):
    a_n, d_n, r_n = int(a * SR), int(d * SR), int(r * SR)
    e = np.ones(n) * s
    a_n = min(a_n, n)
    e[:a_n] = np.linspace(0, 1, a_n, endpoint=False)
    d_end = min(n, a_n + d_n)
    if d_end > a_n:
        e[a_n:d_end] = np.linspace(1, s, d_end - a_n)
    if r_n > 0 and n > r_n:
        e[-r_n:] *= np.linspace(1, 0, r_n)
    return e


def phase(f, n, vib=0.0, vib_rate=5.5, vib_delay=0.15):
    t = np.arange(n) / SR
    if vib > 0:
        depth = np.clip((t - vib_delay) / 0.2, 0, 1) * vib
        fm = f * (1 + depth * np.sin(2 * np.pi * vib_rate * t))
        return np.cumsum(fm) / SR
    return f * t


def saw(ph):
    return 2 * (ph % 1.0) - 1


def sq(ph, duty=0.5):
    return np.where((ph % 1.0) < duty, 1.0, -1.0)


def tri(ph):
    return 2 * np.abs(2 * (ph % 1.0) - 1) - 1


def lp(x, cutoff, order=2):
    b, a = signal.butter(order, min(cutoff / (SR / 2), 0.99), 'low')
    return signal.lfilter(b, a, x)


def hp(x, cutoff, order=2):
    b, a = signal.butter(order, min(cutoff / (SR / 2), 0.99), 'high')
    return signal.lfilter(b, a, x)


def bp(x, f, q=5):
    b, a = signal.iirpeak(min(f / (SR / 2), 0.98), q)
    return signal.lfilter(b, a, x)


# ------------------------------------------------------------------ instruments
def inst_lead(f, dur, vel=1.0):
    n = int(dur * SR) + int(0.08 * SR)
    x = np.zeros(n)
    for det in (-0.08, 0.0, 0.08):
        ph = phase(f * 2 ** (det / 12), n, vib=0.006)
        x += 0.6 * saw(ph) + 0.4 * sq(ph, 0.3)
    x = lp(x / 3, 4200)
    return x * env(n, 0.01, 0.15, 0.75, 0.08) * vel * 0.5


def inst_pluck(f, dur, vel=1.0):
    n = int(min(dur, 0.4) * SR) + int(0.05 * SR)
    ph = phase(f, n)
    x = sq(ph, 0.25) * 0.6 + tri(ph * 2) * 0.4
    e = np.exp(-np.arange(n) / SR * 9)
    return lp(x * e, 5000) * vel * 0.38


def inst_bell(f, dur, vel=1.0):
    n = int(max(dur, 0.8) * SR)
    t = np.arange(n) / SR
    mod = np.sin(2 * np.pi * f * 3.5 * t) * 2.2 * np.exp(-t * 4)
    x = np.sin(2 * np.pi * f * t + mod)
    return x * np.exp(-t * 3.2) * vel * 0.33


def inst_piano(f, dur, vel=1.0):
    n = int(max(dur, 0.6) * SR * 1.6)
    t = np.arange(n) / SR
    x = (np.sin(2 * np.pi * f * t) + 0.45 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 3)
         + 0.2 * np.sin(2 * np.pi * 3.01 * f * t) * np.exp(-t * 5) + 0.08 * np.sin(2 * np.pi * 5.02 * f * t) * np.exp(-t * 8))
    e = np.exp(-t * (1.3 + f / 900)) * np.minimum(1, t / 0.004)
    rel = int(0.12 * SR)
    stop = int(dur * SR * 1.2)
    if stop < n - rel:
        e[stop:stop + rel] *= np.linspace(1, 0, rel)
        e[stop + rel:] = 0
    return x * e * vel * 0.32


def inst_pad(f, dur, vel=1.0):
    n = int(dur * SR) + int(0.4 * SR)
    x = np.zeros(n)
    for det in (-0.12, -0.04, 0.05, 0.13):
        x += saw(phase(f * 2 ** (det / 12), n) + rng.random())
    x = lp(x / 4, 1800)
    return x * env(n, 0.35, 0.3, 0.8, 0.4) * vel * 0.22


def inst_bass(f, dur, vel=1.0):
    n = int(dur * SR) + int(0.02 * SR)
    ph = phase(f, n)
    x = saw(ph) * 0.7 + sq(ph * 0.5, 0.5) * 0.3
    t = np.arange(n) / SR
    cut = 300 + 1600 * np.exp(-t * 12)
    # time-varying filter approximation: blend two filters
    lo = lp(x, 350)
    hi = lp(x, 1900)
    k = np.clip((cut - 300) / 1600, 0, 1)
    y = lo * (1 - k) + hi * k
    return y * env(n, 0.003, 0.08, 0.85, 0.02) * vel * 0.55


def inst_supersaw(f, dur, vel=1.0):
    n = int(dur * SR) + int(0.1 * SR)
    x = np.zeros(n)
    for det in (-0.18, -0.1, -0.03, 0.03, 0.1, 0.18):
        x += saw(phase(f * 2 ** (det / 12), n, vib=0.004) + rng.random())
    x = lp(x / 6, 5200)
    return x * env(n, 0.008, 0.2, 0.7, 0.1) * vel * 0.5


def kick(vel=1.0):
    n = int(0.35 * SR)
    t = np.arange(n) / SR
    f = 45 + 120 * np.exp(-t * 28)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)
    click = rng.standard_normal(n) * np.exp(-t * 300) * 0.3
    return np.tanh((x + click) * 1.6) * vel * 0.8


def snare(vel=1.0):
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    noise = hp(rng.standard_normal(n), 1200) * np.exp(-t * 18)
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30)
    return (noise * 0.55 + tone * 0.5) * vel * 0.7


def hat(vel=1.0, open_=False):
    n = int((0.25 if open_ else 0.06) * SR)
    t = np.arange(n) / SR
    x = hp(rng.standard_normal(n), 7000) * np.exp(-t * (12 if open_ else 70))
    return x * vel * 0.35


def clap(vel=1.0):
    n = int(0.2 * SR)
    t = np.arange(n) / SR
    e = np.zeros(n)
    for o in (0, 0.01, 0.02):
        e += np.exp(-np.clip(t - o, 0, None) * 60) * (t >= o)
    return bp(rng.standard_normal(n), 1400, 2) * e * vel * 0.6


# ------------------------------------------------------------------ sequencing
class Track:
    def __init__(self, bpm, bars, beats=4):
        self.bpm = bpm
        self.beat = 60.0 / bpm
        self.bars = bars
        self.beats = beats
        self.length = int(bars * beats * self.beat * SR)
        self.L = np.zeros(self.length + SR * 3)
        self.R = np.zeros(self.length + SR * 3)
        self.send = np.zeros(self.length + SR * 3)  # reverb send (mono)

    def add(self, x, t, pan=0.0, rev=0.2):
        i = int(t * SR)
        if i >= self.length:
            return
        x = x[: len(self.L) - i]
        l = np.cos((pan + 1) * np.pi / 4)
        r = np.sin((pan + 1) * np.pi / 4)
        self.L[i:i + len(x)] += x * l
        self.R[i:i + len(x)] += x * r
        self.send[i:i + len(x)] += x * rev

    def melody(self, notes, unit, inst, start_bar=0, pan=0.0, rev=0.3, vel=1.0, transpose=0, gate=0.95):
        """notes: 'D5:2 r:2 F#5:4' with durations in `unit` beats."""
        t = start_bar * self.beats * self.beat
        for tok in notes.split():
            n, d = tok.split(':')
            d = float(d) * unit * self.beat
            if n != 'r':
                v = vel
                if n.endswith('!'):
                    n = n[:-1]
                    v *= 1.25
                self.add(inst(hz(midi(n) + transpose), d * gate, v), t, pan, rev)
            t += d
        return t

    def chords_pad(self, chords, inst=inst_pad, octave=4, vel=1.0, bars_per=1, rev=0.5, start_bar=0):
        for i, c in enumerate(chords):
            t = (start_bar + i * bars_per) * self.beats * self.beat
            for k, m in enumerate(chord_notes(c, octave)):
                self.add(inst(hz(m), bars_per * self.beats * self.beat, vel * 0.8), t, pan=(k - 1) * 0.4, rev=rev)

    def bass(self, chords, pattern, octave=2, vel=1.0, start_bar=0):
        """pattern: list of (beat_offset, dur_beats, degree) per bar; degree 0=root,1=fifth,2=octave"""
        for i, c in enumerate(chords):
            notes = chord_notes(c, octave)
            for (o, d, deg) in pattern:
                m = [notes[0], notes[0] + 7, notes[0] + 12, notes[1]][deg]
                t = ((start_bar + i) * self.beats + o) * self.beat
                self.add(inst_bass(hz(m), d * self.beat * 0.9, vel), t, 0, 0.05)

    def arp(self, chords, step=0.25, octave=4, inst=inst_pluck, vel=0.8, order=(0, 1, 2, 1, 3, 2, 1, 2), pan=0.3, start_bar=0, rev=0.35):
        for i, c in enumerate(chords):
            notes = chord_notes(c, octave)
            notes = notes + [notes[0] + 12, notes[1] + 12]
            steps = int(self.beats / step)
            for s in range(steps):
                m = notes[order[s % len(order)] % len(notes)]
                t = ((start_bar + i) * self.beats + s * step) * self.beat
                self.add(inst(hz(m), step * self.beat, vel * (1.0 if s % 2 == 0 else 0.75)), t, pan * (1 if s % 2 else -1), rev)

    def drums(self, pattern, start_bar=0, bars=None, vel=1.0):
        """pattern: dict of instrument -> string of 16 chars per bar ('x' hit, 'o' accent, '.' rest)"""
        bars = bars or self.bars
        fns = {'k': kick, 's': snare, 'h': hat, 'H': lambda v: hat(v, True), 'c': clap}
        for b in range(start_bar, start_bar + bars):
            for key, patt in pattern.items():
                steps = len(patt)
                for s, ch in enumerate(patt):
                    if ch in 'xo':
                        v = vel * (1.0 if ch == 'o' else 0.7)
                        t = (b * self.beats + s * self.beats / steps) * self.beat
                        self.add(fns[key](v), t, 0.15 if key in 'hH' else 0, 0.08 if key in 'kh' else 0.15)

    def render(self, name, rev_time=1.8, rev_mix=0.35, delay=None, gain=0.9):
        n = len(self.L)
        # reverb IR: decaying stereo noise
        ir_n = int(rev_time * SR)
        t = np.arange(ir_n) / SR
        irL = rng.standard_normal(ir_n) * np.exp(-t * 6.9 / rev_time)
        irR = rng.standard_normal(ir_n) * np.exp(-t * 6.9 / rev_time)
        irL = lp(irL, 5000)
        irR = lp(irR, 5000)
        wetL = signal.fftconvolve(self.send, irL)[:n] * 0.06 * rev_mix
        wetR = signal.fftconvolve(self.send, irR)[:n] * 0.06 * rev_mix
        L = self.L + wetL
        R = self.R + wetR
        if delay:
            dn = int(delay * self.beat * SR)
            for k, fb in ((1, 0.28), (2, 0.12)):
                L[dn * k:] += self.send[:-dn * k] * fb * (1 if k % 2 else 0.5)
                R[dn * k:] += self.send[:-dn * k] * fb * (0.5 if k % 2 else 1)
        # wrap tail for seamless loop
        Lm = L[:self.length].copy()
        Rm = R[:self.length].copy()
        tail = L[self.length:]
        Lm[:len(tail)] += tail
        Rm[:len(tail)] += R[self.length:]
        st = np.stack([Lm, Rm], 1)
        peak = np.max(np.abs(st)) + 1e-9
        st = np.tanh(st / peak * 1.25) / np.tanh(1.25) * gain
        write_ogg(f"{OUT}/music/{name}.ogg", st)
        print('music', name, f"{self.length / SR:.1f}s")



class Rep(Track):
    """Plays every part twice (bars 0-15 and 16-31); second pass adds sparkle doubling and a short breakdown."""
    def __init__(self, bpm, bars, beats=4):
        super().__init__(bpm, bars * 2, beats)
        self.half = bars

    def melody(self, notes, unit, inst, start_bar=0, **kw):
        super().melody(notes, unit, inst, start_bar, **kw)
        super().melody(notes, unit, inst, start_bar + self.half, **kw)
        if inst in (inst_lead, inst_supersaw):
            kw2 = dict(kw); kw2['vel'] = kw.get('vel', 1.0) * 0.28; kw2['transpose'] = kw.get('transpose', 0) + 12; kw2['pan'] = 0.45
            super().melody(notes, unit, inst_bell, start_bar + self.half, **kw2)

    def chords_pad(self, chords, *a, start_bar=0, **kw):
        super().chords_pad(chords, *a, start_bar=start_bar, **kw)
        super().chords_pad(chords, *a, start_bar=start_bar + self.half, **kw)

    def bass(self, chords, pattern, *a, start_bar=0, **kw):
        super().bass(chords, pattern, *a, start_bar=start_bar, **kw)
        super().bass(chords, pattern, *a, start_bar=start_bar + self.half, **kw)

    def arp(self, chords, *a, start_bar=0, **kw):
        super().arp(chords, *a, start_bar=start_bar, **kw)
        kw2 = dict(kw); kw2['octave'] = kw.get('octave', 4) + 1
        super().arp(chords, *a, start_bar=start_bar + self.half, **kw2)

    def drums(self, pattern, start_bar=0, bars=None, vel=1.0):
        bars = bars or self.half
        super().drums(pattern, start_bar, bars, vel)
        # breakdown: only hats for 2 bars, then full
        hats = {k: v for k, v in pattern.items() if k in 'hH'}
        super().drums(hats, start_bar + self.half, 2, vel)
        super().drums(pattern, start_bar + self.half + 2, bars - 2, vel)

    def add(self, x, t, pan=0.0, rev=0.2):
        super().add(x, t, pan, rev)


def write_ogg(path, data, q=4):
    data = np.asarray(data, dtype=np.float32)
    if data.ndim == 1:
        ch = 1
    else:
        ch = data.shape[1]
    raw = (np.clip(data, -1, 1) * 32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', str(ch), '-i', '-',
                    '-c:a', 'libvorbis', '-q:a', str(q), path], input=raw, check=True)


# ------------------------------------------------------------------ compositions
TITLE_A = ("A4:2 D5:2 F#5:2 A5:2  E5:3 C#5:1 E5:4  F#5:2 D5:2 B4:2 D5:2  C#5:6 A4:2 "
           "B4:2 D5:2 G5:2 F#5:2  E5:2 D5:2 A4:4  G5:2 F#5:2 E5:2 B4:2  C#5:4 E5:2 C#5:2")
TITLE_B = ("D6:4 C#6:2 B5:2  A5:4 F#5:2 D5:2  E5:2 F#5:2 A5:4  A5:6 r:2 "
           "B5:2 A5:2 F#5:2 D5:2  E5:2 D5:2 B4:4  D5:2 E5:2 F#5:2 G5:2  F#5:4 E5:2 D5:2")
TITLE_CH_A = ['D', 'A', 'Bm', 'F#m', 'G', 'D', 'Em', 'A']
TITLE_CH_B = ['Bm', 'G', 'D', 'A', 'Bm', 'G', 'Em', 'Asus4']


def song_title():
    tr = Track(84, 16)
    tr.chords_pad(TITLE_CH_A + TITLE_CH_B, vel=0.7)
    tr.melody(TITLE_A, 0.5, inst_piano, 0, pan=-0.1, rev=0.5, vel=1.0)
    tr.melody(TITLE_B, 0.5, inst_piano, 8, pan=-0.1, rev=0.5, vel=1.05)
    tr.melody(TITLE_B, 0.5, inst_bell, 8, pan=0.3, rev=0.6, vel=0.35, transpose=12)
    tr.arp(TITLE_CH_A + TITLE_CH_B, step=0.5, octave=4, inst=inst_bell, vel=0.28, order=(0, 2, 1, 3, 0, 2, 1, 2))
    for i, c in enumerate(TITLE_CH_A + TITLE_CH_B):
        n = chord_notes(c, 2)[0]
        tr.add(inst_piano(hz(n), 4 * tr.beat, 0.8), i * 4 * tr.beat, 0, 0.3)
    tr.drums({'k': 'x.......x.......', 'h': '....x.......x...'}, start_bar=8, bars=8, vel=0.45)
    tr.render('title', rev_time=2.6, rev_mix=0.55, delay=0.75)


def song_sad():
    tr = Track(68, 16)
    ch = ['Bm', 'G', 'D', 'A', 'Bm', 'G', 'Em', 'F#m'] + TITLE_CH_A
    tr.chords_pad(ch, vel=0.45)
    # sparse piano version of the leitmotif in relative minor feel
    tr.melody("F#5:4 D5:4  D5:4 B4:4  A4:4 D5:2 F#5:2  E5:8  F#5:4 D5:4  B4:4 G5:4  G5:3 F#5:1 E5:4  C#5:8", 0.5,
              inst_piano, 0, rev=0.6, vel=0.9)
    tr.melody(TITLE_A, 0.5, inst_piano, 8, rev=0.6, vel=0.85)
    for i, c in enumerate(ch):
        notes = chord_notes(c, 3)
        for k, m in enumerate([notes[0] - 12, notes[0], notes[1], notes[2]]):
            tr.add(inst_piano(hz(m), 2 * tr.beat, 0.4), (i * 4 + k * 0.5) * tr.beat, 0.2, 0.5)
    tr.render('sad', rev_time=3.0, rev_mix=0.6)


def song_town():
    tr = Rep(118, 16)
    A = ['F', 'C', 'Dm', 'Bb', 'F', 'C', 'Bb', 'C']
    B = ['Dm', 'Bb', 'F', 'C', 'Dm', 'Bb', 'Gm', 'C']
    ch = A + B
    tr.chords_pad(ch, vel=0.4)
    tr.bass(ch, [(0, 1, 0), (1.5, 0.5, 1), (2, 1, 2), (3, 0.5, 1), (3.5, 0.5, 0)])
    tr.arp(ch, step=0.5, octave=4, inst=inst_pluck, vel=0.5)
    mel_a = ("C5:2 F5:2 A5:2 G5:2  E5:4 C5:4  D5:2 F5:2 A5:2 C6:2  Bb5:4 A5:2 G5:2 "
             "A5:2 F5:2 C5:2 F5:2  G5:3 E5:1 C5:4  D5:2 F5:2 Bb5:2 A5:2  G5:6 r:2")
    mel_b = ("A5:3 F5:1 D5:4  F5:3 D5:1 Bb4:4  C5:2 F5:2 A5:2 C6:2  C6:4 Bb5:2 G5:2 "
             "A5:3 F5:1 D5:4  Bb5:2 A5:2 G5:2 F5:2  G5:2 Bb5:2 D6:2 C6:2  C6:6 r:2")
    tr.melody(mel_a, 0.5, inst_lead, 0, vel=0.7, rev=0.3)
    tr.melody(mel_b, 0.5, inst_lead, 8, vel=0.7, rev=0.3)
    tr.melody(mel_b, 0.5, inst_bell, 8, vel=0.25, transpose=12, pan=0.4)
    tr.drums({'k': 'x.......x.x.....', 's': '....x.......x...', 'h': 'x.x.x.x.x.x.x.xo'}, vel=0.7)
    tr.render('town', rev_time=1.6, rev_mix=0.35, delay=0.75)


def song_steam():
    tr = Rep(150, 16)
    A = ['Em', 'C', 'D', 'B7', 'Em', 'C', 'Am', 'B7']
    B = ['C', 'D', 'Bm', 'Em', 'Am', 'D', 'G', 'B7']
    ch = A + B
    tr.bass(ch, [(i * 0.5, 0.45, [0, 0, 2, 0, 1, 0, 2, 3][i]) for i in range(8)], vel=0.9)
    tr.arp(ch, step=0.25, octave=4, inst=inst_pluck, vel=0.45, order=(0, 1, 2, 4, 2, 1, 3, 2))
    tr.chords_pad(ch, vel=0.35)
    mel_a = ("B4:2 E5:2 G5:2 B5:2  A5:3 G5:1 E5:4  F#5:2 A5:2 D6:2 C6:2  B5:6 r:2 "
             "B4:2 E5:2 G5:2 B5:2  C6:3 B5:1 G5:4  A5:2 G5:2 F#5:2 E5:2  D#5:6 r:2")
    mel_b = ("E6:3 D6:1 C6:4  D6:3 C6:1 A5:4  B5:2 A5:2 F#5:2 D5:2  E5:2 G5:2 B5:4 "
             "C6:2 B5:2 A5:2 E5:2  F#5:2 A5:2 D6:4  D6:2 B5:2 G5:2 B5:2  D#6:4 B5:4")
    tr.melody(mel_a, 0.5, inst_lead, 0, vel=0.75)
    tr.melody(mel_b, 0.5, inst_lead, 8, vel=0.75)
    tr.melody(mel_b, 0.5, inst_supersaw, 8, vel=0.3, transpose=-12, pan=-0.3)
    tr.drums({'k': 'x...x...x...x...', 's': '....x.......x..x', 'h': 'x.xox.xox.xox.xo'}, vel=0.75)
    tr.render('steam', rev_time=1.4, rev_mix=0.3, delay=0.75)


def song_garden():
    tr = Rep(138, 16)
    A = ['A', 'F#m', 'D', 'E', 'A', 'C#m', 'D', 'E']
    B = ['D', 'E', 'C#m', 'F#m', 'Bm', 'E', 'A', 'E']
    ch = A + B
    tr.chords_pad(ch, vel=0.45)
    tr.bass(ch, [(0, 0.75, 0), (0.75, 0.75, 1), (1.5, 0.5, 2), (2, 0.75, 0), (2.75, 0.75, 1), (3.5, 0.5, 3)])
    tr.arp(ch, step=0.25, octave=5, inst=inst_bell, vel=0.25, order=(0, 2, 1, 2, 3, 2, 1, 2))
    mel_a = ("E5:2 A5:2 C#6:2 B5:2  A5:4 F#5:4  F#5:2 A5:2 D6:2 C#6:2  B5:6 r:2 "
             "E5:2 A5:2 C#6:2 E6:2  E6:3 C#6:1 G#5:4  A5:2 B5:2 C#6:2 D6:2  B5:6 r:2")
    mel_b = ("A5:2 F#5:2 D5:2 F#5:2  G#5:2 B5:2 E6:4  E6:3 C#6:1 G#5:4  A5:3 F#5:1 C#5:4 "
             "D5:2 F#5:2 B5:2 D6:2  D6:2 C#6:2 B5:2 G#5:2  A5:2 C#6:2 E6:2 A6:2  G#6:6 r:2")
    tr.melody(mel_a, 0.5, inst_lead, 0, vel=0.7, rev=0.4)
    tr.melody(mel_b, 0.5, inst_lead, 8, vel=0.7, rev=0.4)
    tr.drums({'k': 'x.....x...x.....', 's': '....x.......x...', 'h': '..x...x...x...x.', 'c': '............x...'}, vel=0.7)
    tr.render('garden', rev_time=2.0, rev_mix=0.45, delay=0.75)


def song_archive():
    tr = Rep(108, 16)
    A = ['Cm', 'Ab', 'Bb', 'G', 'Cm', 'Ab', 'Fm', 'G']
    B = ['Ab', 'Bb', 'Gm', 'Cm', 'Fm', 'Bb', 'Ebmaj7', 'G']
    ch = A + B
    tr.chords_pad(ch, vel=0.55, rev=0.7)
    tr.bass(ch, [(0, 1.5, 0), (1.5, 0.5, 1), (2.5, 1.5, 2)], vel=0.7)
    tr.arp(ch, step=0.25, octave=5, inst=inst_bell, vel=0.22, order=(0, 1, 2, 3, 2, 1, 0, 2), rev=0.6)
    mel_a = ("G5:4 Eb5:2 C5:2  C6:4 Ab5:4  Bb5:3 Ab5:1 G5:2 F5:2  G5:6 r:2 "
             "G5:4 Eb5:2 C5:2  Eb6:4 C6:4  Ab5:2 C6:2 F6:2 Eb6:2  D6:6 r:2")
    mel_b = ("C6:4 Bb5:2 Ab5:2  Bb5:4 D6:4  G5:2 Bb5:2 D6:2 G6:2  G6:6 r:2 "
             "F6:3 Eb6:1 C6:4  D6:3 C6:1 Bb5:4  Bb5:2 G5:2 Eb5:2 G5:2  B5:8")
    tr.melody(mel_a, 0.5, inst_bell, 0, vel=0.6, rev=0.6)
    tr.melody(mel_b, 0.5, inst_lead, 8, vel=0.55, rev=0.5)
    tr.drums({'k': 'x.........x.....', 's': '........x.......', 'h': 'x.x.x.x.x.x.x.x.'}, vel=0.55)
    tr.render('archive', rev_time=2.8, rev_mix=0.55, delay=0.5)


def song_boss():
    tr = Rep(172, 16)
    A = ['Dm', 'Bb', 'C', 'A', 'Dm', 'Bb', 'Gm', 'A']
    B = ['Bb', 'C', 'Am', 'Dm', 'Gm', 'C', 'F', 'A']
    ch = A + B
    tr.bass(ch, [(i * 0.5, 0.45, [0, 2, 0, 2, 0, 2, 1, 2][i]) for i in range(8)], vel=1.0)
    tr.arp(ch, step=0.25, octave=4, inst=inst_pluck, vel=0.4, order=(0, 2, 4, 2, 1, 3, 2, 4))
    mel_a = ("D5:1 F5:1 A5:2 D6:2 C6:1 A5:1  Bb5:4 F5:4  G5:2 A5:2 C6:2 E6:2  E6:4 C#6:4 "
             "D6:2 A5:2 F5:2 D5:2  F5:2 Bb5:2 D6:4  D6:2 C6:2 Bb5:2 G5:2  A5:2 C#6:2 E6:4")
    mel_b = ("F6:4 D6:2 Bb5:2  G6:4 E6:2 C6:2  E6:3 C6:1 A5:2 C6:2  D6:6 F6:2 "
             "G6:3 F6:1 D6:2 Bb5:2  C6:2 E6:2 G6:4  F6:2 E6:2 D6:2 C6:2  C#6:4 E6:4")
    tr.melody(mel_a, 0.5, inst_supersaw, 0, vel=0.65)
    tr.melody(mel_b, 0.5, inst_supersaw, 8, vel=0.7)
    tr.melody(mel_b, 0.5, inst_lead, 8, vel=0.3, transpose=-12, pan=0.3)
    tr.chords_pad(ch, vel=0.3)
    tr.drums({'k': 'x.x.x...x.x.x..x', 's': '....o.......o.x.', 'h': 'xxoxxxoxxxoxxxox'}, vel=0.8)
    tr.render('boss', rev_time=1.2, rev_mix=0.25, delay=0.75, gain=0.92)


def song_final():
    tr = Rep(160, 16)
    A = ['Bm', 'G', 'D', 'A', 'Bm', 'G', 'Em', 'F#']
    B = ['G', 'A', 'F#m', 'Bm', 'Em', 'A', 'D', 'F#']
    ch = A + B
    tr.bass(ch, [(i * 0.5, 0.45, [0, 0, 2, 0, 0, 2, 1, 2][i]) for i in range(8)], vel=1.0)
    tr.arp(ch, step=0.25, octave=4, inst=inst_pluck, vel=0.38)
    tr.chords_pad(ch, vel=0.45)
    # leitmotif (title theme) transformed into the battle melody
    mel_a = ("F#5:2 B5:2 D6:2 F#6:2  E6:3 D6:1 B5:4  A5:2 D6:2 F#6:2 A6:2  E6:6 C#6:2 "
             "D6:2 B5:2 F#5:2 B5:2  G5:2 B5:2 E6:4  E6:2 D6:2 B5:2 G5:2  A#5:8")
    tr.melody(mel_a, 0.5, inst_supersaw, 0, vel=0.65)
    tr.melody(TITLE_B, 0.5, inst_supersaw, 8, vel=0.65, transpose=-3 + 12 - 12)
    tr.melody(TITLE_B, 0.5, inst_bell, 8, vel=0.3, transpose=9, pan=0.4)
    tr.drums({'k': 'x...x...x...x.x.', 's': '....o.......o...', 'h': 'x.xox.xox.xox.xo', 'c': '............x..x'}, vel=0.8)
    tr.render('final', rev_time=1.8, rev_mix=0.35, delay=0.75)


# ------------------------------------------------------------------ sfx
def sfx(name, x, gain=0.8):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) + 1e-9) * gain
    fade = min(len(x), int(0.005 * SR))
    x[-fade:] *= np.linspace(1, 0, fade)
    write_ogg(f"{OUT}/sfx/{name}.ogg", x, q=5)


def tt(d):
    return np.arange(int(d * SR)) / SR


def sweep(f0, f1, d, wave=np.sin, curve=1.0):
    t = tt(d)
    f = f0 + (f1 - f0) * (t / d) ** curve
    ph = np.cumsum(f) / SR
    if wave is np.sin:
        return np.sin(2 * np.pi * ph)
    return wave(ph)


def make_sfx():
    t = tt(0.12)
    sfx('jump', sweep(380, 820, 0.12, sq) * np.exp(-t * 18) * 0.5 + sweep(380, 820, 0.12) * np.exp(-t * 14), 0.5)
    t = tt(0.1)
    sfx('land', lp(rng.standard_normal(len(t)), 900) * np.exp(-t * 40) + np.sin(2 * np.pi * 90 * t) * np.exp(-t * 35), 0.45)
    t = tt(0.16)
    sfx('grapple_fire', hp(rng.standard_normal(len(t)), 2500) * np.exp(-t * 20) * 0.6 + sweep(1500, 600, 0.16, sq) * np.exp(-t * 25) * 0.4, 0.55)
    t = tt(0.18)
    sfx('grapple_hit', np.sin(2 * np.pi * 1700 * t) * np.exp(-t * 30) + np.sin(2 * np.pi * 2550 * t) * np.exp(-t * 40) * 0.6
        + lp(rng.standard_normal(len(t)), 3000) * np.exp(-t * 60), 0.6)
    t = tt(0.25)
    sfx('zip', hp(rng.standard_normal(len(t)), 1200) * np.sin(np.pi * t / 0.25) * 0.5 + sweep(300, 1400, 0.25, saw) * np.sin(np.pi * t / 0.25) * 0.3, 0.55)
    t = tt(0.22)
    sfx('slash', bp(rng.standard_normal(len(t)), 3200, 1.2) * np.exp(-t * 14) + sweep(2200, 500, 0.22, saw) * np.exp(-t * 18) * 0.3, 0.75)
    t = tt(0.4)
    hit = np.sin(2 * np.pi * np.cumsum(60 + 200 * np.exp(-t * 20)) / SR) * np.exp(-t * 8)
    sfx('strike', np.tanh((hit + bp(rng.standard_normal(len(t)), 2000, 1) * np.exp(-t * 12)) * 2.5), 0.85)
    t = tt(0.2)
    sfx('dash', hp(rng.standard_normal(len(t)), 800) * np.sin(np.pi * t / 0.2) ** 2 + sweep(200, 900, 0.2, tri) * np.exp(-t * 10) * 0.3, 0.55)
    t = tt(0.35)
    sfx('hurt', sweep(900, 150, 0.35, sq) * np.exp(-t * 6) * 0.5 + rng.standard_normal(len(t)) * np.exp(-t * 15) * 0.4, 0.7)
    t = tt(0.6)
    boom = lp(rng.standard_normal(len(t)), 1800) * np.exp(-t * 7) + np.sin(2 * np.pi * np.cumsum(40 + 120 * np.exp(-t * 10)) / SR) * np.exp(-t * 6)
    sfx('explode', np.tanh(boom * 2), 0.8)
    t = tt(0.07)
    sfx('shot', sweep(1200, 500, 0.07, sq) * np.exp(-t * 40), 0.25)
    t = tt(0.09)
    sfx('shot2', sweep(700, 1600, 0.09, tri) * np.exp(-t * 30), 0.25)
    t = tt(0.06)
    sfx('graze', np.sin(2 * np.pi * 2600 * t) * np.exp(-t * 50) + np.sin(2 * np.pi * 3900 * t) * np.exp(-t * 60) * 0.5, 0.3)
    t = tt(1.4)
    burst = (sweep(200, 1800, 1.4, saw, 0.4) * np.exp(-t * 2) * 0.4 + lp(rng.standard_normal(len(t)), 4000) * np.exp(-t * 3)
             + np.sin(2 * np.pi * np.cumsum(50 + 150 * np.exp(-t * 6)) / SR) * np.exp(-t * 3))
    sfx('burst', np.tanh(burst * 1.5), 0.85)
    seq = np.concatenate([inst_bell(hz(midi(n)), 0.25, 1)[:int(0.12 * SR)] for n in ('C6', 'E6', 'G6')] + [inst_bell(hz(midi('C7')), 0.8, 1)])
    sfx('checkpoint', seq, 0.6)
    sfx('pickup', np.concatenate([inst_bell(hz(midi(n)), 0.2, 1)[:int(0.07 * SR)] for n in ('E6', 'G#6', 'B6')] + [inst_bell(hz(midi('E7')), 0.6, 1)]), 0.6)
    sfx('fragment', np.concatenate([inst_piano(hz(midi(n)), 0.4, 1)[:int(0.18 * SR)] for n in ('A5', 'D6', 'F#6')] + [inst_piano(hz(midi('A6')), 1.4, 1)])
        + 0, 0.6)
    t = tt(0.05)
    sfx('menu_move', np.sin(2 * np.pi * 1300 * t) * np.exp(-t * 60), 0.3)
    t = tt(0.18)
    sfx('menu_ok', sweep(700, 1400, 0.09, sq).tolist() + (sweep(1400, 1400, 0.09, sq) * np.exp(-tt(0.09) * 20)).tolist(), 0.3)
    t = tt(1.0)
    warn = sq(np.cumsum(np.where((t * 4) % 1 < 0.5, 880, 660)) / SR) * (((t * 4) % 1) < 0.85)
    sfx('warning', lp(warn, 3000) * np.exp(-t * 0.8), 0.45)
    t = tt(2.5)
    big = np.zeros(len(t))
    for k in range(6):
        o = int(k * 0.25 * SR)
        e = tt(0.8)
        b = lp(rng.standard_normal(len(e)), 1500) * np.exp(-e * 5) + np.sin(2 * np.pi * np.cumsum(40 + 100 * np.exp(-e * 8)) / SR) * np.exp(-e * 4)
        big[o:o + len(b)] += b[:len(big) - o] * (0.6 + k * 0.1)
    sfx('boss_die', np.tanh(big * 1.5), 0.9)
    t = tt(0.3)
    sfx('clang', np.sin(2 * np.pi * 820 * t) * np.exp(-t * 14) + np.sin(2 * np.pi * 1340 * t) * np.exp(-t * 18) * 0.7, 0.5)
    t = tt(0.5)
    sfx('heal', sum(inst_bell(hz(midi(n)), 0.5, 1)[:len(t)] for n in ('C6', 'E6', 'G6')), 0.5)
    t = tt(0.4)
    sfx('laser_charge', sweep(200, 1200, 0.4, saw, 2) * np.minimum(1, t / 0.3) * 0.5, 0.35)
    t = tt(0.5)
    sfx('laser', lp(sq(np.cumsum(np.full(len(t), 110)) / SR) + rng.standard_normal(len(t)) * 0.4, 2500) * np.exp(-t * 4), 0.5)
    t = tt(1.2)
    sfx('door', lp(rng.standard_normal(len(t)), 400) * np.sin(np.pi * t / 1.2) + sweep(80, 50, 1.2, saw) * 0.3, 0.5)
    t = tt(0.25)
    sfx('spell', sweep(400, 1600, 0.25, tri) * np.exp(-t * 6) + sweep(800, 3200, 0.25) * np.exp(-t * 8) * 0.4, 0.45)


# ------------------------------------------------------------------ voices (Celeste-style babble)
FORMANTS = {'a': (800, 1200, 2500), 'e': (500, 1900, 2600), 'i': (300, 2300, 3000), 'o': (500, 900, 2400), 'u': (350, 800, 2300)}


def formant_voice(f0, vowel, dur, contour=0.0, breath=0.05, shift=1.0, bright=1.0):
    t = tt(dur)
    f = f0 * (1 + contour * (t / dur) - 0.5 * contour) * (1 + 0.01 * np.sin(2 * np.pi * 6 * t))
    ph = np.cumsum(f) / SR
    src = saw(ph) * 0.8 + rng.standard_normal(len(t)) * breath
    out = np.zeros(len(t))
    for k, F in enumerate(FORMANTS[vowel]):
        out += bp(src, F * shift, q=6 + k * 2) * [1.0, 0.6 * bright, 0.25 * bright][k]
    e = np.minimum(1, t / 0.012) * np.minimum(1, (dur - t) / 0.03)
    return out * e


def make_voices():
    vowels = list(FORMANTS)

    def save(char, i, x, gain=0.55):
        x = x / (np.max(np.abs(x)) + 1e-9) * gain
        write_ogg(f"{OUT}/voice/{char}_{i}.ogg", x, q=4)

    for i in range(8):
        v = vowels[i % 5]
        save('lumi', i, formant_voice(330 + i * 11, v, 0.085 + (i % 3) * 0.015, contour=[0.15, -0.1, 0.25, 0.0][i % 4], shift=1.18, bright=1.2))
        save('papa', i, formant_voice(118 + i * 4, v, 0.11 + (i % 3) * 0.02, contour=[-0.08, 0.05, -0.12, 0.0][i % 4], shift=0.95, breath=0.08))
        core = formant_voice(105 + i * 5, v, 0.12, contour=-0.1, shift=0.9)
        tc = tt(0.12)
        core = core * (0.6 + 0.4 * sq(tc * 42)) + formant_voice(210 + i * 9, v, 0.12, shift=1.1) * 0.3
        save('core', i, np.round(core * 6) / 6)
        save('vesper', i, formant_voice(255 + i * 8, v, 0.1, contour=[0.2, -0.15][i % 2], shift=1.1, bright=0.8, breath=0.1))
        save('noor', i, formant_voice(200 + i * 6, v, 0.12, contour=[-0.05, 0.08][i % 2], shift=1.0, bright=0.7, breath=0.12))
        # pip: chirpy bleeps
        d = 0.07 + (i % 3) * 0.015
        tp = tt(d)
        f0, f1 = 900 + i * 90, [1500, 700, 1800, 1100][i % 4] + i * 40
        x = sq(np.cumsum(f0 + (f1 - f0) * (tp / d) ** 0.7) / SR, 0.4) * 0.4 + sweep(f0, f1, d) * 0.6
        save('pip', i, lp(x, 5000) * np.minimum(1, (d - tp) / 0.01), 0.4)
        # kettle: clunky square + steam hiss
        tk = tt(0.1)
        x = sq(np.cumsum(np.full(len(tk), 130 + i * 9) * (1 + 0.3 * sq(tk * 30))) / SR) * 0.6
        x = lp(x, 1400) + hp(rng.standard_normal(len(tk)), 4000) * 0.15
        save('kettle', i, x * np.minimum(1, (0.1 - tk) / 0.02), 0.5)
        # narrator: soft music-box tick
        save('narrator', i, inst_bell(hz(midi(['A5', 'B5', 'C#6', 'D6', 'E6', 'F#6', 'A6', 'D6'][i])), 0.12, 0.6)[:int(0.12 * SR)], 0.25)


if __name__ == '__main__':
    import sys
    which = sys.argv[1:] or ['music', 'sfx', 'voice']
    if 'sfx' in which:
        make_sfx()
        print('sfx done')
    if 'voice' in which:
        make_voices()
        print('voices done')
    if 'music' in which:
        for fn in (song_title, song_sad, song_town, song_steam, song_garden, song_archive, song_boss, song_final):
            fn()
