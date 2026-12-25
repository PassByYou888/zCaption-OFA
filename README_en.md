# zCaption-OFA

**Local image-to-sentence captioning for Pascal: photo in, one Chinese sentence out — no OCR, no chat LLM, no cloud call. Single-backend OFA-CN.**

zCaption-OFA turns an ordinary photograph into one Chinese sentence. Give it a picture of a person walking dogs in a park and it answers `带着狗狗去旅行` — produced instantly by a pure caption model, not OCR and not an LLM chat reply.

This repository was split out of the multi-engine zCaption-LF repository following the "one upstream engine, one standalone project" rule: it contains only the Chinese OFA-CN caption models (ofa-cn-base / ofa-cn-large) behind the same LingoFuse protocol (App `Caption`, endpoint `ipc:caption`) and the same six Pascal client units, plus nine real, screenshot-verified Lazarus/FPC demos (one console tool and eight LCL windows, every window defined by a paired `.lfm` design file). The original zCaption-LF repository is untouched.

## Technical positioning

- **Task**: single-image captioning (image → one sentence of semantic text); this repository ships only the OFA backend (single task `caption`: Chinese phrase, beam 8 / no-repeat-3-gram defaults).
- **Models**: OFA-CN caption base (~160M params, caption_cn_base.pt) and large (~443M params, caption_cn_large.pt), Apache-2.0 licence; `caption` only, Chinese output; inference runs the upstream OFA modelling code from `${CAPTION_LAB_ROOT}/repos/OFA` through the built-in inference-only fairseq compatibility layer `src/captionlf/workers/_ofa_compat.py`, so no real fairseq install is needed.
- **Not OCR, not an LLM chat endpoint**: the sentence is produced directly by a pure caption model, typically a few seconds per image on CPU.
- **Runtime**: The dedicated OFA-CN environment `envs/ofa` (Python 3.11 + PyTorch CPU), pinned in `requirements/worker-ofa-py311.txt`, adapter `src/captionlf/workers/ofa.py`; it also needs the upstream OFA source (`OFA-Sys/OFA`, verified commit `a36b91ce86ff105ac8d9e513aa88f42b85e33479`) at `${CAPTION_LAB_ROOT}/repos/OFA` (not bundled here).
- **Pascal side**: FPC 3.2.2-compatible client units plus nine Lazarus/FPC demos (one console CLI and eight LCL windows, each window defined by a paired `.lfm` design file and `.pas` code).
- **Weights stay out of Git**: `download_models.py` fetches and SHA-256-verifies every file from the dedicated ModelScope repositories.
- **Relation to zCaption-LF**: same protocol (App `Caption`, `ipc:caption`, `caption.*`) and identical client units; one upstream engine per repository. Only one family service can run at a time on `ipc:caption`.

## What this release was verified to do

All numbers come from real runs on a single Windows x64 CPU machine (Python 3.11 worker, PyTorch CPU wheels); logs and JSON results are archived under `source-data/demo/`.

- `pmmake demos\pascal\pmmake.pms --build --mode=Release`: all 9 Lazarus/FPC projects built and linked (`builds=9 buildfailed=0`).
- Full Pascal demo suite (`scripts\run_caption_demos.ps1`, `--auto`): 9/9 demo programs passed, 22/22 assertions passed (`all_pass=true`); result JSON, run logs and screenshots are stored in the repository.
- Console CLI (1820_OFA_CLI): model `ofa-cn-base`, task `caption`, caption `带着狗狗去旅行`, inference 5.49 s.
- Window Studio: passed (ofa-cn-base / caption, 1/1 assertions passed, first caption `带着狗狗去旅行`, 6.14 s, whole window 27 s).
- Window AlbumLab: passed (ofa-cn-base / caption, 2/2 assertions passed, first caption `带着狗狗去旅行`, 5.46 s, whole window 22 s).
- Window Batch: passed (ofa-cn-base / caption, 2/2 assertions passed, first caption `带着狗狗去旅行`, 5.26 s, whole window 22 s).
- Window Compare: passed (ofa-cn-base / caption, 2/2 assertions passed, first caption `带着狗狗去旅行`, 5.70 s, whole window 76 s).
- Window Gallery: passed (ofa-cn-base / caption, 1/1 assertions passed, first caption `带着狗狗去旅行`, 5.30 s, whole window 16 s).
- Window Diag: passed (ofa-cn-base / caption, 9/9 assertions passed, first caption `带着狗狗去旅行`, 5.09 s, whole window 15 s).
- Window WordBoard: passed (ofa-cn-base / caption, 2/2 assertions passed, first caption `带着狗狗去旅行`, 5.12 s, whole window 21 s).
- Window FastSnap: passed (ofa-cn-base / caption, 2/2 assertions passed, first caption `带着狗狗去旅行`, 5.19 s, whole window 22 s).
- GPU execution was not verified in this release; the worker config accepts `device: cuda` / `dtype: float16`, but the claim is CPU only.

## Download and check models

Models live outside the Git repository at `${CAPTION_LAB_ROOT}/models/<model-directory>`; `download_models.py` uses only the Python standard library.

```powershell
$env:CAPTION_LAB_ROOT = (Join-Path (Get-Location) 'data')   # any data root you like
python download_models.py                    # download all files from ModelScope (resumable)
python download_models.py --model ofa-cn-base
python scripts\download_models.py --check    # verify sizes
python scripts\download_models.py --check --hash   # verify sizes and SHA-256
```

ModelScope repositories of this repository: `PassByYou888/ofa-cn-caption-base`, `PassByYou888/ofa-cn-caption-large`. Upstream projects, commits, licences and file inventories are in `docs/MODELS.md`; `config/models.json` records byte size and SHA-256 of every file.

## Quick start (Windows x64)

1. **Prepare a data root**: set `CAPTION_LAB_ROOT` (for example `(Join-Path (Get-Location) 'data')`). Models go to `<root>\models\...` and this repository's worker environment to `<root>\envs/ofa\...`; upstream OFA source goes to `<root>\repos\OFA\...`.
2. **Download models**: `python download_models.py`, then `python scripts\download_models.py --check --hash`.
3. **Create the Python 3.11 worker environment**: The dedicated OFA-CN environment `envs/ofa` (Python 3.11 + PyTorch CPU), pinned in `requirements/worker-ofa-py311.txt`, adapter `src/captionlf/workers/ofa.py`; it also needs the upstream OFA source (`OFA-Sys/OFA`, verified commit `a36b91ce86ff105ac8d9e513aa88f42b85e33479`) at `${CAPTION_LAB_ROOT}/repos/OFA` (not bundled here).
   ```powershell
   pip install torch==2.16.0 torchvision==0.29.2 --index-url https://download.pytorch.org/whl/cpu
   pip install -r requirements\worker-ofa-py311.txt
   ```
4. **Run the one-shot self-test** (model load + a real caption):
   ```powershell
   $env:HF_HUB_OFFLINE = "1"; $env:TRANSFORMERS_OFFLINE = "1"
   & "$env:CAPTION_LAB_ROOT\envs/ofa\Scripts\python.exe" -X utf8 caption_lf_service.py --selftest --image demos\assets\park_dog.jpg --model ofa-cn-base --task caption
   ```
5. **Start the resident service** (or let a Pascal demo start it automatically):
   ```powershell
   .\scripts\start_service.ps1 -Background -LogFile logs\caption_service_stdout.log
   python tests\lf_client_smoke.py ipc:caption demos\assets\park_dog.jpg
   ```
   The service listens on `ipc:caption` and preloads `ofa-cn-base`; other models start on demand.
6. **Fetch the LingoFuse runtime DLLs and build the Pascal demos**:
   ```powershell
   .\scripts\fetch_runtime.ps1 -Source "<LingoFuse binary directory>"
   .\scripts\build_pascal_demo.ps1            # wraps pmmake; outputs in demos\pascal\Binary\
   ```
7. **Run the demos** from the repository root:
   ```powershell
   .\demos\pascal\Binary\_1820_OFA_CLI.exe --image=demos\assets\park_dog.jpg
   .\demos\pascal\Binary\_1821_OFA_Studio.exe --auto --image=demos\assets\park_dog.jpg --shot=demos\screenshots\shot.png
   ```
   All nine demos are described in `docs/DEMOS.md` and `demos/README.md`; `scripts\run_caption_demos.ps1` runs the whole suite.

Detailed steps: `docs/BUILD_AND_RUN.md`.

## Architecture

```mermaid
flowchart LR
    A[Pascal client or demo] -->|LingoFuse JSON over ipc:caption| B[zCaption-OFA Python service]
    B --> C[Worker process: OFA adapter]
    C --> E[Local model directory ${CAPTION_LAB_ROOT}/models]
    A -->|caption sentence or structured error| A
```

Pascal side: `Caption.Facade` → `Caption.Service.Manager` (attach or start the Python service) → `Caption.Client` (LingoFuse transport) → `Caption.Json` / `Caption.Types` / `Caption.Protocol`. Every call uses the same envelope:

```json
{"ok": true, "v": 1, "api": "caption.caption", "data": {"caption": "带着狗狗去旅行", "model": "ofa-cn-base", "task": "caption"}}
```

A failure returns `{"ok": false, "error": {"code": "...", "message": "..."}}`; the full API list and error codes are in `docs/API.md`.

## Repository layout

- `caption_lf_service.py` — service entry point (`--selftest`, `--info`, `--models`, `--endpoint`, `--config`).
- `src/captionlf/` — `config.py`, `proto.py`, `lfbridge.py`, `engine.py`, `workers/` (`ofa` adapter and `worker_main.py`).
- `config/service.json` — endpoint, preload, 2 model entries, timeouts and worker interpreter.
- `config/models.json` — model manifest with sizes and SHA-256.
- `clients/pascal/` — `Caption.Types.pas`, `Caption.Json.pas`, `Caption.Protocol.pas`, `Caption.Client.pas`, `Caption.Service.Manager.pas`, `Caption.Facade.pas`; `clients/pascal/README.md` explains their use.
- `clients/pascal/lf/` and `vendor/lingofuse/` — unmodified LingoFuse Pascal and Python bindings.
- `demos/pascal/_1820_OFA_CLI/` — console demo.
- `demos/pascal/_NNNN_OFA_<role>/` — eight LCL window demos (each a `Cap*.lfm` design file + `Cap*.pas` + `.lpr`); see `demos/LEDGER.md`.
- `demos/pascal/common/` — shared demo core `CaptionGui.Core.pas`, theme unit `CaptionGui.Theme.pas` (Lantern Vermilion) and `CaptionDemo.Kit.pas`.
- `demos/pascal/zcore/` — bundled Z core library units.
- `demos/pascal/pmmake.pms` — Pascal Make script (discovers every `.lpi`/`.lpr`, outputs in `demos/pascal/Binary/`).
- `demos/assets/` — two real test photos (Pexels License, credits in `demos/README.md`); `demos/screenshots/` — real demo screenshots.
- `scripts/` — `download_models.py`, `start_service.ps1`, `fetch_runtime.ps1`, `build_pascal_demo.ps1`, `run_caption_demos.ps1`.
- `requirements/worker-ofa-py311.txt` — pinned worker packages; `tests/` — Python smoke scripts; `source-data/demo/` — sanitized real-run evidence; `docs/` — API, models, dependencies, build/run, demos and UI design.

## Documentation

- `docs/API.md` — service identity, protocol, every `caption.*` method, parameters, results and error codes.
- `docs/MODELS.md` — ModelScope repositories, upstream projects, licences, sizes and SHA-256 of the main weights.
- `docs/DEPENDENCIES.md` — worker packages, Pascal toolchain, runtime DLLs and data-root layout.
- `docs/BUILD_AND_RUN.md` — step-by-step local setup, service startup, smoke test and Pascal compilation.
- `docs/DEMOS.md`, `demos/README.md`, `demos/LEDGER.md` — the nine demos, click paths, `--auto` switches, screenshots and the real-run ledger.
- `docs/UI_DESIGN.md` — window inventory, sizes, fonts, colours, theme, click paths and screenshot list.
- `clients/pascal/README.md` — Pascal client architecture and code examples; `PLATFORM_COMPATIBILITY.md` — tested and unverified combinations; `llms.txt` — machine-readable summary.

## Licensing and legal risk checklist

- **Project code and documentation**: Apache License 2.0 (`LICENSE`). No CLA required.
- **Model weights are not distributed in Git**: downloaded from the public ModelScope mirrors (`PassByYou888/*`) under the upstream licences; redistributors must keep upstream licence files and attribution.
- **OFA**: Apache-2.0, full text in `LICENSES/OFA-Apache-2.0.txt`. The upstream OFA repository is not bundled; setup clones it into `${CAPTION_LAB_ROOT}/repos/OFA` (Apache-2.0). `src/captionlf/workers/_ofa_compat.py` is original inference-only compatibility code written for this project (it implements only the small fairseq interface subset OFA caption inference calls; no fairseq source is copied).
- **LingoFuse bindings and DLL runtime**: MIT (`LICENSES/lingofuse-MIT.txt`); DLL binaries are not redistributed here; mimalloc is MIT.
- **PyTorch, Transformers, timm, einops and other Python packages**: installed by the user from official distributions, not bundled here.
- **Pascal toolchain**: Lazarus/FPC is not redistributed here; the Z core library source copy in `demos/pascal/zcore` is bundled and used under its upstream licence.
- **Demo photos**: two real photos from Pexels (Pexels License, free to use; attribution in `demos/README.md`). No AI-generated photo is presented as a real scene.
- **Compliance notes**: no GPLv3 engine binaries and no model weights are included; all model and runtime licences are permissive. Re-check upstream model pages and installed packages before commercial redistribution and keep all texts listed in `THIRD_PARTY_NOTICES.md`.

## Dependencies

- **Python control process**: standard library only (Python 3.10+; 3.14 used for verification) plus the `vendor/lingofuse` binding.
- **Python worker environment** (Python 3.11 x64), pinned in `requirements/worker-ofa-py311.txt`; key packages:
  - `torch==2.16.0` (CPU wheel verified), `torchvision==0.29.2`, `transformers==4.46.3`, `timm==1.0.32`, `einops==0.8.2`
  - `ftfy==6.0.3`, `zhconv==1.4.3`, `omegaconf==2.3.1`, `hydra-core==1.3.8`, `numpy==2.4.6`, `pillow==13.0.0`
  - Upstream OFA source at `${CAPTION_LAB_ROOT}/repos/OFA` (not committed); `src/captionlf/workers/_ofa_compat.py` supplies the minimal fairseq compatibility layer, so no fairseq wheel or Cython build is required.
- **LingoFuse runtime**: `LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll` (`deploy/` and `demos/pascal/Binary/`, not in Git).
- **Pascal toolchain**: Lazarus 2.x with FPC 3.2.2 (x86-64); windows use LCL, the bundled `demos/pascal/zcore` and `clients/pascal/lf`.
- **Related projects**: the multi-engine parent zCaption-LF (GitHub `PassByYou888/zCaption-LF`) and the sibling single-backend repositories zCaption-Florence2 / zCaption-BLIP / zCaption-OFA / zCaption-mPLUG; same protocol, identical client units, only one family service runs at a time.

## Technology Systems

- **S17 AI System** — OFA caption model integration, model manifest and verification, single-worker process supervision and the `caption.caption` inference capability (Chinese).
- **S07 Cross-Language RPC and Distributed System** — LingoFuse service (App `Caption`, endpoint `ipc:caption`), JSON envelope protocol, Pascal client units and the attach-or-start service manager.
- **S13 Desktop GUI engineering (Lazarus/FPC LCL)** — eight distinct `.lfm`-driven windows and the theme unit `CaptionGui.Theme.pas` (Lantern Vermilion).

## Code Statistics

Tracked source files only (`.py` / `.pas` / `.lpr` / `.lfm` / `.ps1` / `.sh` / `.bat`); generated folders (`Binary`, `Temp`, `logs`, `deploy`), documentation, `source-data`, `LICENSES`, images and JSON manifests are excluded. Physical lines = all lines; code lines exclude blank and comment-only lines; `.lpi` descriptors are not counted. Includes the unmodified `vendor/lingofuse/` binding; the own-files figure excludes `vendor/`.

- Total: 174 code files, 212,167 physical lines, 184,088 code lines, 7,036,797 bytes.
- Python: 56 files, 25,278 physical lines, 18,827 code lines.
- Pascal: 113 files, 186,646 physical lines, 165,058 code lines.
- PowerShell: 4 files, 239 physical lines, 199 code lines.
- Shell: 1 files, 4 physical lines, 4 code lines.
- Own files only (excluding `vendor/lingofuse/`): 131 files, 189,372 physical lines, 167,357 code lines.

## Hypothetical AI Regeneration Cost Estimate

This is a hypothetical estimate for regenerating the tracked code from scratch with a large language model, not a record of actual spending, and it does not claim the code was all written by AI. It reuses the conservative review convention: reading is charged at 20x input tokens, generation at 8x output tokens (retries and review included).

- Source size 7,036,797 bytes → about 2,104,705 source tokens (bytes x 0.2991).
- Engineering input 2,104,705 x 20 = 42,094,100 tokens; output 2,104,705 x 8 = 16,837,640 tokens.
- Low-cost coding-plan equivalent (DeepSeek style, CNY 9 input / CNY 27 output per million tokens): about CNY 833.
- Upper-tier frontier model equivalent (Claude/GPT style, USD 2 input / USD 10 output per million tokens, rate 7.1): about USD 252.56 (CNY 1793).
- About 14031 seconds of AI output at 1,200 tokens/s, plus prompt reading, environment setup, compile debugging and repeated verification.

The real project also needed human review, environment setup, model downloading, CPU runs and several compile/run iterations that no regeneration price captures.

## Demos and real screenshots

eight vermilion-lantern windows around Chinese album copy: AlbumLab, WordBoard (Chinese bigram counts), a two-model Compare (ofa-cn-base vs the 5.4 GB ofa-cn-large) and more. All are written in Lazarus + FPC + LCL: every window has a same-named `.lfm` design file (`object ... end` text format) paired with `.pas` code, body text at least 12 pt (`Font.Height=-16`), and a header stating purpose and click path. The default sample photo is `demos/assets/park_dog.jpg` (Pexels 7210524 by Blue Bird, 1280x853); screenshots are client areas captured by the demo itself after real inference.

**1820 - console CLI** — windowless tool: reads one image, calls this repository's model, prints the caption and timings, writes `_result.json` and `_run.log`. Real output: `带着狗狗去旅行`.

**1821 - Studio** — Turn one photo into one plain sentence with the local caption model (no LLM). Real run: `带着狗狗去旅行`

![_1821_OFA_Studio](demos/screenshots/1821_ofa_studio.png)

**1822 - AlbumLab** — Caption a whole folder and write a Markdown album sheet (one section per photo: name, link, caption, ms). Real run: `带着狗狗去旅行`

![_1822_OFA_AlbumLab](demos/screenshots/1822_ofa_albumlab.png)

**1823 - Batch** — Caption every image of a folder and collect the sentences in one grid. Real run: `带着狗狗去旅行`

![_1823_OFA_Batch](demos/screenshots/1823_ofa_batch.png)

**1824 - Compare** — Send one photo to every model of this repository (one caption run per model) and compare. Real run: `带着狗狗去旅行`

![_1824_OFA_Compare](demos/screenshots/1824_ofa_compare.png)

**1825 - Gallery** — Browse a folder as a small gallery and caption the photo you select. Real run: `带着狗狗去旅行`

![_1825_OFA_Gallery](demos/screenshots/1825_ofa_gallery.png)

**1826 - Diag** — One-click check of service info, protocol, default model, model list, readiness and a live caption probe. Real run: `带着狗狗去旅行`

![_1826_OFA_Diag](demos/screenshots/1826_ofa_diag.png)

**1827 - WordBoard** — Split every caption into words (English words / Chinese character pairs), count frequencies and build a reusable word board. Real run: `带着狗狗去旅行`

![_1827_OFA_WordBoard](demos/screenshots/1827_ofa_wordboard.png)

**1828 - FastSnap** — Shows the instant "photo in, sentence out" feel in large type; step photo by photo or snap them all. Real run: `带着狗狗去旅行`

![_1828_OFA_FastSnap](demos/screenshots/1828_ofa_fastsnap.png)

## About the author

**Lao Zhang (QQ: 600585)** — independent developer, z-series open-source tools.

- QQ: 600585
- GitHub: [PassByYou888](https://github.com/PassByYou888)
- ModelScope: [PassByYou888](https://www.modelscope.cn/models/PassByYou888)
