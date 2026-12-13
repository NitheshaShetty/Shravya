import sys, time, wave, numpy as np, onnx, onnxruntime as ort
sys.stdout.reconfigure(encoding='utf-8')
D = 'E:/NS/MOBILE_APP/voice-models/rasa'
meta = {p.key: p.value for p in onnx.load(f'{D}/model.onnx').metadata_props}
print('original metadata keys:', sorted(meta))
for v in ['dyn_all', 'dyn_mm', 'static', 'static_dec', 'dyn_dec']:
    m = onnx.load(f'{D}/model.{v}.onnx')
    have = {p.key for p in m.metadata_props}
    if have != set(meta):
        del m.metadata_props[:]
        for k, val in meta.items():
            p = m.metadata_props.add(); p.key = k; p.value = val
        onnx.save(m, f'{D}/model.{v}.onnx')
        print(v, 'metadata restored')
toks = {}
for line in open(f'{D}/tokens.txt', encoding='utf-8'):
    line = line.rstrip('\n')
    if not line: continue
    sym, i = line.rsplit(' ', 1); toks[sym if sym else ' '] = int(i)
ta = 'இன்று நாம் ஒரு புதிய புத்தகத்தைப் படிப்போம், இது ஒரு சிறிய கிராமத்தின் கதை'
x = [toks[c] for c in ta if c in toks]; xb = [0]
for v in x: xb += [v, 0]
def feeds(seed):
    return {'x': np.array([xb], dtype=np.int64), 'x_length': np.array([len(xb)], dtype=np.int64),
            'noise_scale': np.array([0.667], dtype=np.float32), 'length_scale': np.array([1.0], dtype=np.float32),
            'noise_scale_w': np.array([0.8], dtype=np.float32), 'sid': np.array([18], dtype=np.int64),
            'emotion_id': np.array([0], dtype=np.int64)}
for v in ['model', 'model.static_dec', 'model.dyn_dec']:
    s = ort.InferenceSession(f'{D}/{v}.onnx', providers=['CPUExecutionProvider'])
    s.run(None, feeds(0))
    t = time.time(); a = s.run(None, feeds(0))[0].reshape(-1); dt = time.time() - t
    sec = len(a) / 22050
    print(f'{v:15s} {dt:5.2f}s for {sec:.1f}s audio  x{sec/dt:.2f}  rms {np.sqrt((a**2).mean()):.3f}  peak {np.abs(a).max():.2f}')
    pcm = (np.clip(a, -1, 1) * 32767).astype('<i2')
    with wave.open(f'rasa_pc_{v}.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(22050); w.writeframes(pcm.tobytes())
