"""Makes Shravya's voice pack files (ST-29 plan 3.2) from the trial's models.

    python make_packs.py <voice-models folder> <output folder>

<voice-models> holds what the trial downloaded and made:
  rasa/model.static_dec.onnx, rasa/tokens.txt        (tool/rasa_quant.py)
  kokoro/kokoro-multi-lang-v1_0/model.static_dec_tail.onnx, voices.bin,
  tokens.txt, lexicon-us-en.txt                   (tool/kokoro_quant_tail.py)

Output: <out>/rasa-1/ and <out>/kokoro-hi-1/, and the catalog entries
(file names, sizes, SHA-256) printed as Dart for lib/src/natural/catalog.dart.
"""
import hashlib, os, shutil, sys
import numpy as np
import onnx

sys.stdout.reconfigure(encoding='utf-8')
SRC, OUT = sys.argv[1], sys.argv[2]

# Kokoro v1.0 speaker ids of the Hindi voices, in the pack's order.
HINDI = ['hf_alpha', 'hf_beta', 'hm_omega', 'hm_psi']


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for block in iter(lambda: f.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def rasa():
    d = os.path.join(OUT, 'rasa-1')
    os.makedirs(d, exist_ok=True)
    shutil.copyfile(os.path.join(SRC, 'rasa', 'model.static_dec.onnx'), os.path.join(d, 'model.onnx'))
    shutil.copyfile(os.path.join(SRC, 'rasa', 'tokens.txt'), os.path.join(d, 'tokens.txt'))
    return d


def kokoro():
    k = os.path.join(SRC, 'kokoro', 'kokoro-multi-lang-v1_0')
    d = os.path.join(OUT, 'kokoro-hi-1')
    os.makedirs(d, exist_ok=True)
    m = onnx.load(os.path.join(k, 'model.static_dec_tail.onnx'))
    # The original's metadata (quantizing may drop it).
    meta = {p.key: p.value for p in onnx.load(os.path.join(k, 'model.onnx'), load_external_data=False).metadata_props}
    names = meta['speaker_names'].split(',')
    ids = [names.index(n) for n in HINDI]
    n_all = int(meta['n_speakers'])
    voices = np.fromfile(os.path.join(k, 'voices.bin'), dtype=np.float32).reshape(n_all, 510, 256)
    voices[ids].astype(np.float32).tofile(os.path.join(d, 'voices.bin'))
    meta.update({
        'n_speakers': str(len(HINDI)),
        'speaker_names': ','.join(HINDI),
        'id2speaker': ','.join(f'{i}->{n}' for i, n in enumerate(HINDI)),
        'speaker2id': ','.join(f'{n}->{i}' for i, n in enumerate(HINDI)),
        'voice': 'hi',
        'comment': 'Kokoro v1.0 (Apache 2.0), Hindi voices only; decoder static int8 for Shravya (ST-29).',
    })
    del m.metadata_props[:]
    for key, val in meta.items():
        p = m.metadata_props.add(); p.key = key; p.value = val
    onnx.save(m, os.path.join(d, 'model.onnx'))
    shutil.copyfile(os.path.join(k, 'tokens.txt'), os.path.join(d, 'tokens.txt'))
    shutil.copyfile(os.path.join(k, 'lexicon-us-en.txt'), os.path.join(d, 'lexicon-en.txt'))
    return d


for d in (rasa(), kokoro()):
    pack = os.path.basename(d)
    print(f'// {pack}')
    total = 0
    for name in sorted(os.listdir(d)):
        path = os.path.join(d, name)
        size = os.path.getsize(path)
        total += size
        print(f"PackFile('{name}', {size}, '{sha256(path)}'),")
    print(f'// total {total / 1e6:.1f} MB')
