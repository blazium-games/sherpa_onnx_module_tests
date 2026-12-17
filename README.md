# sherpa_onnx_module_tests

Autowork test suite for the Blazium `sherpa_onnx` module (`modules/sherpa_onnx`).

## Supported Engine Branches

- `blazium_4.8`

## Test Coverage

| Test Suite | Target Classes | Coverage Highlights |
|---|---|---|
| `tests/test_sherpa_onnx_singleton.gd` | `SherpaOnnx`, `SherpaOnnxExportPlugin` | ClassDB registration, singleton API surface, `Provider` & all 13 `ModelType` enums, `sherpa_onnx/*` project settings defaults, invalid/missing library error paths, `validate_runtime()` diagnostics, `validate_model_files()` across TTS/ASR/VAD model families |
| `tests/test_sherpa_onnx_audio_utils.gd` | `SherpaOnnx` | Pure-C++ PCM helpers: `pcm_to_audio_stream_wav()` clamping & validation, `audio_stream_wav_to_pcm()` 16-bit/8-bit mono & stereo decoding, `audio_frames_to_mono_pcm()`, `resample_pcm()` downsampling/upsampling/interpolation |
| `tests/test_sherpa_onnx_tts.gd` | `SherpaOnnxTTS` | Node API surface, all 8 TTS signals, static `split_into_chunks()` & `get_optimal_thread_count()`, property defaults & clamping, unloaded defaults and invalid model path error handling |
| `tests/test_sherpa_onnx_asr_and_vad.gd` | `SherpaOnnxASR`, `SherpaOnnxVAD` | Offline/online ASR API & signals, VAD RefCounted API, property defaults & clamping, unloaded defaults and invalid model/stream error paths |
| `tests/test_sherpa_onnx_live.gd` | `SherpaOnnx`, `SherpaOnnxTTS`, `SherpaOnnxASR`, `SherpaOnnxVAD` | Env-var gated (`SHERPA_ONNX_LIB`, `SHERPA_TTS_MODEL`, `SHERPA_ASR_MODEL`, `SHERPA_VAD_MODEL`) live runtime load, TTS synthesis/streaming, ASR transcription, and VAD streaming (marked `pending` when env vars are unset) |

## Running Locally

```bash
blazium --headless --path . -s run_tests.gd
```

With JUnit output:

```bash
blazium --headless --path . -s run_tests.gd --aw-junit=results/junit.xml
```

### Enabling Live Runtime / Model Tests

Set `SHERPA_ONNX_LIB` (directory or shared library path) and any combination of `SHERPA_TTS_MODEL`, `SHERPA_ASR_MODEL`, and `SHERPA_VAD_MODEL`:

```bash
SHERPA_ONNX_LIB=/path/to/sherpa/bin SHERPA_VAD_MODEL=/path/to/silero_vad.onnx blazium --headless --path . -s run_tests.gd
```
