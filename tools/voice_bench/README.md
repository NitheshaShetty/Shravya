# Voice trial (2026-12-13)

Can natural Indian voices run on the phone, offline, fast enough to read
aloud? This app measures that on a real phone and records the same
passages with each voice. It is a trial, not part of Shravya.

## Candidates

| Voice | Languages | Licence | Size |
|---|---|---|---|
| AI4Bharat **RASA** (VITS, [model](https://huggingface.co/ai4bharat/vits_rasa_13), [sherpa-onnx export](https://huggingface.co/MatiasLin/sherpa-onnx-vits-rasa-13)) | Assamese, Bengali, Bodo, Dogri, Kannada, Maithili, Malayalam, Marathi, Nepali, Punjabi, Sanskrit, Tamil, Telugu (20 voices; **no Hindi, no English**) | CC BY 4.0 | 123 MB |
| **Kokoro** v1.0 int8 ([sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx/releases/tag/tts-models)) | Hindi (4 voices), English (US, UK) and others | Apache 2.0 | 132 MB with all voices |
| AI4Bharat **Indic-TTS** (FastPitch + HiFi-GAN int8, [EchoBharat export](https://huggingface.co/RaunakSaha/echobharat-models)) | 13 Indian languages and Indian English, one pair per language | MIT | 85 MB per language |

## Results

On the **OnePlus Nord** (Snapdragon 765G), release build. Speed is seconds
of speech made per second of work: 1.0 keeps up with live reading.

| Voice | Speed | Memory | Note |
|---|---|---|---|
| RASA, Tamil and Kannada | 0.72 to 0.80 | about 500 MB | best at 6 to 8 threads; 2 threads 0.73 |
| Kokoro, Hindi | 0.39 to 0.50 | about 790 MB | 8 threads is slower (0.39) |
| Kokoro, English | 0.45 | 630 MB | |
| Indic-TTS | not run on the phone | | on the **PC** (Ryzen 5 3500U) 0.15 to 0.2: the int8 vocoder makes 4 s of speech in 28 s |
| The phone's own voices | many times faster | | the reference |

Start-up: RASA 1.2 s, Kokoro 2.5 s. Speed hardly changes with the number
of threads.

**So on the Nord, no candidate keeps up with live reading as it is.**

### Compressed RASA (second pass, same day)

Compressing (int8) only RASA's **decoder** (the part that makes the sound;
79 convolutions), with **static** scales measured on sample sentences
(`tool/rasa_quant.py`), on the Nord at 6 threads:

| RASA version | Size | Speed on the Nord |
|---|---|---|
| Original (fp32) | 123 MB | 0.80 |
| **Decoder, static int8 (`static_dec`)** | **80 MB** | **2.11** |
| Everything, dynamic int8 (`dyn_all`) | 40 MB | 0.36 |
| Decoder, dynamic int8 (`dyn_dec`) | 88 MB | 0.36 |

- Static int8 on the decoder makes RASA **2.6 times faster: twice as
  fast as speech on the Nord.** Load time falls to 0.9 s.
- Dynamic int8 is **slower** than the original on the phone (and on the
  PC): its convolution kernels are slow. Kokoro's and Indic-TTS's
  published int8 files are dynamic, which explains their speed.
- Static int8 on the **whole** model broke it (speech half as long and
  quieter): the duration predictor and flow must stay fp32.
- Compressing drops the model's metadata (speakers, sample rate,
  emotions), which sherpa-onnx needs; `tool/rasa_meta_time.py` copies it
  back.

### Compressed Kokoro (third pass, same day)

The same method on Kokoro's uncompressed model (`kokoro-multi-lang-v1_0`,
326 MB): static int8 on the decoder's 76 convolutions only
(`tool/kokoro_quant.py`, calibrated on hand-written Hindi and English
IPA). On the Nord, 6 threads:

| Kokoro version | Size | Hindi | English |
|---|---|---|---|
| Published int8 (dynamic) | 132 MB with voices | 0.48 | 0.45 |
| Uncompressed (fp32) | 326 MB | 0.62 to 0.65 | 0.63 |
| **Decoder, static int8** | **181 MB** | **1.53 to 1.57** | **1.45** |

Memory about 850 MB; load 2.4 s. The text part (BERT, 97 matrix
multiplications) stays fp32: compressing it is the next step if more
speed or a smaller file is needed.

## Learned

- sherpa-onnx **2.0 removed espeak-ng**, which Kokoro needs for Hindi. This
  trial uses **1.13.8** (September 2026): it still has espeak and already
  has RASA's `emotion_id` input (passed as `extra: {'emotion_id': n}`).
- RASA: text ending in "." makes a short noise; trailing punctuation is
  stripped. Speaker ids: TAM_F 18, KAN_F 8, KAN_M 9 (the full list is on
  the model card); styles: 0 plain, 3 book, 10 news and others.
- Kokoro speaker ids come from the model's `speaker_names` metadata:
  hf_alpha 31, hf_beta 32, hm_omega 33, hm_psi 34, af_heart 3.
- `flutter_onnxruntime` and sherpa-onnx cannot share one
  `libonnxruntime.so` (sherpa's copy doesn't export `OrtGetApiBase`), so
  Indic-TTS was timed on the PC (`tool/indic_pc.py`, `tool/split_pc.py`).
- `kotlin.incremental=false` is needed here too (E: and C: drives).

## Running it

1. Models (not in git, about 545 MB) in a folder outside the repo:
   `rasa/`, `kokoro/kokoro-int8-multi-lang-v1_0/`, `indic/<lang>/`.
2. `flutter build apk --release --target-platform android-arm64`, install.
3. `adb push <models>/rasa <models>/kokoro /sdcard/Android/data/app.shravya.voice_bench/files/models/`
   (set `MSYS_NO_PATHCONV=1` in Git Bash).
4. Unlock the phone, start the app; it runs everything and writes
   `files/out/` (WAV files, `results.json`, `done.txt`). Put `2,6,8` in
   `files/threads.txt` for a thread-count pass instead.
5. `adb pull /sdcard/Android/data/app.shravya.voice_bench/files/out/.`

Recordings are kept in `recordings/` (not in git).
