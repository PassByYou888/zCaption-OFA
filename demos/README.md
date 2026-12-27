# zCaption-OFA demos

This folder holds the nine Pascal demos, two real test photos and the screenshots of a real run.

## Layout

- `pascal/_1820_OFA_CLI/` - console demo (`_1820_OFA_CLI.lpr`).
- `pascal/_NNNN_OFA_<Role>/` - eight LCL windows, each `Cap*.lfm` + `Cap*.pas` + `.lpr`; see `LEDGER.md`.
- `pascal/common/` - shared demo core and theme unit; `pascal/zcore/` - bundled Z core units; `pascal/pmmake.pms` - build script.
- `assets/` - test photos; `screenshots/` - real captures written by the demos with `--shot`.

## Build

```powershell
.\scripts\build_pascal_demo.ps1
```

Runtime DLLs (`LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll`) must sit in `pascal\Binary\` next to the executables; `scripts\fetch_runtime.ps1` copies them from a LingoFuse binary directory.

## Run

Set up a data root first (`docs/BUILD_AND_RUN.md`), then either start the service yourself (`scripts\start_service.ps1 -Background`) or let a demo start it (`Caption.Service.Manager` launches `caption_lf_service.py` when `ipc:caption` is not answering).

```powershell
.\demos\pascal\Binary\_1820_OFA_CLI.exe --image=demos\assets\park_dog.jpg
.\demos\pascal\Binary\_1821_OFA_Studio.exe --auto --image=demos\assets\park_dog.jpg --shot=demos\screenshots\1821_ofa_studio.png
.\scripts\run_caption_demos.ps1 -LabRoot <prepared data root>
```

Only one zCaption family service can own `ipc:caption` at a time.

## Test photos

- `assets/park_dog.jpg` - Pexels photo 7210524 by Blue Bird, 1280x853, Pexels License.
- `assets/small_dog.jpg` - Pexels photo, Pexels License.

Both are real photographs; no AI-generated image is presented as a real scene.

## Screenshots

- `screenshots/1821_ofa_studio.png` - Single-image caption workbench (_1821_OFA_Studio)
- `screenshots/1822_ofa_albumlab.png` - Album narrative (_1822_OFA_AlbumLab)
- `screenshots/1823_ofa_batch.png` - Batch describe queue (_1823_OFA_Batch)
- `screenshots/1824_ofa_compare.png` - Same-image model comparison (_1824_OFA_Compare)
- `screenshots/1825_ofa_gallery.png` - Gallery browser (_1825_OFA_Gallery)
- `screenshots/1826_ofa_diag.png` - Service health check (_1826_OFA_Diag)
- `screenshots/1827_ofa_wordboard.png` - Caption word board (_1827_OFA_WordBoard)
- `screenshots/1828_ofa_fastsnap.png` - Fast snap streak (_1828_OFA_FastSnap)

Additional state captures sit next to each main screenshot: `<stem>_ready.png` is the window settled right after launch (service ready, before the run), and for image demos `<stem>_small_dog.png` is the same demo run on `demos\assets\small_dog.jpg`.
