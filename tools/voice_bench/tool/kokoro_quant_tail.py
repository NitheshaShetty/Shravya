"""Compresses Kokoro's decoder for Shravya (ST-29), without the hiss.

    python kokoro_quant_tail.py <kokoro-multi-lang-v1_0 folder> <hindi sounds file>

Static int8 (per channel) on the decoder's convolutions, except its last
three: `conv_post` and the two inverse-STFT `ConvTranspose`. Compressing
those made a hiss the user heard (2026-12-13); kept fp32, the hiss is
gone and the Nord still makes Hindi faster than it plays.

The sounds file has one sentence of Kokoro sound symbols per line (made
by Shravya's Hindi rules); each is used with the 4 Hindi voices to
calibrate. Writes model.static_dec_tail.onnx with the original metadata.
"""
import sys
import numpy as np
import onnx
from onnxruntime.quantization import (CalibrationDataReader, QuantFormat,
                                      QuantType, quantize_static)
from onnxruntime.quantization.shape_inference import quant_pre_process

sys.stdout.reconfigure(encoding='utf-8')
D, SOUNDS = sys.argv[1], sys.argv[2]
src, pre, dst = f'{D}/model.onnx', f'{D}/model.pre.onnx', f'{D}/model.static_dec_tail.onnx'
TAIL = {'/decoder/generator/conv_post/Conv',
        '/decoder/generator/ConvTranspose',
        '/decoder/generator/ConvTranspose_1'}
HINDI = (31, 32, 33, 34)  # hf_alpha, hf_beta, hm_omega, hm_psi

vocab = {}
for line in open(f'{D}/tokens.txt', encoding='utf-8'):
    line = line.rstrip('\n')
    if line:
        sym, i = line.rsplit(' ', 1)
        vocab[sym if sym else ' '] = int(i)
n_all = int({p.key: p.value for p in onnx.load(src, load_external_data=False).metadata_props}['n_speakers'])
voices = np.fromfile(f'{D}/voices.bin', dtype=np.float32).reshape(n_all, 510, 256)


def feed(text, sid):
    ids = [vocab[c] for c in text if c in vocab][:510 - 2]
    return {'tokens': np.array([[0] + ids + [0]], dtype=np.int64),
            'style': voices[sid][len(ids)].reshape(1, 256).copy(),
            'speed': np.array([1.0], dtype=np.float32)}


sentences = [l.strip() for l in open(SOUNDS, encoding='utf-8') if l.strip()]
calib = [feed(s, sid) for s in sentences for sid in HINDI]

quant_pre_process(src, pre, skip_symbolic_shape=True)
m = onnx.load(pre)
nodes = [n.name for n in m.graph.node
         if n.name.startswith('/decoder/') and n.op_type in ('Conv', 'ConvTranspose')
         and n.name not in TAIL]
print('compressed', len(nodes), 'decoder layers; kept', len(TAIL))


class Reader(CalibrationDataReader):
    def __init__(self):
        self.it = iter(calib)

    def get_next(self):
        return next(self.it, None)


quantize_static(pre, dst, Reader(), quant_format=QuantFormat.QDQ,
                op_types_to_quantize=['Conv', 'ConvTranspose'], nodes_to_quantize=nodes,
                per_channel=True, activation_type=QuantType.QUInt8, weight_type=QuantType.QInt8)
# Quantizing drops the metadata sherpa-onnx needs.
meta = {p.key: p.value for p in onnx.load(src, load_external_data=False).metadata_props}
q = onnx.load(dst)
del q.metadata_props[:]
for k, v in meta.items():
    p = q.metadata_props.add(); p.key = k; p.value = v
onnx.save(q, dst)
print('saved', dst)
