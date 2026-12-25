# zCaption-OFA - Dependencies and Data Root

## Data root layout

`CAPTION_LAB_ROOT` points at a directory outside the repository (default `data` next to the repository root). The service resolves every `${CAPTION_LAB_ROOT}` placeholder in `config/service.json` against it.

- `${CAPTION_LAB_ROOT}/models/<model directory>` - downloaded weights (see `docs/MODELS.md`).
- `${CAPTION_LAB_ROOT}/envs/ofa/Scripts/python.exe` - the Python 3.11 worker environment of this repository.
- `${CAPTION_LAB_ROOT}/envs/florence/Scripts/python.exe` - shared Florence/BLIP environment of the sibling repositories (not used by this repository).
- `${CAPTION_LAB_ROOT}/repos/OFA` - upstream OFA source tree (`git clone https://github.com/OFA-Sys/OFA`, verified commit `a36b91ce86ff105ac8d9e513aa88f42b85e33479`).

## Python worker environment (`envs/ofa`)

Python 3.11 x64 with PyTorch CPU wheels, pinned in `requirements/worker-ofa-py311.txt`:

- `torch==2.16.0` (CPU wheel verified), `torchvision==0.29.2`, `transformers==4.46.3`, `timm==1.0.32`, `einops==0.8.2`
- `ftfy==6.0.3`, `zhconv==1.4.3`, `omegaconf==2.3.1`, `hydra-core==1.3.8`, `numpy==2.4.6`, `pillow==13.0.0`
- Upstream OFA source at `${CAPTION_LAB_ROOT}/repos/OFA` (not committed); `src/captionlf/workers/_ofa_compat.py` supplies the minimal fairseq compatibility layer, so no fairseq wheel or Cython build is required.

```powershell
pip install torch==2.16.0 torchvision==0.29.2 --index-url https://download.pytorch.org/whl/cpu
pip install -r requirements\worker-ofa-py311.txt
```

## Control process

- Python 3.10+ (3.14 used for verification), standard library only, plus `vendor/lingofuse` (imported from the repository).

## Pascal side

- Lazarus 2.x / FPC 3.2.2 (x86-64). Client units in `clients/pascal/` (`Caption.*.pas` + `lf/`).
- Demo UI uses LCL, the bundled `demos/pascal/zcore` and the shared demo core in `demos/pascal/common/`.
- Four LingoFuse runtime DLLs (`LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll`) go to `deploy/` and `demos/pascal/Binary/` via `scripts/fetch_runtime.ps1`; they are not stored in Git.
- Build with `scripts/build_pascal_demo.ps1` (wraps `pmmake demos\pascal\pmmake.pms --build --mode=Release`).
