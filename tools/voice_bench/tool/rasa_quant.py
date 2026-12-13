import sys, numpy as np
sys.stdout.reconfigure(encoding='utf-8')
from onnxruntime.quantization import quantize_dynamic, quantize_static, QuantType, QuantFormat, CalibrationDataReader
from onnxruntime.quantization.shape_inference import quant_pre_process
D = 'E:/NS/MOBILE_APP/voice-models/rasa'
src = f'{D}/model.onnx'
pre = f'{D}/model.pre.onnx'
quant_pre_process(src, pre, skip_symbolic_shape=True)
quantize_dynamic(pre, f'{D}/model.dyn_all.onnx', weight_type=QuantType.QUInt8)
print('dyn_all ok')
quantize_dynamic(pre, f'{D}/model.dyn_mm.onnx', weight_type=QuantType.QInt8, op_types_to_quantize=['MatMul'])
print('dyn_mm ok')
toks = {}
for line in open(f'{D}/tokens.txt', encoding='utf-8'):
    line = line.rstrip('\n')
    if not line: continue
    sym, i = line.rsplit(' ', 1); toks[sym if sym else ' '] = int(i)
cal_texts = [
 ('இன்று நாம் ஒரு புதிய புத்தகத்தைப் படிப்போம், இது ஒரு சிறிய கிராமத்தின் கதை', 18),
 ('ஒவ்வொரு காலையும் இருவரும் வயலுக்குச் சென்று மாலையில் வீடு திரும்பினர்', 18),
 ('ಇಂದು ನಾವು ಹೊಸ ಪುಸ್ತಕವನ್ನು ಓದೋಣ, ಇದು ಒಂದು ಸಣ್ಣ ಹಳ್ಳಿಯ ಕಥೆ', 8),
 ('ಪ್ರತಿದಿನ ಬೆಳಿಗ್ಗೆ ಇಬ್ಬರೂ ಹೊಲಕ್ಕೆ ಹೋಗಿ ಸಂಜೆ ಮನೆಗೆ ಮರಳುತ್ತಿದ್ದರು', 9),
 ('আজ আমরা একটি নতুন বই পড়ব, এটি একটি ছোট গ্রামের গল্প', 2),
 ('ఈ రోజు మనం ఒక కొత్త పుస్తకం చదువుదాం, ఇది ఒక చిన్న గ్రామం కథ', 19),
]
class Reader(CalibrationDataReader):
    def __init__(self):
        feeds = []
        for t, sid in cal_texts:
            x = [toks[c] for c in t if c in toks]; xb = [0]
            for v in x: xb += [v, 0]
            for emo in (0, 3):
                feeds.append({'x': np.array([xb], dtype=np.int64), 'x_length': np.array([len(xb)], dtype=np.int64),
                  'noise_scale': np.array([0.667], dtype=np.float32), 'length_scale': np.array([1.0], dtype=np.float32),
                  'noise_scale_w': np.array([0.8], dtype=np.float32), 'sid': np.array([sid], dtype=np.int64),
                  'emotion_id': np.array([emo], dtype=np.int64)})
        self.it = iter(feeds)
    def get_next(self): return next(self.it, None)
quantize_static(pre, f'{D}/model.static.onnx', Reader(), quant_format=QuantFormat.QDQ,
                op_types_to_quantize=['Conv', 'MatMul'], per_channel=True,
                activation_type=QuantType.QUInt8, weight_type=QuantType.QInt8)
print('static ok')
