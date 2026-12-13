import sys, json, time, wave, numpy as np, onnxruntime as ort
sys.stdout.reconfigure(encoding='utf-8')
M = sys.argv[1]; OUT = sys.argv[2]
texts = {
 'hi': 'नमस्ते। आज हम एक नई किताब पढ़ेंगे। यह कहानी एक छोटे से गाँव की है, जहाँ एक बूढ़ा किसान अपने बेटे के साथ रहता था।',
 'ta': 'வணக்கம். இன்று நாம் ஒரு புதிய புத்தகத்தைப் படிப்போம். இது ஒரு சிறிய கிராமத்தின் கதை.',
 'en': 'Good morning. Today we will read a new book. This story is about a small village, where an old farmer lived with his son.',
}
def tok(table, text, blank):
    text = text.replace('।', '.')
    first = {}
    for i, s in enumerate(table):
        first.setdefault(s, i)
    syms = sorted([s for s in first if not s.startswith('<')], key=len, reverse=True)
    ids, i, skipped = [], 0, set()
    while i < len(text):
        for s in syms:
            if text.startswith(s, i):
                ids.append(first[s]); i += len(s); break
        else:
            skipped.add(text[i]); i += 1
    if blank:
        b = first['<BLNK>']; out = [b]
        for x in ids: out += [x, b]
        ids = out
    return ids, skipped
for l, text in texts.items():
    table = json.load(open(f'{M}/indic/{l}/fastpitch-{l}.tokens.json', encoding='utf-8'))
    fp = ort.InferenceSession(f'{M}/indic/{l}/fastpitch-{l}.int8.onnx', providers=['CPUExecutionProvider'])
    hg = ort.InferenceSession(f'{M}/indic/{l}/hifigan-{l}.int8.onnx', providers=['CPUExecutionProvider'])
    if l == 'hi':
        print('fastpitch inputs', [(i.name, i.shape) for i in fp.get_inputs()], 'outputs', [o.name for o in fp.get_outputs()])
        print('hifigan inputs', [(i.name, i.shape) for i in hg.get_inputs()])
    for blank in (False, True):
        ids, skipped = tok(table, text, blank)
        t = time.time()
        mel = fp.run(None, {fp.get_inputs()[0].name: np.array([ids], dtype=np.int64)})[0]
        audio = hg.run(None, {hg.get_inputs()[0].name: mel})[0].reshape(-1)
        dt = time.time() - t
        sec = len(audio) / 22050
        print(f'{l} blank={blank}: {len(ids)} ids, skipped={skipped}, audio {sec:.1f}s, rms {np.sqrt((audio**2).mean()):.3f}, made in {dt:.2f}s (x{sec/dt:.0f} real time on PC)')
        pcm = (np.clip(audio, -1, 1) * 32767).astype('<i2')
        with wave.open(f'{OUT}/indic_{l}_blank{int(blank)}.wav', 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(22050); w.writeframes(pcm.tobytes())
