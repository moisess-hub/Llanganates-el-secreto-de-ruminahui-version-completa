"""
compose_music.py - Composición original (re menor, escala pentatónica andina + cadencia
Dm-C-Bb-A) para "El Secreto de Rumiñahui".
  musica_exploracion  : misterio y búsqueda del tesoro (bucle, ~80 s)
  musica_batalla      : aventura y tensión con ritmo de huayno (bucle, ~71 s)
  stinger_victoria    : fanfarria en re mayor (~9 s)
  stinger_derrota    : lamento en re menor (~8 s)
"""
import numpy as np
import lib_synth as L
from lib_synth import hz, Buf, SR

CH = {   # acordes: bordón grave, notas del charango (rasgueo / arpegio), tríada para zampoña
    'Dm': dict(root='D2', fifth='A2', arp=['D4', 'A4', 'D5', 'F5'], strum=['D4', 'F4', 'A4', 'D5', 'F5'], low='D3'),
    'C':  dict(root='C2', fifth='G2', arp=['C4', 'G4', 'C5', 'E5'], strum=['C4', 'E4', 'G4', 'C5', 'E5'], low='C3'),
    'Bb': dict(root='A#1', fifth='F2', arp=['A#3', 'F4', 'A#4', 'D5'], strum=['A#3', 'D4', 'F4', 'A#4', 'D5'], low='A#2'),
    'A':  dict(root='A1', fifth='E2', arp=['A3', 'E4', 'A4', 'C#5'], strum=['A3', 'C#4', 'E4', 'A4', 'C#5'], low='A2'),
}
CYCLE = ['Dm', 'C', 'Bb', 'A']          # cada acorde dura 2 compases


def jit(rng, ms=6):
    return rng.uniform(-ms, ms) / 1000.0


def play_melody(buf, fn, notes, t0, beat, pan=0.0, gain=1.0, rng=None, **kw):
    """notes: lista de (nombre|None, pulsos[, vel])."""
    rng = rng or L.RNG
    t = t0
    for item in notes:
        name, beats = item[0], item[1]
        vel = item[2] if len(item) > 2 else 1.0
        if name is not None:
            d = beats * beat * 0.97
            sig = fn(hz(name), d, vel * rng.uniform(0.92, 1.05), rng=rng, **kw)
            buf.add(sig, t + jit(rng, 5), gain, pan)
        t += beats * beat


def chord_at(bar):
    return CH[CYCLE[(bar // 2) % 4]]


# =====================================================================
#  A) MÚSICA DE EXPLORACIÓN / INTRODUCCIÓN  (72 bpm, 24 compases)
# =====================================================================
def exploracion():
    rng = np.random.default_rng(101)
    bpm = 72
    beat = 60 / bpm
    bars = 24
    length = bars * 4 * beat
    pad_t = 6.0
    st = {k: Buf(length + pad_t) for k in ('quena', 'zamp', 'char', 'perc', 'drone', 'fx')}

    # tema principal de la quena (compases 5-12) y variación (13-20) -> índice de compás de inicio
    tema_B = [  # (nota, pulsos)  8 compases
        ('A4', 3), ('D5', 1), ('F5', 2), ('E5', 1), ('D5', 1),
        ('E5', 3), ('G5', 1), ('E5', 2), ('D5', 1), ('C5', 1),
        ('D5', 3), ('F5', 1), ('D5', 2), ('C5', 1), ('A#4', 1),
        ('C#5', 2), ('E5', 2), ('A4', 3.2), (None, 0.8),
    ]
    tema_C = [
        ('A5', 1.5), ('G5', .5), ('F5', 1), ('E5', 1), ('D5', 1), ('F5', 1), ('A5', 2),
        ('G5', 1.5), ('F5', .5), ('E5', 1), ('D5', 1), ('E5', 2), ('C5', 2),
        ('F5', 1.5), ('D5', .5), ('A#4', 1), ('D5', 1), ('F5', 1), ('G5', 1), ('F5', 2),
        ('E5', 1), ('C#5', 1), ('E5', 1), ('A5', 1), ('G5', 1), ('F5', 1), ('E5', 2),
    ]
    cierre = [('A4', 2), ('F5', 1), ('E5', 1), ('D5', 3.5), (None, 4.5), (None, 8)]

    play_melody(st['quena'], L.quena, tema_B, 4 * 4 * beat, beat, pan=-0.12, gain=0.95, rng=rng)
    play_melody(st['quena'], L.quena, tema_C, 12 * 4 * beat, beat, pan=-0.12, gain=1.0, rng=rng)
    play_melody(st['quena'], L.quena, cierre, 20 * 4 * beat, beat, pan=-0.12, gain=0.9, rng=rng, vib_depth=16.0)

    # zampoña: respuestas cortas (descenso) en los compases pares de cada acorde de B y
    # melodía doblada una octava abajo (retraso de medio pulso) en C
    resp = {'Dm': [('A4', .5), ('F4', .5), ('D4', 1)], 'C': [('G4', .5), ('E4', .5), ('C4', 1)],
            'Bb': [('F4', .5), ('D4', .5), ('A#3', 1)], 'A': [('E4', .5), ('C#4', .5), ('A3', 1)]}
    for k in range(4):
        bar = 4 + 2 * k
        acorde = CYCLE[k]
        play_melody(st['zamp'], L.zampona, resp[acorde], (bar + 1) * 4 * beat + 2 * beat, beat, pan=0.28, gain=0.85, rng=rng)
    shift = lambda notes, semis: [(None if n is None else _transpose(n, semis), b) for n, b in notes]
    play_melody(st['zamp'], L.zampona, shift(tema_C, -12), 12 * 4 * beat + 0.5 * beat, beat, pan=0.30, gain=0.55, rng=rng, chiff=0.8)

    # charango: armónicos sueltos (intro), arpegio constante (B, C, D)
    for bar in range(0, 4):                       # intro: notas dispersas
        c = CH['Dm']
        for j, nm in enumerate(['D5', 'A5', 'F5', 'A5'] if bar % 2 == 0 else ['A5', 'D6', 'F5', 'D5']):
            if (bar + j) % 2 == 0:
                st['char'].add(L.charango(hz(nm), 1.6, 0.55, rng), bar * 4 * beat + j * beat + jit(rng), 0.7, -0.35)
    for bar in range(4, 24):
        c = chord_at(bar - 4) if bar < 20 else CH['Dm']
        pat = [0, 1, 2, 3, 2, 1, 2, 1]
        vel = 0.62 if bar < 12 else 0.78
        if bar >= 20:
            vel = 0.5
        for j, idx in enumerate(pat):
            t = bar * 4 * beat + j * beat / 2
            st['char'].add(L.charango(hz(c['arp'][idx]), 1.1, vel * (1.0 if j % 2 == 0 else 0.75), rng), t + jit(rng, 4), 0.8, -0.35)

    # bordón (cuerdas graves) por acorde
    for bar in range(0, 24, 2):
        c = CH['Dm'] if bar < 4 or bar >= 20 else chord_at(bar - 4)
        dur = 8 * beat
        st['drone'].add(L.pad(hz(c['root']), dur, 1.0, rng=rng, cutoff=900), bar * 4 * beat, 0.9, 0.0)
        st['drone'].add(L.pad(hz(c['fifth']), dur, 0.8, rng=rng, cutoff=1100), bar * 4 * beat, 0.8, 0.1)
        st['drone'].add(L.pad(hz(c['low']), dur, 0.55, rng=rng, cutoff=1500), bar * 4 * beat, 0.6, -0.1)

    # percusión: latido de bombo suave y chajchas en la sección C
    for bar in range(0, 24):
        t0 = bar * 4 * beat
        v = 0.55 if bar < 12 else 0.75
        if bar >= 20:
            v = 0.35
        st['perc'].add(L.bombo(v, rng, 0.9), t0 + jit(rng, 8), 1.0, 0.0)
        if bar >= 4:
            st['perc'].add(L.bombo(v * 0.55, rng, 0.9), t0 + 2 * beat + jit(rng, 8), 1.0, 0.0)
        if 12 <= bar < 20:
            st['perc'].add(L.bombo(v * 0.5, rng, 1.0), t0 + 3.5 * beat + jit(rng, 8), 1.0, 0.0)
            for j in range(8):
                st['perc'].add(L.chajchas(0.5 if j % 2 == 0 else 0.28, rng), t0 + j * beat / 2 + jit(rng, 4), 0.8, 0.35)

    # efectos de misterio: pututu lejano al entrar en C, subidas de tensión, campanillas
    st['fx'].add(L.pututu(hz('D3'), 3.2, 0.8, rng), 12 * 4 * beat, 0.9, 0.0)
    st['fx'].add(L.riser(3 * beat, 0.5, 400, 5000, rng), 12 * 4 * beat - 3 * beat, 0.8, 0.0)
    st['fx'].add(L.riser(3 * beat, 0.4, 400, 5000, rng), 4 * 4 * beat - 3 * beat, 0.8, 0.0)
    for t_b, nm in [(0.0, 'D6'), (9.0, 'A5'), (22.0, 'F6'), (35.0, 'A5'), (57.0, 'D6'), (77.0, 'E6'), (84.0, 'A5')]:
        st['fx'].add(L.bell(hz(nm), 3.5, 0.55, rng), t_b * beat, 0.7, rng.uniform(-0.6, 0.6))

    # reverberación por grupo -> suma -> bucle perfecto
    wet = dict(quena=(2.8, 0.55), zamp=(3.0, 0.65), char=(2.0, 0.35), perc=(2.2, 0.22), drone=(3.5, 0.4), fx=(4.0, 0.8))
    gains = dict(quena=1.05, zamp=0.95, char=0.9, perc=1.05, drone=0.95, fx=0.8)
    mix = None
    for k, b in st.items():
        rt, w = wet[k]
        r = L.reverb(b.a, rt60=rt, wet=w, seed=sum(map(ord, k)) % 97 + 3) * gains[k]
        if mix is None:
            mix = np.zeros((max(len(r), 0), 2))
        if len(r) > len(mix):
            mix = np.pad(mix, ((0, len(r) - len(mix)), (0, 0)))
        mix[:len(r)] += r
    out = L.fold_loop(mix, int(length * SR))
    out = L.set_rms(out, -20.0, peak_db=-1.5)
    return out


def _transpose(name, semis):
    names = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B']
    m = L.midi(name) + semis
    return f"{names[m % 12]}{m // 12 - 1}"


# =====================================================================
#  B) MÚSICA DE BATALLA / AVENTURA  (108 bpm, 32 compases)
# =====================================================================
def batalla():
    rng = np.random.default_rng(202)
    bpm = 108
    beat = 60 / bpm
    bars = 32
    length = bars * 4 * beat
    st = {k: Buf(length + 6) for k in ('quena', 'zamp', 'char', 'perc', 'bass', 'drone', 'fx')}

    tema = [
        ('D5', 1), ('D5', .5), ('F5', .5), ('A5', 1), ('G5', .5), ('F5', .5), ('E5', .5), ('F5', .5), ('D5', 1), ('A4', 2),
        ('E5', 1), ('E5', .5), ('G5', .5), ('C6', 1), ('A5', .5), ('G5', .5), ('E5', 1), ('G5', 1), ('E5', 1), ('D5', 1),
        ('F5', 1), ('D5', .5), ('F5', .5), ('A5', 1), ('G5', .5), ('F5', .5), ('G5', 1), ('F5', 1), ('D5', 2),
        ('E5', 1), ('E5', .5), ('A5', .5), ('C#6', 1), ('A5', 1), ('G5', .5), ('F5', .5), ('E5', 1), ('A4', 2),
    ]
    riff = {'Dm': ['A4', 'D5', 'F5', 'D5', 'A4', 'D5', 'F5', 'E5'], 'C': ['G4', 'C5', 'E5', 'C5', 'G4', 'C5', 'E5', 'D5'],
            'Bb': ['F4', 'A#4', 'D5', 'A#4', 'F4', 'A#4', 'D5', 'C5'], 'A': ['E4', 'A4', 'C#5', 'A4', 'E4', 'A4', 'C#5', 'B4']}

    def cyc(bar):
        return CYCLE[(bar % 8) // 2]

    # --- quena: tema en los ciclos 2 y 4 (compases 8-15 y 24-31)
    for start in (8, 24):
        play_melody(st['quena'], L.quena, tema, start * 4 * beat, beat, pan=-0.1, gain=1.0, rng=rng, scoop=True, vib_depth=11.0)
    # --- zampoña: ostinato rítmico (ciclo 1) y tema una octava abajo (ciclos 3 y 4)
    for bar in range(0, 8):
        for j, nm in enumerate(riff[cyc(bar)]):
            st['zamp'].add(L.zampona(hz(nm), 0.17, 0.75 if j % 2 == 0 else 0.5, rng=rng, chiff=0.9), bar * 4 * beat + j * beat / 2 + jit(rng, 4), 0.8, 0.45 if j % 2 else 0.1)
    for start in (16, 24):
        sh = [(None if n is None else _transpose(n, -12), b) for n, b in tema]
        play_melody(st['zamp'], L.zampona, sh, start * 4 * beat + (0.0 if start == 24 else 0.0), beat, pan=0.3, gain=0.62 if start == 24 else 0.9, rng=rng)
    # ostinato más suave en el ciclo 2 para dar movimiento
    for bar in range(8, 16):
        for j, nm in enumerate(riff[cyc(bar)]):
            if j % 2 == 0:
                st['zamp'].add(L.zampona(hz(nm), 0.14, 0.38, rng=rng, chiff=0.6), bar * 4 * beat + j * beat / 2 + jit(rng, 4), 0.7, 0.45)

    # --- charango: rasgueo rítmico (ciclos 1, 2, 4) y arpegio (ciclo 3)
    strums = [(0, 1.0), (1, 0.6), (1.5, 0.85), (2, 0.9), (3, 0.6), (3.5, 0.85)]
    for bar in range(0, 32):
        c = CH[cyc(bar)]
        if 16 <= bar < 24:
            for j, idx in enumerate([0, 1, 2, 3, 2, 1, 2, 1]):
                st['char'].add(L.charango(hz(c['arp'][idx]), 1.0, 0.55 if j % 2 == 0 else 0.4, rng), bar * 4 * beat + j * beat / 2 + jit(rng, 4), 0.8, -0.35)
        else:
            for k, (pb, v) in enumerate(strums):
                s = L.strum([hz(x) for x in c['strum']], 0.45, 0.6 * v, up=(k % 2 == 1), rng=rng)
                st['char'].add(s, bar * 4 * beat + pb * beat + jit(rng, 4), 0.85, -0.32)

    # --- bajo y bordón
    for bar in range(0, 32):
        c = CH[cyc(bar)]
        t0 = bar * 4 * beat
        if not (16 <= bar < 24):
            r = hz(c['low'])
            for pb, d, f, v in [(0, 1.0, r, 1.0), (1.5, .5, r, .7), (2, 1.0, r * 1.5, .85), (3.5, .5, r, .7)]:
                st['bass'].add(L.bajo(f, d * beat * 1.1, v), t0 + pb * beat, 0.85, 0.0)
        if bar % 2 == 0:
            st['drone'].add(L.pad(hz(c['root']), 8 * beat, 1.0, rng=rng, cutoff=900), t0, 0.9, 0.0)
            st['drone'].add(L.pad(hz(c['fifth']), 8 * beat, 0.7, rng=rng, cutoff=1100), t0, 0.8, 0.1)

    # --- percusión
    for bar in range(0, 32):
        t0 = bar * 4 * beat
        cyc_no = bar // 8
        thin = (cyc_no == 2)
        for pb, v in ([(0, 1.0)] if thin else [(0, 1.0), (1.5, .6), (2, .9), (3.5, .7)]):
            st['perc'].add(L.bombo(v * 0.85, rng, 0.92), t0 + pb * beat + jit(rng, 6), 1.0, 0.0)
        if not thin:
            for pb, v in [(1, .55), (3, .65)]:
                st['perc'].add(L.caja(v, rng), t0 + pb * beat + jit(rng, 5), 0.9, 0.12)
            for j in range(8):
                st['perc'].add(L.chajchas(0.5 if j % 2 == 0 else 0.3, rng), t0 + j * beat / 2 + jit(rng, 4), 0.85, 0.4)
        # redoble de caja al final de cada bloque de 4 compases
        if bar % 4 == 3:
            for j in range(8):
                st['perc'].add(L.caja(0.25 + 0.55 * j / 7, rng, 0.2), t0 + 3 * beat + j * beat / 8 + jit(rng, 2), 0.9, 0.12)

    # --- efectos: pututu en entradas de sección, subida de tensión antes del clímax
    for bar, nm, g in [(0, 'D3', .8), (16, 'D3', .8), (24, 'A3', .85), (20, 'C3', .6)]:
        st['fx'].add(L.pututu(hz(nm), 1.6, 0.8, rng), bar * 4 * beat, g, 0.0)
    st['fx'].add(L.riser(4 * beat, 0.6, 400, 6000, rng), 24 * 4 * beat - 4 * beat, 0.9, 0.0)
    st['fx'].add(L.riser(4 * beat, 0.5, 400, 6000, rng), 32 * 4 * beat - 4 * beat, 0.8, 0.0)
    for t_b in (16 * 4, 24 * 4):
        st['fx'].add(L.bell(hz('D6'), 3.0, 0.45, rng), t_b * beat + beat, 0.6, 0.3)

    wet = dict(quena=(2.0, 0.4), zamp=(2.0, 0.42), char=(1.6, 0.25), perc=(1.6, 0.18), bass=(1.0, 0.05), drone=(2.5, 0.3), fx=(3.0, 0.6))
    gains = dict(quena=1.05, zamp=0.95, char=0.8, perc=1.0, bass=0.95, drone=0.8, fx=0.8)
    mix = None
    for k, b in st.items():
        rt, w = wet[k]
        r = L.reverb(b.a, rt60=rt, wet=w, seed=sum(map(ord, k)) % 97 + 11) * gains[k]
        if mix is None:
            mix = np.zeros((len(r), 2))
        if len(r) > len(mix):
            mix = np.pad(mix, ((0, len(r) - len(mix)), (0, 0)))
        mix[:len(r)] += r
    out = L.fold_loop(mix, int(length * SR))
    out = L.set_rms(out, -19.0, peak_db=-1.5)
    return out


# =====================================================================
#  C) STINGERS
# =====================================================================
def victoria():
    rng = np.random.default_rng(303)
    bpm = 92
    beat = 60 / bpm
    b = {k: Buf(14.0) for k in ('quena', 'char', 'perc', 'fx', 'drone')}
    mel = [('A4', 1), ('D5', 1), ('F#5', 1), ('A5', 2), ('G5', .5), ('F#5', .5), ('E5', 1), ('F#5', 1), ('D6', 4.5)]
    play_melody(b['quena'], L.quena, mel, 0.55, beat, pan=-0.1, rng=rng, vib_depth=15.0)
    b['fx'].add(L.pututu(hz('D3'), 1.8, 1.0, rng), 0.0, 1.0, 0.0)
    b['fx'].add(L.pututu(hz('A3'), 1.6, 0.8, rng), 3 * beat, 0.8, 0.0)
    # arpegio ascendente de charango en re mayor
    for j, nm in enumerate(['D4', 'A4', 'D5', 'F#5', 'A5', 'D6']):
        b['char'].add(L.charango(hz(nm), 1.6, 0.8, rng), 0.35 + j * 0.11, 0.8, -0.3)
    for j, nm in enumerate(['D4', 'F#4', 'A4', 'D5', 'F#5']):      # rasgueo final de re mayor
        b['char'].add(L.charango(hz(nm), 2.5, 0.9, rng), 8.0 * beat + j * 0.012, 0.8, -0.3)
    # bombo + redoble
    for j in range(10):
        b['perc'].add(L.caja(0.2 + 0.5 * j / 9, rng, 0.2), 4 * beat + j * beat / 6, 0.9, 0.1)
    b['perc'].add(L.bombo(1.0, rng, 0.9), 0.0, 1.0)
    b['perc'].add(L.bombo(1.0, rng, 0.85), 8 * beat, 1.0)
    b['perc'].add(L.bombo(0.8, rng, 0.9), 9 * beat, 1.0)
    for nm, t in [('D5', 8 * beat), ('A5', 8 * beat + 0.15), ('D6', 8 * beat + 0.3), ('F#6', 8 * beat + 0.45)]:
        b['fx'].add(L.bell(hz(nm), 4.0, 0.7, rng), t, 0.7, rng.uniform(-0.5, 0.5))
    for nm in ('D2', 'A2', 'D3', 'F#3'):
        b['drone'].add(L.pad(hz(nm), 4.5, 0.9, attack=0.4, rel=2.5, rng=rng, cutoff=1400), 8 * beat, 0.8, 0.0)
    wet = dict(quena=(2.8, 0.5), char=(2.2, 0.35), perc=(2.0, 0.22), fx=(3.5, 0.45), drone=(3.0, 0.3))
    out = _sum_rev(b, wet, seed=21)
    out = L.fade_out(out[:int(12.5 * SR)], 3.0)
    return L.set_rms(out, -18.0, peak_db=-1.5)


def derrota():
    rng = np.random.default_rng(404)
    bpm = 60
    beat = 60 / bpm
    b = {k: Buf(12.0) for k in ('quena', 'perc', 'fx', 'drone', 'char')}
    mel = [('A5', 1.6), ('G5', .8), ('F5', .8), ('E5', 1.6), ('D5', 3.2)]
    play_melody(b['quena'], L.quena, mel, 0.7, beat, pan=-0.1, rng=rng, vib_depth=18.0, scoop=True)
    b['fx'].add(L.pututu(hz('D2'), 2.8, 1.0, rng, attack=0.5), 0.0, 1.0, 0.0)
    for j in range(7):
        b['perc'].add(L.bombo(0.7 * (0.8 ** j), rng, 0.85 - 0.02 * j), j * 1.0 + jit(rng, 10), 1.0)
    for nm, t in [('D4', 0.0), ('A3', 0.0), ('F4', 0.0)]:
        b['drone'].add(L.pad(hz(nm), 5.5, 0.7, attack=0.8, rel=3.0, rng=rng, cutoff=900), t, 0.8, 0.0)
    for j, nm in enumerate(['D5', 'A4', 'F4', 'D4']):
        b['char'].add(L.charango(hz(nm), 2.2, 0.6, rng), 1.2 + j * 0.45, 0.8, -0.3)
    wet = dict(quena=(3.4, 0.6), perc=(2.8, 0.3), fx=(4.0, 0.5), drone=(3.5, 0.4), char=(3.0, 0.5))
    out = _sum_rev(b, wet, seed=33)
    out = L.fade_out(out[:int(11.0 * SR)], 3.5)
    return L.set_rms(out, -19.0, peak_db=-1.5)


def _sum_rev(stems, wet, seed=1):
    mix = None
    for k, bf in stems.items():
        rt, w = wet[k]
        r = L.reverb(bf.a, rt60=rt, wet=w, seed=seed + len(k))
        if mix is None:
            mix = np.zeros((len(r), 2))
        if len(r) > len(mix):
            mix = np.pad(mix, ((0, len(r) - len(mix)), (0, 0)))
        mix[:len(r)] += r
    return mix
