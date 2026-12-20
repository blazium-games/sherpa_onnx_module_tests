# sherpa_onnx_module_tests

<p align="center"><img src=".github/readme/card.png" width="100%" alt="Sherpa-ONNX speech module tests for Blazium Engine"></p>

**Sherpa-ONNX speech:** Offline speech recognition, text to speech and voice activity detection with sherpa-onnx models.

Main classes: `SherpaOnnx`, `SherpaOnnxASR`, `SherpaOnnxTTS`, `SherpaOnnxVAD`.

## Watch it run

<a href="https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-sherpa-onnx-walkthrough.mp4"><img src=".github/readme/results.png" width="100%" alt="The Sherpa-ONNX speech tests running on Blazium 0.9.83"></a>

Recorded on 2026-12-19 with the released Blazium 0.9.83 editor for Windows (Godot 4.8 line): **23 tests, 306 checks, none failing.** [Watch the walkthrough](https://github.com/blazium-games/blazium-assets/blob/main/Marketing/Videos/modules/module-sherpa-onnx-walkthrough.mp4) (27 s). It shows the test files, the code of one test and the real run, with nothing typed by hand.

Run the same tests yourself from this folder. The [Blazium CLI](https://blazium.app/download/cli) downloads the exact editor version and gives you its path, so you test on the same build as the recording:

```bash
blazium-cli install 0.9.83
"$(blazium-cli editors path 0.9.83)" --headless --path . -s run_tests.gd
```

In PowerShell:

```powershell
blazium-cli install 0.9.83
& (blazium-cli editors path 0.9.83) --headless --path . -s run_tests.gd
```

To try another build, install it by version number (`blazium-cli install <version>`) and pass that number to `editors path`. `blazium-cli editors` lists what you have installed.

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
