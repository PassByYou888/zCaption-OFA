# zCaption-OFA - Demos

Nine Pascal demos ship with this repository: one console CLI and eight Lazarus/FPC LCL windows. Every window is defined by a real `.lfm` design file paired with a `.pas` unit (`{$R *.lfm}`), body text is at least 12 pt (`Font.Height=-16`) and the header states purpose and click path. All numbers below come from the archived real run in `source-data/demo/suite_evidence.json`.

## Common switches of the GUI demos

- `--auto` - run the built-in scenario without clicking, then close.
- `--image=<path>` - image used by the scenario (default `demos/assets/park_dog.jpg` found from the exe folder).
- `--shot=<png path>` - where the demo saves its own client-area screenshot.
- `--endpoint=<name>` - LingoFuse endpoint (default `ipc:caption`).

Every GUI demo writes `<exe name>_result.json` and `<exe name>_run.log` next to the executable.

## Demo list

### _1820_OFA_CLI - CLI

Console tool. Reads one image, calls the local service through the Pascal client, prints the caption and timings, writes `_1820_OFA_CLI_result.json` and `_1820_OFA_CLI_run.log`.

Options: `--image=<path>` `--model=<id>` `--task=caption` `--info` `--base=<repo root>` `--endpoint=ipc:caption` `--no-start` `--json=<file>` `--log=<file>`. Exit code 0 on success, 1 on caption failure, 2 on bad arguments, 3 when the service is not reachable.

Example: `demos\pascal\Binary\_1820_OFA_CLI.exe --image=demos\assets\park_dog.jpg --model=ofa-cn-base`

- Real run: model `ofa-cn-base`, task `caption`, caption `带着狗狗去旅行`, inference 5.49 s

### _1821_OFA_Studio - Single-image caption workbench

Purpose: Turn one photo into one plain sentence with the local caption model (no LLM).

Click path: 1. [Browse image...] or keep the sample photo; 2. pick the model in [Model] (all models of this repository run the single caption task); 3. click [Describe]; 4. read caption, timings and model info on the right. --auto describes once and writes _result.json + screenshot.

Design file: `CapOFAStudio.lfm` / `CapOFAStudio.pas` (class `TOFAStudio`), project `_1821_OFA_Studio.lpr`.

- Real run: passed 1/1; screenshot `demos/screenshots/1821_ofa_studio.png`
  - `ofa-cn-base` / `caption`: `带着狗狗去旅行` (6.14 s)

### _1822_OFA_AlbumLab - Album narrative

Purpose: Caption a whole folder and write a Markdown album sheet (one section per photo: name, link, caption, ms).

Click path: 1. pick folder and model; 2. click [Build album]; 3. preview the album on the left, log on the right; saved as _album.md. --auto completes it.

Design file: `CapOFAAlbumLab.lfm` / `CapOFAAlbumLab.pas` (class `TOFAAlbumLab`), project `_1822_OFA_AlbumLab.lpr`.

- Real run: passed 2/2; screenshot `demos/screenshots/1822_ofa_albumlab.png`
  - `ofa-cn-base` / `caption`: `带着狗狗去旅行` (5.46 s)
  - `ofa-cn-base` / `caption`: `可爱的狗狗，让你爱不释手` (6.06 s)

### _1823_OFA_Batch - Batch describe queue

Purpose: Caption every image of a folder and collect the sentences in one grid.

Click path: 1. [Browse folder...] to choose a folder (default demos\assets); 2. pick model; 3. click [Describe all]; 4. read caption / ms / status per row, log on the right. --auto runs the whole folder.

Design file: `CapOFABatch.lfm` / `CapOFABatch.pas` (class `TOFABatch`), project `_1823_OFA_Batch.lpr`.

- Real run: passed 2/2; screenshot `demos/screenshots/1823_ofa_batch.png`
  - `ofa-cn-base` / `caption`: `带着狗狗去旅行` (5.26 s)
  - `ofa-cn-base` / `caption`: `可爱的狗狗，让你爱不释手` (5.96 s)

### _1824_OFA_Compare - Same-image model comparison

Purpose: Send one photo to every model of this repository (one caption run per model) and compare.

Click path: 1. keep or pick the comparison photo; 2. click [Run all comparisons]; 3. read model / task / ms / caption per row. --auto runs every combination.

Design file: `CapOFACompare.lfm` / `CapOFACompare.pas` (class `TOFACompare`), project `_1824_OFA_Compare.lpr`.

- Real run: passed 2/2; screenshot `demos/screenshots/1824_ofa_compare.png`
  - `ofa-cn-base` / `caption`: `带着狗狗去旅行` (5.70 s)
  - `ofa-cn-large` / `caption`: `美丽的女人和她的狗` (16.52 s)

### _1825_OFA_Gallery - Gallery browser

Purpose: Browse a folder as a small gallery and caption the photo you select.

Click path: 1. click an image in the left list; 2. preview it in the middle; 3. click [Describe selection]; 4. read the [Caption] panel. --auto captions the first image.

Design file: `CapOFAGallery.lfm` / `CapOFAGallery.pas` (class `TOFAGallery`), project `_1825_OFA_Gallery.lpr`.

- Real run: passed 1/1; screenshot `demos/screenshots/1825_ofa_gallery.png`
  - `ofa-cn-base` / `caption`: `带着狗狗去旅行` (5.30 s)

### _1826_OFA_Diag - Service health check

Purpose: One-click check of service info, protocol, default model, model list, readiness and a live caption probe.

Click path: 1. runs by itself when opened; 2. [Re-check] runs it again; 3. read every [PASS]/[FAIL] row on the left and the log on the right. --auto prints the whole report.

Design file: `CapOFADiag.lfm` / `CapOFADiag.pas` (class `TOFADiag`), project `_1826_OFA_Diag.lpr`.

- Real run: passed 9/9; screenshot `demos/screenshots/1826_ofa_diag.png`
  - `ofa-cn-base` / `caption`: `带着狗狗去旅行` (5.09 s)

### _1827_OFA_WordBoard - Caption word board

Purpose: Split every caption into words (English words / Chinese character pairs), count frequencies and build a reusable word board.

Click path: 1. pick folder and model; 2. click [Build word board]; 3. left captions, middle top words and share, right log; saved as _wordboard.txt. --auto builds it.

Design file: `CapOFAWordBoard.lfm` / `CapOFAWordBoard.pas` (class `TOFAWordBoard`), project `_1827_OFA_WordBoard.lpr`.

- Real run: passed 2/2; screenshot `demos/screenshots/1827_ofa_wordboard.png`
  - `ofa-cn-base` / `caption`: `带着狗狗去旅行` (5.12 s)
  - `ofa-cn-base` / `caption`: `可爱的狗狗，让你爱不释手` (5.91 s)

### _1828_OFA_FastSnap - Fast snap streak

Purpose: Shows the instant "photo in, sentence out" feel in large type; step photo by photo or snap them all.

Click path: 1. images load from the folder; 2. click [Next] or [Snap all]; 3. read the big caption on the right and the per-image log below. --auto snaps everything.

Design file: `CapOFAFastSnap.lfm` / `CapOFAFastSnap.pas` (class `TOFAFastSnap`), project `_1828_OFA_FastSnap.lpr`.

- Real run: passed 2/2; screenshot `demos/screenshots/1828_ofa_fastsnap.png`
  - `ofa-cn-base` / `caption`: `带着狗狗去旅行` (5.19 s)
  - `ofa-cn-base` / `caption`: `可爱的狗狗，让你爱不释手` (6.26 s)

## Screenshots

Every window screenshot is a real client-area capture produced by the demo itself after real inference (`demos/screenshots/<demo number>_<repo>_<role>.png`). The CLI has no window and therefore no screenshot; its run log is archived as `source-data/demo/<cli>_run.log`.
Additional state captures use the same naming: `<name>_ready.png` is the window settled before the run (all eight GUI demos) and `<name>_small_dog.png` is a second run on `demos\assets\small_dog.jpg` (image demos only).

## Running the suite

```powershell
.\scripts\run_caption_demos.ps1 -LabRoot <prepared data root>
```

The runner kills stale `ipc:caption` python processes, starts this repository's service, runs the CLI and the eight windows with `--auto`, enforces a per-demo timeout with one retry, stops the service and writes `logs\demo_suite_summary.json`.
