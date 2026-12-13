"""espeak-ng's Hindi sounds for each word in a file (one per line).

    python espeak_hi.py words.txt > reference.txt

Needs `pip install --user espeakng-loader` (espeak-ng, GPL: a development
reference only, never in the app)."""
import sys, ctypes, espeakng_loader as e
sys.stdout.reconfigure(encoding='utf-8')
lib = ctypes.cdll.LoadLibrary(e.get_library_path())
lib.espeak_Initialize.argtypes = [ctypes.c_int, ctypes.c_int, ctypes.c_char_p, ctypes.c_int]
assert lib.espeak_Initialize(2, 0, e.get_data_path().encode(), 0) > 0
assert lib.espeak_SetVoiceByName(b'hi') == 0
lib.espeak_TextToPhonemes.restype = ctypes.c_char_p
lib.espeak_TextToPhonemes.argtypes = [ctypes.POINTER(ctypes.c_char_p), ctypes.c_int, ctypes.c_int]
def ipa(text):
    buf = ctypes.c_char_p(text.encode('utf-8'))
    p = ctypes.pointer(buf); out = []
    while p.contents.value:
        r = lib.espeak_TextToPhonemes(p, 1, 0x02)
        if r: out.append(r.decode('utf-8').strip())
    return ' '.join(out)
for w in open(sys.argv[1], encoding='utf-8').read().split():
    print(w, ipa(w))
