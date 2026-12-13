import sys, time, numpy as np, onnx, onnxruntime as ort
sys.stdout.reconfigure(encoding='utf-8')
from onnxruntime.quantization import quantize_static, QuantType, QuantFormat, CalibrationDataReader
exec(open('kokoro_quant.py',encoding='utf-8').read().split("if '--skip'")[0])
a2 = [l.strip() for l in open('E:/NS/MOBILE_APP/voice-trial/a2/a2_sounds.txt',encoding='utf-8') if l.strip()]
calib = [feed(s, sid) for s in a2[1:] for sid in (31,32,33,34)] + feeds
test = [feed(a2[0]+' '+a2[3], 31), feed(a2[4], 33)]  # varied, partly unseen
m = onnx.load(pre)
dec = [n.name for n in m.graph.node if n.name.startswith('/decoder/') and n.op_type in ('Conv','ConvTranspose')]
tail = ['/decoder/generator/conv_post/Conv','/decoder/generator/ConvTranspose','/decoder/generator/ConvTranspose_1']
stage2 = dec[dec.index('/decoder/generator/ups.1/ConvTranspose'):]
noise = [n for n in dec if 'noise_' in n]
variants = {
  'A_tail_fp32': [n for n in dec if n not in tail],
  'B_tail_noise_fp32': [n for n in dec if n not in tail and n not in noise],
  'C_stage2_fp32': [n for n in dec if n not in stage2],
}
ref = ort.InferenceSession(src, providers=['CPUExecutionProvider'])
refs = [ref.run(None, f)[0].reshape(-1) for f in test]
def score(path):
    s = ort.InferenceSession(path, providers=['CPUExecutionProvider'])
    out=[]; tt=0; sec=0
    for f, r in zip(test, refs):
        s.run(None, f); t=time.time(); a=s.run(None,f)[0].reshape(-1); tt+=time.time()-t; sec+=len(a)/24000
        n=min(len(a),len(r)); snr=10*np.log10((r[:n]**2).sum()/(((a[:n]-r[:n])**2).sum()+1e-12)); out.append(snr)
    return sec/tt, out
sp, snr = score(src); print(f'fp32           x{sp:.2f}')
sp, snr = score(dst); print(f'old static_dec x{sp:.2f} SNR {np.round(snr,1)}')
for name, nodes in variants.items():
    out = f'{D}/model.{name}.onnx'
    class R(CalibrationDataReader):
        def __init__(s): s.it = iter(calib)
        def get_next(s): return next(s.it, None)
    quantize_static(pre, out, R(), quant_format=QuantFormat.QDQ, op_types_to_quantize=['Conv','ConvTranspose'],
                    nodes_to_quantize=nodes, per_channel=True, activation_type=QuantType.QUInt8, weight_type=QuantType.QInt8)
    sp, snr = score(out); print(f'{name:18s} ({len(nodes)} q) x{sp:.2f} SNR {np.round(snr,1)}', flush=True)
