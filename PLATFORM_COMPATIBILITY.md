# Platform Compatibility

Verified for zCaption-OFA (single-backend repository split from zCaption-LF on 2026-12-26):

- **Operating system**: Windows x64 (Windows 10/11 family; PowerShell 7 and Windows PowerShell 5.1 for the helper scripts).
- **Control process**: Python 3.10+ standard-library runtime (host Python 3.13 used in verification).
- **Worker environment**: The dedicated OFA-CN environment `envs/ofa` (Python 3.11 + PyTorch CPU), pinned in `requirements/worker-ofa-py311.txt`, adapter `src/captionlf/workers/ofa.py`; it also needs the upstream OFA source (`OFA-Sys/OFA`, verified commit `a36b91ce86ff105ac8d9e513aa88f42b85e33479`) at `${CAPTION_LAB_ROOT}/repos/OFA` (not bundled here).
- **Models**: ofa-cn-base (caption); ofa-cn-large (caption).
- **Pascal**: FPC 3.2.2 x86-64 through Lazarus `lazbuild`; 9 demo programs built (1 console CLI + 8 LCL windows, each window defined by a paired `.lfm` design file), plus the 6-unit Pascal client in `clients/pascal/`.
- **Verified run**: 9/9 demo programs passed on Windows x64 CPU with real photos through the LingoFuse service; raw results, run logs and screenshots are in `source-data/demo/` and `demos/screenshots/`.
- **Runtime DLLs**: LingoFuse 64-bit Windows runtime as a matched four-DLL set, placed by `scripts/fetch_runtime.ps1` (never committed).
- **Protocol**: LingoFuse protocol v1 JSON envelope, App `Caption`, endpoint `ipc:caption`; methods `caption.info / caption.health / caption.list_models / caption.caption / caption.ping / caption.bye / caption.shutdown`.

Not verified (honest gaps):

- GPU (CUDA) inference. `service.json` entries accept `device: "cuda"` and `dtype: "float16"`, but no CUDA machine was used for the release evidence. CPU is the only claimed configuration.
- Linux or macOS. The Python library code is largely portable, but LingoFuse DLL loading, `scripts/*.ps1`, `Binary/*.dll` placement and the Pascal demos target Windows only.
- Delphi compilation of the client units (FPC only was checked).
- Multi-image batch calls; the API captions one image per request.
- Training or fine-tuning of the caption model.
- Tasks other than `caption` (the OFA adapter supports `caption` inference only).
- A self-contained OFA install without the upstream source tree: the adapter expects the upstream `OFA-Sys/OFA` modelling code at `${CAPTION_LAB_ROOT}/repos/OFA` (not bundled).

Test matrix (one line per demo program, measured on this machine):

- `_1820_OFA_CLI` - pass (1/1 checks, 32.0 s)
- `_1821_OFA_Studio` - pass (1/1 checks, 27.0 s, 1 screenshot(s))
- `_1822_OFA_AlbumLab` - pass (2/2 checks, 22.0 s, 1 screenshot(s))
- `_1823_OFA_Batch` - pass (2/2 checks, 22.0 s, 1 screenshot(s))
- `_1824_OFA_Compare` - pass (2/2 checks, 76.0 s, 1 screenshot(s))
- `_1825_OFA_Gallery` - pass (1/1 checks, 16.0 s, 1 screenshot(s))
- `_1826_OFA_Diag` - pass (9/9 checks, 15.0 s, 1 screenshot(s))
- `_1827_OFA_WordBoard` - pass (2/2 checks, 21.0 s, 1 screenshot(s))
- `_1828_OFA_FastSnap` - pass (2/2 checks, 22.0 s, 1 screenshot(s))
