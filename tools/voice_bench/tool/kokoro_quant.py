import sys, time, wave, numpy as np, onnx, onnxruntime as ort
sys.stdout.reconfigure(encoding='utf-8')
from onnxruntime.quantization import quantize_static, QuantType, QuantFormat, CalibrationDataReader
from onnxruntime.quantization.shape_inference import quant_pre_process
D = 'E:/NS/MOBILE_APP/voice-models/kokoro/kokoro-multi-lang-v1_0'
src, pre, dst = f'{D}/model.onnx', f'{D}/model.pre.onnx', f'{D}/model.static_dec.onnx'
vocab = {}
for line in open(f'{D}/tokens.txt', encoding='utf-8'):
    line = line.rstrip('\n')
    if not line: continue
    sym, i = line.rsplit(' ', 1); vocab[sym if sym else ' '] = int(i)
voices = np.fromfile(f'{D}/voices.bin', dtype=np.float32).reshape(54, 510, 256)
# Rough IPA, written by hand, only to give the calibration realistic input.
ipa = [
 ('nəmˈʌsteː. ˈaːdʒ ɦəm ˈeːk nˈəiː kɪtˈaːb pəɽˈʰẽːgeː.', 31),
 ('jɦ kəɦˈaːniː ˈeːk tʃʰˈoːteː seː gˈãːʋ kiː ɦɛː, dʒəɦˈãː ˈeːk bˈuːɽʰaː kɪsˈaːn ˈəpneː bˈeːteː keː saːtʰ rəɦtˈaː tʰˈaː.', 33),
 ('ɦər sʊbˈɦ ʋeː dˈoːnoː kʰˈeːt pər dʒˈaːteː tʰeː ˈɔːr ʃˈaːm koː gʰər lɔːtˈteː tʰeː.', 32),
 ('ɡʊd mˈɔːɹnɪŋ. tədˈeɪ wiː wɪl ɹˈiːd ə nˈuː bˈʊk.', 3),
 ('ðɪs stˈɔːɹi ɪz əbˌaʊt ə smˈɔːl vˈɪlɪdʒ, wˌɛɹ ən ˈoʊld fˈɑːɹmɚ lˈɪvd wɪð hɪz sˈʌn.', 3),
 ('tʃˈæptɚ θɹˈiː bɪɡˈɪnz ɑːn pˈeɪdʒ fˈɔːɹti tˈuː.', 34),
]
def feed(text, sid):
    ids = [vocab[c] for c in text if c in vocab][:510 - 2]
    toks = [0] + ids + [0]
    return {'tokens': np.array([toks], dtype=np.int64),
            'style': voices[sid][len(ids)].reshape(1, 256).copy(),
            'speed': np.array([1.0], dtype=np.float32)}
feeds = [feed(t, s) for t, s in ipa]
if '--skip' not in sys.argv:
    quant_pre_process(src, pre, skip_symbolic_shape=True)
    m = onnx.load(pre)
    dec = [n.name for n in m.graph.node if n.name.startswith('/decoder/') and n.op_type in ('Conv', 'ConvTranspose')]
    print('decoder convs', len(dec))
    class R(CalibrationDataReader):
        def __init__(s): s.it = iter(feeds)
        def get_next(s): return next(s.it, None)
    quantize_static(pre, dst, R(), quant_format=QuantFormat.QDQ, op_types_to_quantize=['Conv', 'ConvTranspose'],
                    nodes_to_quantize=dec, per_channel=True, activation_type=QuantType.QUInt8, weight_type=QuantType.QInt8)
    meta = {p.key: p.value for p in onnx.load(src, load_external_data=False).metadata_props}
    q = onnx.load(dst)
    del q.metadata_props[:]
    for k, v in meta.items():
        p = q.metadata_props.add(); p.key = k; p.value = v
    onnx.save(q, dst)
    print('saved with metadata')
for name in ['model.onnx', 'model.static_dec.onnx', '../kokoro-int8-multi-lang-v1_0/model.int8.onnx']:
    s = ort.InferenceSession(f'{D}/{name}', providers=['CPUExecutionProvider'])
    s.run(None, feeds[1])
    t = time.time(); a = s.run(None, feeds[1])[0].reshape(-1); dt = time.time() - t
    sec = len(a) / 24000
    print(f'{name:45s} {dt:5.2f}s for {sec:.1f}s  x{sec/dt:.2f}  rms {np.sqrt((a**2).mean()):.3f}')
    pcm = (np.clip(a, -1, 1) * 32767).astype('<i2')
    with wave.open('kokoro_pc_' + name.split('/')[-1].replace('.onnx', '') + '.wav', 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(24000); w.writeframes(pcm.tobytes())
