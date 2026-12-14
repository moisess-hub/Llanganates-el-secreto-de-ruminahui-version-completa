import sys, os, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.io import wavfile
import lib_synth as L
import make_sfx as S
out = sys.argv[1]
def save(path, y, peak_db=None):
    y = np.asarray(y, float)
    if peak_db is not None:
        y = y * (10 ** (peak_db / 20) / np.max(np.abs(y)))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    wavfile.write(path, 44100, (np.clip(y, -1, 1) * 32767).astype(np.int16))
t0 = time.time()
for base, fn, seeds, peak in S.catalogo():
    for i, s in enumerate(seeds):
        name = base if len(seeds) == 1 else f"{base}_{i+1}"
        y = fn(s)
        save(os.path.join(out, name + '.wav'), y, peak)
        print(f"{name:42s} {len(y)/44100:5.2f}s  {'estéreo' if np.ndim(y)==2 else 'mono'}")
amb = S.ambiente_naturaleza(40.0)
amb = L.set_rms(amb, -27.0, peak_db=-6.0)
save(os.path.join(out, 'ambiente/ambiente_naturaleza.wav'), amb)
print('ambiente_naturaleza', len(amb)/44100, 's', f"rms={20*np.log10(np.sqrt(np.mean(amb**2))):.1f}dBFS", f"took {time.time()-t0:.1f}s")
