"""
make_sfx.py - Efectos de sonido y ambiente originales (síntesis; sin muestras de terceros).
"""
import numpy as np
import lib_synth as L
from lib_synth import SR, hz, tvec, bp, lp, hp


def R(seed):
    return np.random.default_rng(seed)


def pad_to(x, n):
    if x.ndim == 1:
        return np.pad(x, (0, max(0, n - len(x))))[:n]
    return np.pad(x, ((0, max(0, n - len(x))), (0, 0)))[:n]


def mono(x):
    return x.mean(axis=1) if x.ndim == 2 else x


def mix_at(total, parts):
    """parts: lista de (señal mono, tiempo_s, ganancia)."""
    out = np.zeros(int(total * SR))
    for s, t, g in parts:
        i = int(t * SR)
        m = min(len(out) - i, len(s))
        if m > 0:
            out[i:i + m] += s[:m] * g
    return out


def trim_fade(x, secs=0.02):
    return L.fade_out(x, secs)


# ------------------------------------------------------------------ pasos
def paso_tierra(seed):
    rng = R(seed)
    n = int(0.22 * SR)
    t = tvec(n)
    thud = lp(rng.standard_normal(n), 380 + rng.uniform(-60, 80)) * np.exp(-t / 0.035)
    body = np.sin(2 * np.pi * (88 + rng.uniform(-14, 18)) * t) * np.exp(-t / 0.035) * 0.7
    grit = np.zeros(n)
    for _ in range(rng.integers(5, 9)):
        o = int(rng.uniform(0.0, 0.075) * SR)
        m = n - o
        tt = tvec(m)
        grit[o:] += bp(rng.standard_normal(m), rng.uniform(1100, 2200), rng.uniform(3500, 6500)) * np.exp(-tt / 0.011) * rng.uniform(0.15, 0.5)
    rustle = bp(rng.standard_normal(n), 2200, 7500) * np.exp(-t / 0.07) * 0.12
    y = (thud * 1.4 + body + grit + rustle) * L.env_ar(n, 0.002, 0.05, 1.5)
    return y / np.max(np.abs(y))


def paso_armadura(seed):
    rng = R(seed)
    base = paso_tierra(seed + 50)
    n = len(base)
    out = base * 0.9
    for _ in range(rng.integers(3, 6)):
        o = int(rng.uniform(0.0, 0.12) * SR)
        f = rng.uniform(2200, 5200)
        m = n - o
        tt = tvec(m)
        ring = sum(np.sin(2 * np.pi * f * r * tt) * a for r, a in ((1, 1), (1.54, .5), (2.31, .25))) * np.exp(-tt / rng.uniform(0.035, 0.09))
        out[o:] += ring * rng.uniform(0.07, 0.17)
    return out / np.max(np.abs(out))


# ------------------------------------------------------------------ combate
def _thud(freq, dur, rng, dull=500, a=1.0):
    n = int(dur * SR)
    t = tvec(n)
    return (np.sin(2 * np.pi * (freq + 45 * np.exp(-t / 0.03)) * t) * np.exp(-t / (dur / 4)) + lp(rng.standard_normal(n), dull) * np.exp(-t / (dur / 7)) * 0.8) * a


def golpe_lanza(seed):
    rng = R(seed)
    w = L.whoosh(0.11, 900, 4200, 0.8, rng)
    th = _thud(110 + 15 * (seed % 3), 0.26, rng, 900)
    tip = hp(rng.standard_normal(int(0.03 * SR)), 3000) * np.exp(-tvec(int(0.03 * SR)) / 0.006) * 0.35
    y = mix_at(0.4, [(w, 0.0, 0.55), (th, 0.085, 1.0), (tip, 0.085, 0.7)])
    return trim_fade(y)


def golpe_maza(seed):
    rng = R(seed)
    w = L.whoosh(0.15, 250, 1800, 0.9, rng, bw=1.8)
    th = _thud(68 + 6 * (seed % 2), 0.5, rng, 700, 1.3)
    crack = hp(rng.standard_normal(int(0.05 * SR)), 1500) * np.exp(-tvec(int(0.05 * SR)) / 0.01) * 0.6
    ring = sum(np.sin(2 * np.pi * f * tvec(int(0.3 * SR))) * a for f, a in ((310, 1), (640, .4), (1190, .2))) * np.exp(-tvec(int(0.3 * SR)) / 0.07) * 0.2
    y = mix_at(0.7, [(w, 0.0, 0.6), (th, 0.12, 1.0), (crack, 0.12, 0.8), (ring, 0.12, 0.8)])
    return trim_fade(y)


def golpe_acero(seed):
    rng = R(seed)
    base = rng.uniform(780, 1150)
    n = int(0.55 * SR)
    t = tvec(n)
    clang = sum(np.sin(2 * np.pi * base * r * t + rng.uniform(0, 6)) * a * np.exp(-t / d) for r, a, d in
                ((1, 1, .22), (2.32, .6, .14), (3.7, .45, .09), (5.4, .3, .05), (7.1, .2, .03)))
    clang += hp(rng.standard_normal(n), 3500) * np.exp(-t / 0.008) * 0.5
    w = L.whoosh(0.1, 1200, 5000, 0.8, rng)
    th = _thud(130, 0.2, rng, 800, 0.7)
    y = mix_at(0.7, [(w, 0.0, 0.5), (clang, 0.075, 0.5), (th, 0.075, 0.9)])
    return trim_fade(y)


def golpe_critico(seed=5):
    rng = R(seed)
    th = _thud(60, 0.55, rng, 600, 1.4)
    ring = L.bell(hz('D6'), 1.0, 1.0, rng)
    ring2 = L.bell(hz('A5'), 1.0, 0.8, rng)
    w = L.whoosh(0.12, 800, 6000, 1.0, rng)
    y = mix_at(1.1, [(w, 0.0, 0.5), (th, 0.1, 0.9), (ring, 0.1, 0.9), (ring2, 0.13, 0.7)])
    return trim_fade(y, 0.1)


def bloqueo(seed):
    rng = R(seed)
    n = int(0.3 * SR)
    t = tvec(n)
    f = 520 + 90 * seed
    wood = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(2 * np.pi * f * 2.13 * t)) * np.exp(-t / 0.05)
    tock = bp(rng.standard_normal(n), 350, 1500) * np.exp(-t / 0.025) * 1.2
    ring = sum(np.sin(2 * np.pi * x * t) * a for x, a in ((1450 + 100 * seed, 1), (3100, .4))) * np.exp(-t / 0.09) * 0.25
    y = (wood * 0.7 + tock + ring) * L.env_ar(n, 0.001, 0.06, 1.5)
    return y


def disparo_arcabuz(seed):
    rng = R(seed)
    n = int(0.6 * SR)
    t = tvec(n)
    crack = hp(rng.standard_normal(n), 1500) * np.exp(-t / 0.012)
    blast = lp(rng.standard_normal(n), 3500) * np.exp(-t / 0.07)
    boom = np.sin(2 * np.pi * (48 + 70 * np.exp(-t / 0.05)) * t) * np.exp(-t / 0.22) * 1.3
    dry = (crack * 0.7 + blast * 0.9 + boom) * L.env_ar(n, 0.0004, 0.05, 1.5)
    st = L.reverb(L.stereo_from_mono(dry), rt60=0.9 + 0.1 * seed, wet=0.45, extend=True, seed=seed + 4)
    y = mono(st)
    return L.fade_out(y, 0.15)


def impacto_bala(seed):
    rng = R(seed)
    th = _thud(90, 0.3, rng, 600, 1.1)
    splat = bp(rng.standard_normal(int(0.1 * SR)), 600, 3000) * np.exp(-tvec(int(0.1 * SR)) / 0.03) * 0.7
    return trim_fade(mix_at(0.35, [(th, 0.0, 1.0), (splat, 0.0, 0.7)]))


def especial_q(seed=9):
    rng = R(seed)
    w = L.whoosh(0.34, 250, 5500, 1.0, rng)
    boom = L.bombo(1.2, rng, 0.8, 0.9)
    th = _thud(55, 0.7, rng, 500, 1.4)
    ring = L.bell(hz('D5'), 1.1, 1.0, rng)
    ring2 = L.bell(hz('A5'), 1.1, 0.7, rng)
    crack = hp(rng.standard_normal(int(0.06 * SR)), 1800) * np.exp(-tvec(int(0.06 * SR)) / 0.012) * 0.6
    y = mix_at(1.3, [(w, 0.0, 0.7), (boom, 0.28, 0.9), (th, 0.3, 0.8), (crack, 0.3, 0.8), (ring, 0.3, 0.8), (ring2, 0.33, 0.6)])
    return trim_fade(y, 0.2)


def muerte(enemigo, seed):
    rng = R(seed)
    th = _thud(70, 0.5, rng, 600, 1.1)
    cloth = bp(rng.standard_normal(int(0.4 * SR)), 300, 2500) * np.sin(np.pi * np.linspace(0, 1, int(0.4 * SR))) * 0.25
    parts = [(cloth, 0.0, 0.6), (th, 0.18, 1.0)]
    if enemigo:
        for k in range(rng.integers(4, 7)):
            nn = int(0.25 * SR)
            tt = tvec(nn)
            f = rng.uniform(900, 2800)
            parts.append((sum(np.sin(2 * np.pi * f * r * tt) * a for r, a in ((1, 1), (2.7, .5), (4.4, .3))) * np.exp(-tt / rng.uniform(.03, .09)),
                          0.2 + rng.uniform(0, 0.35), rng.uniform(0.12, 0.3)))
    else:
        q = L.quena(hz('A4'), 0.9, 0.7, rng, scoop=False, vib_depth=20, rel=0.5)
        # glissando descendente (lamento breve)
        n = len(q)
        parts.append((q * np.linspace(1, 0.3, n), 0.2, 0.55))
    y = mix_at(1.4, parts)
    return trim_fade(y, 0.2)


# ------------------------------------------------------------------ objetos y misterio
def hierba_recogida(seed=1):
    rng = R(seed)
    n = int(0.45 * SR)
    t = tvec(n)
    rustle = bp(rng.standard_normal(n), 1800, 7000) * (np.sin(np.pi * np.clip(t / 0.4, 0, 1)) ** 2) * (1 + 0.6 * np.sin(2 * np.pi * 22 * t)) * 0.5
    parts = [(rustle, 0.0, 0.8)]
    for i, nm in enumerate(['G5', 'D6', 'A6', 'D7']):
        parts.append((L.bell(hz(nm), 1.4, 0.8, rng), 0.07 + 0.075 * i, 0.55))
    y = L.stereo_from_mono(mix_at(1.8, parts))
    y = L.reverb(y, rt60=1.6, wet=0.3, extend=False)
    return L.fade_out(y, 0.4)


def tesoro_hallazgo(seed=2):
    rng = R(seed)
    parts = []
    for _ in range(16):
        f = rng.uniform(2600, 5200)
        n = int(0.4 * SR)
        t = tvec(n)
        coin = sum(np.sin(2 * np.pi * f * r * t + rng.uniform(0, 6)) * a for r, a in ((1, 1), (1.53, .55), (2.31, .3), (3.12, .15))) * np.exp(-t / rng.uniform(0.06, 0.16))
        coin += hp(rng.standard_normal(n), 5000) * np.exp(-t / 0.004) * 0.3
        parts.append((coin, rng.uniform(0.0, 0.9) ** 1.3, rng.uniform(0.12, 0.3)))
    for nm, t0 in [('D5', 0.55), ('A5', 0.65), ('D6', 0.78), ('F#6', 0.9), ('A6', 1.04)]:
        parts.append((L.bell(hz(nm), 3.2, 1.0, rng), t0, 0.5))
    mono_y = mix_at(4.2, parts)
    p = L.pad(hz('D3'), 2.5, 0.8, attack=0.6, rel=1.2, rng=rng, cutoff=1800)
    mono_y[:len(p)] += p[:len(mono_y)] * 0.5
    y = L.stereo_from_mono(mono_y)
    y = L.reverb(y, rt60=2.4, wet=0.3, extend=False)
    return L.fade_out(y, 0.8)


def habilidad_lista(seed=3):
    rng = R(seed)
    y = mix_at(1.0, [(L.bell(hz('A5'), 0.8, 0.9, rng), 0.0, 0.7), (L.bell(hz('D6'), 0.9, 0.9, rng), 0.11, 0.7)])
    y = L.reverb(L.stereo_from_mono(y), rt60=1.0, wet=0.2, extend=False)
    return L.fade_out(y, 0.3)


def misterio_revelacion(seed=4):
    rng = R(seed)
    st = L.Buf(9.0)
    st.add(L.pututu(hz('D2'), 2.4, 0.9, rng, attack=0.9, rel=1.8), 0.0, 0.7, 0.0)
    st.add(L.riser(1.4, 0.45, 300, 5500, rng), 0.3, 0.6, 0.0)
    for nm, t0 in [('D5', 1.3), ('F5', 1.65), ('A5', 2.0), ('C6', 2.4), ('E6', 2.9), ('D6', 3.5)]:
        st.add(L.bell(hz(nm), 3.4, 0.9, rng), t0, 0.55, rng.uniform(-0.7, 0.7))
    for nm in ('D3', 'A3', 'F4'):
        st.add(L.pad(hz(nm), 3.5, 0.7, attack=1.5, rel=2.2, rng=rng, cutoff=1300), 0.5, 0.7, 0.0)
    air = hp(rng.standard_normal(int(4 * SR)), 4000) * np.sin(np.pi * np.linspace(0, 1, 4 * SR)) ** 2 * 0.03
    st.add(air, 0.5, 0.8, 0.0)
    y = L.reverb(st.a, rt60=4.0, wet=0.55, extend=False)
    return L.fade_out(y[:int(8.0 * SR)], 2.0)


def transicion_inicio(seed=6):
    rng = R(seed)
    st = L.Buf(4.2)
    st.add(L.pututu(hz('A3'), 1.2, 1.0, rng, attack=0.15, rel=0.9), 0.0, 1.0, 0.0)
    st.add(L.whoosh(0.9, 200, 4000, 0.7, rng), 0.7, 0.6, 0.0)
    for j in range(14):
        st.add(L.caja(0.15 + 0.5 * j / 13, rng, 0.2), 0.8 + j * 0.055, 0.9, 0.1)
    st.add(L.bombo(1.1, rng, 0.85), 1.6, 1.0, 0.0)
    st.add(L.bell(hz('D6'), 2.0, 0.6, rng), 1.62, 0.5, 0.2)
    y = L.reverb(st.a, rt60=2.0, wet=0.28, extend=False)
    return L.fade_out(y[:int(3.6 * SR)], 1.2)


def transicion_escena(seed=7):
    rng = R(seed)
    st = L.Buf(2.0)
    st.add(L.whoosh(0.8, 250, 3600, 0.8, rng), 0.0, 0.8, 0.0)
    st.add(L.bombo(0.6, rng, 1.0, 0.6), 0.55, 0.9, 0.0)
    st.add(L.bell(hz('A5'), 1.2, 0.5, rng), 0.6, 0.5, -0.3)
    y = L.reverb(st.a, rt60=1.6, wet=0.25, extend=False)
    return L.fade_out(y[:int(1.7 * SR)], 0.6)


def ui_click(seed=8):
    rng = R(seed)
    n = int(0.2 * SR)
    t = tvec(n)
    wood = np.sin(2 * np.pi * 760 * t) * np.exp(-t / 0.03) + bp(rng.standard_normal(n), 800, 3500) * np.exp(-t / 0.012) * 0.6
    ping = L.bell(hz('D6'), 0.4, 0.5, rng)[:n]
    y = wood * 0.7 + ping * 0.5
    return y / np.max(np.abs(y))


def ui_hover(seed=9):
    rng = R(seed)
    n = int(0.06 * SR)
    t = tvec(n)
    y = (np.sin(2 * np.pi * 1180 * t) * np.exp(-t / 0.012) + bp(rng.standard_normal(n), 1500, 6000) * np.exp(-t / 0.006) * 0.3)
    return y / np.max(np.abs(y))


# ------------------------------------------------------------------ naturaleza (puntuales)
def _chirp(f0, f1, dur, rng, am=0.0, curve=1.0, harm=0.25):
    n = int(dur * SR)
    t = tvec(n) / dur
    f = f0 + (f1 - f0) * t ** curve
    if am:
        f = f * (1 + 0.03 * np.sin(2 * np.pi * am * tvec(n)))
    ph = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(ph) + harm * np.sin(2 * ph)
    return y * np.sin(np.pi * np.clip(t, 0, 1)) ** 0.8


def pajaro(kind, seed):
    rng = R(seed)
    parts = []
    t = 0.0
    if kind == 0:      # silbidos descendentes
        for _ in range(rng.integers(3, 6)):
            d = rng.uniform(0.07, 0.14)
            f0 = rng.uniform(3600, 5200)
            parts.append((_chirp(f0, f0 * rng.uniform(0.6, 0.8), d, rng), t, 0.8))
            t += d + rng.uniform(0.05, 0.1)
    elif kind == 1:    # trino rápido
        f0 = rng.uniform(3000, 4200)
        for i in range(rng.integers(9, 14)):
            parts.append((_chirp(f0, f0 * 1.35, 0.045, rng), t, 0.7))
            t += 0.065
    elif kind == 2:    # llamada de dos notas
        parts.append((_chirp(2600, 3900, 0.28, rng, am=14, curve=0.8), 0.0, 0.8))
        parts.append((_chirp(3900, 2300, 0.36, rng, am=10, curve=1.3), 0.34, 0.8))
    else:              # gorjeo
        f = rng.uniform(3200, 4200)
        for i in range(rng.integers(6, 10)):
            d = rng.uniform(0.05, 0.12)
            parts.append((_chirp(f, f + rng.uniform(-900, 1200), d, rng, am=rng.uniform(20, 50)), t, 0.7))
            f = rng.uniform(2800, 5000)
            t += d + rng.uniform(0.02, 0.06)
    y = mix_at(t + 0.9, parts)
    st = L.reverb(L.stereo_from_mono(y), rt60=1.2, wet=0.35, extend=False)
    return L.fade_out(mono(st), 0.35)


def buho(seed):
    rng = R(seed)
    parts = []
    t = 0.0
    for d, f in ([(0.18, 400), (0.18, 390), (0.55, 370)] if seed % 2 else [(0.3, 410), (0.6, 365)]):
        n = int((d + 0.12) * SR)
        tt = tvec(n)
        fr = f * (1 + 0.04 * np.exp(-tt / 0.05) - 0.03 * (tt / d))
        ph = 2 * np.pi * np.cumsum(fr) / SR
        y = (np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph))
        y += lp(rng.standard_normal(n), 900) * 0.05
        y *= L.env_ar(n, 0.07, 0.12, 2.0)
        parts.append((y, t, 0.8))
        t += d + 0.15
    y = mix_at(t + 1.0, parts)
    st = L.reverb(L.stereo_from_mono(y), rt60=2.2, wet=0.55, extend=False)
    return L.fade_out(mono(st), 0.5)


# ------------------------------------------------------------------ ambiente (bucle)
def _periodic_lfo(n, seconds, seed, fmax=0.35, comps=6):
    rng = R(seed)
    t = np.arange(n) / SR
    y = np.zeros(n)
    kmax = max(1, int(fmax * seconds))
    for k in rng.choice(np.arange(1, kmax + 1), size=min(comps, kmax), replace=False):
        y += rng.uniform(0.4, 1.0) * np.sin(2 * np.pi * k * t / seconds + rng.uniform(0, 6.28))
    y = (y - y.min()) / (y.max() - y.min())
    return y


def _fft_band(x, f1, f2):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    f = np.maximum(f, 1e-3)
    H = (1 / np.sqrt(1 + (f1 / f) ** 4)) * (1 / np.sqrt(1 + (f / f2) ** 4))
    return np.fft.irfft(X * H, len(x))


def ambiente_naturaleza(seconds=40.0):
    """Viento de páramo, quebrada lejana y grillos suaves: bucle sin costura (periódico)."""
    n = int(seconds * SR)
    out = np.zeros((n, 2))
    for c in range(2):
        rng = R(900 + c)
        w1 = _fft_band(rng.standard_normal(n), 90, 520)
        w2 = _fft_band(rng.standard_normal(n), 420, 1900)
        w3 = _fft_band(rng.standard_normal(n), 1500, 5200)
        a1 = 0.25 + 0.75 * _periodic_lfo(n, seconds, 11 + c, 0.12)
        a2 = 0.15 + 0.85 * _periodic_lfo(n, seconds, 21 + c, 0.18) ** 1.5
        water = _fft_band(rng.standard_normal(n), 1800, 9000)
        bub = _fft_band(rng.standard_normal(n), 0.5, 18)
        bub = (bub - bub.min()) / (bub.max() - bub.min())
        sig = w1 / np.std(w1) * a1 * 1.0 + w2 / np.std(w2) * a2 * 0.45 + w3 / np.std(w3) * a2 * 0.10 + water / np.std(water) * (0.25 + 0.5 * bub) * 0.07
        out[:, c] = sig
    # grillos / insectos de altura (trinos suaves en posiciones fijas dentro del bucle)
    rng = R(55)
    for _ in range(9):
        t0 = rng.uniform(0.5, seconds - 3.0)
        f = rng.uniform(4300, 5200)
        pan = rng.uniform(-0.8, 0.8)
        for k in range(rng.integers(5, 10)):
            d = 0.16
            nn = int(d * SR)
            tt = tvec(nn)
            chirp = np.sin(2 * np.pi * f * tt) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 42 * tt))) * np.sin(np.pi * tt / d) ** 2
            i = int((t0 + k * 0.23) * SR)
            s = L.stereo_from_mono(chirp, pan) * 0.012
            out[i:i + nn] += s
    return out


# ------------------------------------------------------------------ catálogo
# nombre -> (función, [semillas], pico_dBFS, estéreo?)
def catalogo():
    return [
        ('pasos/paso_tierra', paso_tierra, [1, 2, 3, 4], -12),
        ('pasos/paso_armadura', paso_armadura, [11, 12, 13], -13),
        ('combate/golpe_lanza', golpe_lanza, [1, 2], -6),
        ('combate/golpe_maza', golpe_maza, [1, 2], -5),
        ('combate/golpe_acero', golpe_acero, [1, 2], -6),
        ('combate/golpe_critico', golpe_critico, [5], -5),
        ('combate/bloqueo', bloqueo, [1, 2], -7),
        ('combate/disparo_arcabuz', disparo_arcabuz, [1, 2], -5),
        ('combate/impacto_bala', impacto_bala, [1, 2], -8),
        ('combate/especial_q', especial_q, [9], -3.5),
        ('combate/muerte_aliado', lambda s: muerte(False, s), [1], -6),
        ('combate/muerte_enemigo', lambda s: muerte(True, s), [2], -6),
        ('objetos/hierba_recogida', hierba_recogida, [1], -8),
        ('objetos/tesoro_hallazgo', tesoro_hallazgo, [2], -8),
        ('objetos/habilidad_lista', habilidad_lista, [3], -11),
        ('misterio/misterio_revelacion', misterio_revelacion, [4], -8),
        ('transiciones/transicion_inicio', transicion_inicio, [6], -6),
        ('transiciones/transicion_escena', transicion_escena, [7], -9),
        ('ui/ui_click', ui_click, [8], -11),
        ('ui/ui_hover', ui_hover, [9], -17),
        ('naturaleza/ave_1', lambda s: pajaro(0, s), [1], -17),
        ('naturaleza/ave_2', lambda s: pajaro(1, s), [2], -17),
        ('naturaleza/ave_3', lambda s: pajaro(2, s), [3], -17),
        ('naturaleza/ave_4', lambda s: pajaro(3, s), [4], -17),
        ('naturaleza/buho_1', buho, [1], -15),
        ('naturaleza/buho_2', buho, [2], -15),
    ]
