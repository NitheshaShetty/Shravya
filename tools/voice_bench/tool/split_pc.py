import sys, json, time, wave, os, numpy as np, onnxruntime as ort
sys.stdout.reconfigure(encoding='utf-8')
M = sys.argv[1]
print('cpu threads', os.cpu_count())
table = json.load(open(f'{M}/indic/hi/fastpitch-hi.tokens.json', encoding='utf-8'))
first = {}
for i, s in enumerate(table): first.setdefault(s, i)
text = 'आज हम एक नई किताब पढ़ेंगे। यह कहानी एक छोटे से गाँव की है।'.replace('।', '.')
ids = [first[c] for c in text if c in first]
fp = ort.InferenceSession(f'{M}/indic/hi/fastpitch-hi.int8.onnx', providers=['CPUExecutionProvider'])
hg = ort.InferenceSession(f'{M}/indic/hi/hifigan-hi.int8.onnx', providers=['CPUExecutionProvider'])
t = time.time(); mel = fp.run(None, {'text': np.array([ids], dtype=np.int64)})[0]; t1 = time.time() - t
t = time.time(); audio = hg.run(None, {'mel': mel})[0].reshape(-1); t2 = time.time() - t
print(f'indic hi: fastpitch {t1:.2f}s, hifigan {t2:.2f}s, audio {len(audio)/22050:.1f}s')
print('hifigan ops:', sorted({n.op_type for n in __import__('onnx').load(f"{M}/indic/hi/hifigan-hi.int8.onnx").graph.node}) if False else '')
# RASA, raw ORT, Tamil female (18), style ALEXA (0)
toks = {}
for line in open(f'{M}/rasa/tokens.txt', encoding='utf-8'):
    line = line.rstrip('\n')
    if not line: continue
    sym, i = line.rsplit(' ', 1); toks[sym if sym else ' '] = int(i)
ta = 'இன்று நாம் ஒரு புதிய புத்தகத்தைப் படிப்போம், இது ஒரு சிறிய கிராமத்தின் கதை'
x = [toks[c] for c in ta if c in toks]
blank = 0; xb = [blank]
for v in x: xb += [v, blank]
rs = ort.InferenceSession(f'{M}/rasa/model.onnx', providers=['CPUExecutionProvider'])
print('rasa inputs', [(i.name, i.type) for i in rs.get_inputs()])
feeds = {'x': np.array([xb], dtype=np.int64), 'x_length': np.array([len(xb)], dtype=np.int64),
         'noise_scale': np.array([0.667], dtype=np.float32), 'length_scale': np.array([1.0], dtype=np.float32),
         'noise_scale_w': np.array([0.8], dtype=np.float32), 'sid': np.array([18], dtype=np.int64),
         'emotion_id': np.array([0], dtype=np.int64)}
feeds = {k: v for k, v in feeds.items() if k in {i.name for i in rs.get_inputs()}}
t = time.time(); a = rs.run(None, feeds)[0].reshape(-1); t3 = time.time() - t
print(f'rasa ta: {t3:.2f}s for {len(a)/22050:.1f}s audio (x{len(a)/22050/t3:.1f} real time), rms {np.sqrt((a**2).mean()):.3f}')
pcm = (np.clip(a, -1, 1) * 32767).astype('<i2')
with wave.open('rasa_ta.wav', 'wb') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(22050); w.writeframes(pcm.tobytes())
