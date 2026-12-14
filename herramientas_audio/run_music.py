import sys, time, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.io import wavfile
import compose_music as M
out_dir = sys.argv[1]
os.makedirs(out_dir, exist_ok=True)
for name, fn in [('musica_exploracion', M.exploracion), ('musica_batalla', M.batalla), ('stinger_victoria', M.victoria), ('stinger_derrota', M.derrota)]:
    t = time.time()
    y = fn()
    wavfile.write(os.path.join(out_dir, name + '.wav'), 44100, (np.clip(y, -1, 1) * 32767).astype(np.int16))
    print(name, f"{len(y)/44100:.1f}s", f"peak={np.max(np.abs(y)):.2f}", f"took {time.time()-t:.1f}s", flush=True)
