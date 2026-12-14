"""
lib_synth.py - Biblioteca de síntesis para el audio de "El Secreto de Rumiñahui".
Todos los sonidos se generan desde cero (síntesis aditiva/sustractiva y ruido filtrado):
no se usa ninguna muestra, grabación ni melodía de terceros.
"""
import numpy as np
from scipy import signal

SR = 44100
RNG = np.random.default_rng(1533)   # año de la historia: resultados reproducibles

# ----------------------------------------------------------------- notas
_NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def midi(name):
    p = _NOTE[name[0]]
    i = 1
    if name[i] in '#b':
        p += 1 if name[i] == '#' else -1
        i += 1
    return 12 * (int(name[i:]) + 1) + p


def hz(name):
    if isinstance(name, (int, float)):
        return float(name)
    return 440.0 * 2 ** ((midi(name) - 69) / 12)


# ----------------------------------------------------------------- utilidades
def tvec(n):
    return np.arange(n) / SR


def noise(n, rng=None):
    return (rng or RNG).standard_normal(n)


def _sos(kind, fc, order=2):
    nyq = SR / 2
    if isinstance(fc, (list, tuple)):
        fc = [min(max(f, 20.0), nyq * 0.98) for f in fc]
        return signal.butter(order, [f / nyq for f in fc], btype=kind, output='sos')
    return signal.butter(order, min(max(fc, 20.0), nyq * 0.98) / nyq, btype=kind, output='sos')


def lp(x, fc, order=2):
    return signal.sosfilt(_sos('low', fc, order), x)


def hp(x, fc, order=2):
    return signal.sosfilt(_sos('high', fc, order), x)


def bp(x, f1, f2, order=2):
    return signal.sosfilt(_sos('band', [f1, f2], order), x)


def env_ar(n, a, r, curve=3.0):
    """Ataque lineal-suave y caída exponencial; n en muestras."""
    e = np.ones(n)
    na = max(1, int(a * SR))
    na = min(na, n)
    e[:na] = np.sin(np.linspace(0, np.pi / 2, na)) ** 2
    nr = min(n, max(1, int(r * SR)))
    e[n - nr:] *= (np.linspace(1, 0, nr) ** curve)
    return e


def fade_out(x, secs):
    n = min(len(x), int(secs * SR))
    x = x.copy()
    g = np.linspace(1, 0, n) ** 2
    x[-n:] *= g[:, None] if x.ndim == 2 else g
    return x


def stereo_from_mono(x, pan=0.0):
    ang = (pan + 1) * np.pi / 4
    return np.stack([x * np.cos(ang), x * np.sin(ang)], axis=1)


def to_db(x):
    return 20 * np.log10(max(x, 1e-9))


def rms(x):
    return float(np.sqrt(np.mean(np.square(x))))


class Buf:
    """Búfer estéreo donde se colocan eventos en el tiempo."""

    def __init__(self, seconds):
        self.n = int(seconds * SR)
        self.a = np.zeros((self.n, 2))

    def add(self, sig, t, gain=1.0, pan=0.0):
        i = int(t * SR)
        if i >= self.n or i + len(sig) <= 0:
            return
        s = stereo_from_mono(sig, pan) * gain if sig.ndim == 1 else sig * gain
        j = min(self.n, i + len(s))
        k0 = max(0, -i)
        self.a[max(i, 0):j] += s[k0:k0 + (j - max(i, 0))]


# ----------------------------------------------------------------- reverberación
_IR_CACHE = {}


def make_ir(rt60, predelay=0.018, seed=7, bright=7000.0, dark=1700.0):
    key = (rt60, predelay, seed, bright, dark)
    if key in _IR_CACHE:
        return _IR_CACHE[key]
    rng = np.random.default_rng(seed)
    n = int(rt60 * 1.15 * SR)
    t = tvec(n)
    irs = []
    for _ in range(2):
        a = lp(rng.standard_normal(n), bright) * np.exp(-6.9 * t / rt60)
        b = lp(rng.standard_normal(n), dark) * np.exp(-6.9 * t / (rt60 * 1.35))
        ir = a * 0.55 + b * 0.9
        ir[:int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
        ir = np.concatenate([np.zeros(int(predelay * SR)), ir])
        irs.append(ir / np.sqrt(np.sum(ir ** 2)))
    m = max(len(irs[0]), len(irs[1]))
    out = np.stack([np.pad(irs[0], (0, m - len(irs[0]))), np.pad(irs[1], (0, m - len(irs[1])))], axis=1)
    _IR_CACHE[key] = out
    return out


def reverb(x, rt60=2.5, wet=0.3, predelay=0.018, seed=7, extend=True, bright=7000.0, dark=1700.0):
    """x: estéreo (n,2). Devuelve seco + húmedo (más largo si extend)."""
    ir = make_ir(rt60, predelay, seed, bright, dark)
    n_out = len(x) + (len(ir) if extend else 0)
    out = np.zeros((n_out, 2))
    out[:len(x)] += x
    for c in range(2):
        # se mezcla cada canal con ambos IR para un campo difuso/ancho
        w = signal.fftconvolve(x[:, c], ir[:, c])
        w2 = signal.fftconvolve(x[:, c], ir[:, 1 - c])
        w = 0.7 * w + 0.3 * w2
        m = min(n_out, len(w))
        out[:m, c] += wet * w[:m]
    return out


def fold_loop(x, length):
    """Pliega la cola de reverberación sobre el inicio: bucle perfecto (sin corte)."""
    out = x[:length].copy()
    tail = x[length:]
    k = 0
    while k < len(tail):
        seg = tail[k:k + length]
        out[:len(seg)] += seg
        k += length
    return out


def soft_limit(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive) if drive > 0 else x


def normalize_peak(x, peak_db=-1.0):
    p = np.max(np.abs(x))
    return x * (10 ** (peak_db / 20) / p) if p > 0 else x


def set_rms(x, target_db, peak_db=-1.0):
    """Ajusta a RMS objetivo y controla picos con limitador suave."""
    g = 10 ** (target_db / 20) / max(rms(x), 1e-9)
    y = x * g
    pk = np.max(np.abs(y))
    ceil = 10 ** (peak_db / 20)
    if pk > ceil * 0.8:
        y = np.tanh(y / ceil) * ceil
    return y


# ----------------------------------------------------------------- instrumentos
def quena(freq, dur, vel=1.0, rng=None, scoop=True, vib_depth=13.0, rel=0.28):
    """Flauta andina de insuflación: tono casi senoidal, soplo (chiff) y vibrato tardío."""
    rng = rng or RNG
    n = int((dur + rel) * SR)
    t = tvec(n)
    cents = np.zeros(n)
    if scoop:
        cents += -55 * np.exp(-t / 0.045)
    vib_rate = 5.0 + rng.uniform(-0.4, 0.4)
    cents += vib_depth * np.clip((t - 0.30) / 0.55, 0, 1) * np.sin(2 * np.pi * vib_rate * t + rng.uniform(0, 6.28))
    jit = lp(rng.standard_normal(n), 6.0)
    cents += 3.0 * jit / (np.std(jit) + 1e-9)
    f = freq * 2 ** (cents / 1200.0)
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.20 * np.sin(2 * ph + 0.3) + 0.09 * np.sin(3 * ph + 0.7) + 0.035 * np.sin(4 * ph)
    # soplo: ruido de banda ancha alrededor de 2-5 veces la fundamental
    br = bp(rng.standard_normal(n), min(freq * 1.2, 7000), min(freq * 4.5, 12000), 2)
    br_env = 0.10 + 0.55 * np.exp(-t / 0.09)
    amp = env_ar(n, 0.075, rel, 2.2)
    amp *= 1.0 + 0.04 * np.sin(2 * np.pi * 0.45 * t + 1.0)       # respiración
    y = (0.85 * tone + 0.33 * br * br_env) * amp * vel
    return y * 0.45


def zampona(freq, dur, vel=1.0, rng=None, rel=0.18, chiff=1.0):
    """Zampoña / siku: tubo cerrado -> armónicos impares, soplo muy afinado y ataque 'chiff'."""
    rng = rng or RNG
    n = int((dur + rel) * SR)
    t = tvec(n)
    f = freq * (1 + 0.012 * np.exp(-t / 0.03))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sin(ph) + 0.16 * np.sin(3 * ph) + 0.06 * np.sin(5 * ph)
    breath = bp(rng.standard_normal(n), freq * 0.96, freq * 1.04, 2)
    breath = breath / (np.std(breath) + 1e-9)
    air = hp(rng.standard_normal(n), 2500, 2)
    amp = env_ar(n, 0.045, rel, 2.0)
    y = (tone * 0.8 + breath * (0.30 + 0.55 * chiff * np.exp(-t / 0.10)) + air * 0.06 * np.exp(-t / 0.06)) * amp * vel
    return y * 0.42


def charango(freq, dur=1.3, vel=1.0, rng=None):
    """Charango: cuerda pulsada (cinco órdenes dobles); aditivo con decaimiento por armónico."""
    rng = rng or RNG
    n = int(dur * SR)
    t = tvec(n)
    out = np.zeros(n)
    for course_cents in (-4.0, 3.5):
        f0 = freq * 2 ** (course_cents / 1200.0)
        for k in range(1, 16):
            fk = f0 * k * np.sqrt(1 + 0.0004 * k * k)         # ligera inarmonicidad de cuerda
            if fk > 14000:
                break
            tau = 0.55 / (1 + 0.75 * k)
            a = (1.0 / k ** 1.05) * (1.0 + 0.25 * np.sin(k * 1.7))
            out += a * np.exp(-t / (tau * (dur / 1.3) * 1.6)) * np.sin(2 * np.pi * fk * t + rng.uniform(0, 6.28))
    pluck = hp(rng.standard_normal(n), 2500, 2) * np.exp(-t / 0.004) * 0.35
    out = (out + pluck) * env_ar(n, 0.001, 0.08, 1.5)
    return out * vel * 0.16


def strum(freqs, dur=0.8, vel=1.0, spread=0.011, up=False, rng=None):
    """Rasgueo de charango: varias cuerdas con retardos pequeños."""
    rng = rng or RNG
    fs = list(freqs)[::-1] if up else list(freqs)
    total = int((dur + spread * len(fs)) * SR)
    out = np.zeros(total)
    for i, f in enumerate(fs):
        s = charango(f, dur, vel * rng.uniform(0.85, 1.0), rng)
        o = int(i * spread * SR)
        out[o:o + len(s)] += s[:total - o]
    return out


def bombo(vel=1.0, rng=None, pitch=1.0, dur=1.0):
    """Bombo legüero: parche grave con caída de tono, golpe seco de piel y resonancia."""
    rng = rng or RNG
    n = int(dur * SR)
    t = tvec(n)
    f = (52 + 78 * np.exp(-t / 0.038)) * pitch
    ph = 2 * np.pi * np.cumsum(f) / SR
    body = np.sin(ph) * np.exp(-t / 0.26)
    res = np.sin(2 * np.pi * 104 * pitch * t) * np.exp(-t / 0.13) * 0.28
    skin = lp(rng.standard_normal(n), 1100) * np.exp(-t / 0.022) * 0.55
    click = hp(rng.standard_normal(n), 2800) * np.exp(-t / 0.004) * 0.16
    y = (body + res + skin + click) * env_ar(n, 0.0008, 0.12, 1.5)
    return y * vel * 0.9


def caja(vel=1.0, rng=None, dur=0.35):
    """Caja andina (tambor pequeño con bordón)."""
    rng = rng or RNG
    n = int(dur * SR)
    t = tvec(n)
    body = np.sin(2 * np.pi * (170 + 110 * np.exp(-t / 0.018)) * t) * np.exp(-t / 0.075)
    wires = bp(rng.standard_normal(n), 1800, 6500) * np.exp(-t / 0.085)
    y = (body * 0.55 + wires * 0.75) * env_ar(n, 0.0005, 0.1, 1.5)
    return y * vel * 0.55


def chajchas(vel=1.0, rng=None, dur=0.12):
    """Chajchas (pezuñas de cabra secas): crepitar agudo y corto."""
    rng = rng or RNG
    n = int(dur * SR)
    out = np.zeros(n)
    for k in range(4):
        o = int(k * 0.011 * SR) + int(rng.uniform(0, 0.004) * SR)
        m = n - o
        tt = tvec(m)
        out[o:] += bp(rng.standard_normal(m), 3800, 11000) * np.exp(-tt / 0.018) * (0.55 ** k) * 1.0
    return out * vel * 0.30


def pututu(freq, dur, vel=1.0, rng=None, rel=0.9, attack=0.35):
    """Pututu (trompeta de caracola andina): grave, brillante y áspera."""
    rng = rng or RNG
    n = int((dur + rel) * SR)
    t = tvec(n)
    f = freq * (1 - 0.018 * np.exp(-t / 0.5)) * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    saw = np.zeros(n)
    for k in range(1, 22):
        saw += np.sin(k * ph + 0.3 * k) / k ** 0.9
    y = saw * 0.5
    y = signal.sosfilt(_sos('band', [freq * 1.2, 1100], 2), y) * 3.0 + lp(saw, 450) * 0.6
    rasp = lp(rng.standard_normal(n), 900) * (1 + 0.5 * np.sin(2 * np.pi * 30 * t)) * 0.18
    amp = env_ar(n, attack, rel, 2.0) * (1 + 0.06 * np.sin(2 * np.pi * 5.5 * t))
    return (y + rasp) * amp * vel * 0.30


def pad(freq, dur, vel=1.0, attack=1.2, rel=1.6, rng=None, cutoff=1500):
    """Cuerdas graves en bordón (tres dientes de sierra desafinados con filtro)."""
    rng = rng or RNG
    n = int((dur + rel) * SR)
    t = tvec(n)
    y = np.zeros(n)
    for det in (-7, 0, 6):
        f = freq * 2 ** (det / 1200.0)
        y += signal.sawtooth(2 * np.pi * f * t + rng.uniform(0, 6.28)) * 0.33
    y = lp(y, cutoff, 2)
    y *= 1 + 0.08 * np.sin(2 * np.pi * 0.2 * t + rng.uniform(0, 6.28))
    return y * env_ar(n, attack, rel, 1.8) * vel * 0.30


def bajo(freq, dur=0.5, vel=1.0):
    """Bajo pulsado (cuerda grave)."""
    n = int(dur * SR)
    t = tvec(n)
    y = np.sin(2 * np.pi * freq * t) + 0.45 * np.sin(4 * np.pi * freq * t) * np.exp(-t / 0.12) + 0.18 * np.sin(6 * np.pi * freq * t) * np.exp(-t / 0.06)
    return y * np.exp(-t / 0.33) * env_ar(n, 0.004, 0.06, 1.5) * vel * 0.55


def bell(freq, dur=2.5, vel=1.0, rng=None):
    """Campanilla / cristal metálico con parciales inarmónicos."""
    rng = rng or RNG
    n = int(dur * SR)
    t = tvec(n)
    y = np.zeros(n)
    for ratio, a, tau in [(1.0, 1.0, 0.9), (2.76, 0.45, 0.55), (5.4, 0.22, 0.32), (8.93, 0.10, 0.18), (1.5, 0.12, 0.7)]:
        y += a * np.sin(2 * np.pi * freq * ratio * t + rng.uniform(0, 6.28)) * np.exp(-t / (tau * dur / 2.5))
    y += hp(rng.standard_normal(n), 4000) * np.exp(-t / 0.006) * 0.15
    return y * env_ar(n, 0.002, 0.2, 1.5) * vel * 0.22


def riser(dur, vel=1.0, f0=300, f1=6000, rng=None):
    """Barrido de ruido creciente (tensión)."""
    rng = rng or RNG
    n = int(dur * SR)
    t = tvec(n)
    x = rng.standard_normal(n)
    out = np.zeros(n)
    centers = np.geomspace(f0, f1, 14)
    for i, c in enumerate(centers):
        center_t = dur * (i + 1) / len(centers)
        w = np.exp(-0.5 * ((t - center_t) / (dur / len(centers) * 1.6)) ** 2)
        out += bp(x, c * 0.8, c * 1.25, 2) * w
    return out * (t / dur) ** 1.6 * vel * 0.7


def whoosh(dur, f0, f1, vel=1.0, rng=None, bw=1.5):
    """Silbido de aire (movimiento rápido de arma)."""
    rng = rng or RNG
    n = int(dur * SR)
    t = tvec(n)
    x = rng.standard_normal(n)
    out = np.zeros(n)
    centers = np.geomspace(f0, f1, 16)
    for i, c in enumerate(centers):
        center_t = dur * (i + 0.5) / len(centers)
        w = np.exp(-0.5 * ((t - center_t) / (dur / len(centers) * 1.5)) ** 2)
        out += bp(x, c / bw, min(c * bw, 20000), 2) * w
    e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.5
    return out * e * vel * 0.9
