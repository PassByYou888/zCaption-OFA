# Third-Party Notices - zCaption-OFA

This project is licensed under Apache-2.0 (see `LICENSE`). It builds on the following third-party components. Model weights are not distributed with this repository; they are downloaded from the public ModelScope mirrors listed in `docs/MODELS.md` under their upstream licences.

## Models used by this repository

- **ofa-cn-base** - Apache-2.0; upstream https://github.com/OFA-Sys/OFA; ModelScope mirror `PassByYou888/ofa-cn-caption-base`
- **ofa-cn-large** - Apache-2.0; upstream https://github.com/OFA-Sys/OFA; ModelScope mirror `PassByYou888/ofa-cn-caption-large`

## Licence texts

The full licence texts shipped with this repository are in `LICENSES/`.

## Notes

- **OFA**: Apache-2.0, full text in `LICENSES/OFA-Apache-2.0.txt`. The upstream OFA repository is not bundled; setup clones it into `${CAPTION_LAB_ROOT}/repos/OFA` (Apache-2.0). `src/captionlf/workers/_ofa_compat.py` is original inference-only compatibility code written for this project (it implements only the small fairseq interface subset OFA caption inference calls; no fairseq source is copied).
- **LingoFuse bindings and runtime**: MIT (`LICENSES/lingofuse-MIT.txt`); DLL binaries are not redistributed; mimalloc is MIT.
- **PyTorch / Transformers / other Python packages**: installed by the user, not bundled.
- **Lazarus / FPC**: not bundled.
- **Z core library** (`demos/pascal/zcore`): bundled source copy, used under its upstream licence.
- **Demo photos**: Pexels License (see `demos/README.md`).
