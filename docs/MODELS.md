# zCaption-OFA - Models

Weights are never committed. `download_models.py` fetches every file from the dedicated ModelScope repositories listed below and verifies size and SHA-256 against `config/models.json`.

## Summary

- 2 model(s), 8 files, 7,806,548,850 bytes (7.27 GiB) in total.
- Default model: `ofa-cn-base` (preloaded by the service).
- Output language: Chinese.
- Task support: `caption` only.
- Worker environment: `envs/ofa` (Python 3.11, PyTorch CPU).

## Model list

### ofa-cn-base

- Title: OFA-CN caption base (Chinese, PyTorch)
- License: Apache-2.0
- ModelScope repository: `PassByYou888/ofa-cn-caption-base`
- Upstream: https://github.com/OFA-Sys/OFA
- Destination: `${CAPTION_LAB_ROOT}/models/ofa-cn-caption-base` (4 files, 2,172,316,291 bytes)
- Primary weight: `caption_cn_base.pt` (2,172,043,600 bytes, SHA-256 `af58c5d0214314ece9db1ec64d1d5832a1b05f25ccaefb2a5eba0f71a1f73494`)
- Tasks: caption; languages: zh; max_new_tokens: 40
- Aliases: ofa-cn
- Notes: Chinese image captioning; ~160M params; upstream OFA modeling code via built-in fairseq compat layer

### ofa-cn-large

- Title: OFA-CN caption large (Chinese, PyTorch)
- License: Apache-2.0
- ModelScope repository: `PassByYou888/ofa-cn-caption-large`
- Upstream: https://github.com/OFA-Sys/OFA
- Destination: `${CAPTION_LAB_ROOT}/models/ofa-cn-caption-large` (4 files, 5,634,232,559 bytes)
- Primary weight: `caption_cn_large.pt` (5,633,959,868 bytes, SHA-256 `36d5709bfb264e037d0fa8c6e3019ad78fe1b284140a548c84bfb7c26518cdab`)
- Tasks: caption; languages: zh; max_new_tokens: 40
- Aliases: ofa-cn-large-zh
- Notes: Chinese image captioning; ~443M params; upstream OFA modeling code via built-in fairseq compat layer

## File inventory

### ofa-cn-base files

- `caption_cn_base.pt` - 2,172,043,600 bytes (weight)
- `BERT_CN_dict/dict.txt` - 151,790 bytes
- `BERT_CN_dict/vocab.txt` - 109,540 bytes
- `LICENSE` - 11,361 bytes

### ofa-cn-large files

- `caption_cn_large.pt` - 5,633,959,868 bytes (weight)
- `BERT_CN_dict/dict.txt` - 151,790 bytes
- `BERT_CN_dict/vocab.txt` - 109,540 bytes
- `LICENSE` - 11,361 bytes

## Licences

- **OFA**: Apache-2.0, full text in `LICENSES/OFA-Apache-2.0.txt`. The upstream OFA repository is not bundled; setup clones it into `${CAPTION_LAB_ROOT}/repos/OFA` (Apache-2.0). `src/captionlf/workers/_ofa_compat.py` is original inference-only compatibility code written for this project (it implements only the small fairseq interface subset OFA caption inference calls; no fairseq source is copied).

The full texts are in `LICENSES/`; see also `THIRD_PARTY_NOTICES.md`.
