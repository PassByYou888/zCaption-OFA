# zCaption-OFA - UI Design

All eight window demos use Lazarus + FPC + LCL with the Z-Studio 2.10 text-design workflow: the window is described in a real `.lfm` design file (`object T...: T...Form ... end`), paired with a `.pas` unit that only holds fields, event handlers and bindings (`{$R *.lfm}`). No window creates standard controls in code.

## Shared shell

- Form size: 1240x840 (Diag 1180x800, DetailLadder 1240x860, FastSnap 1180x800); `BorderStyle = bsSingle`, `Position = poScreenCenter`.
- Font: `Microsoft YaHei UI`; body text `Font.Height = -16` (12 pt), window title `-28` (bold), badge `-15`, header purpose line `-16` (wrapped, `WordWrap = True`).
- Header panel `PnlHeader` (height 160) hosts `PaintBoxHeader` (`OnPaint` paints the family gradient via `PaintCapHeader(PaintBox, Style)`), `LblTitle`, `LblBadge` ("OFA-CN · LingoFuse ipc:caption") and `LblPurpose` (purpose + click path).
- Content panel `PnlMain` (`Align = alClient`) hosts a top action bar `PnlBar`, the working area and a right-hand `MemoLog` run log.
- Theme unit: `demos/pascal/common/CaptionGui.Theme.pas`, style **Lantern Vermilion** - background RGB(250,245,234), card RGB(255,252,244), ink RGB(58,34,28), border RGB(232,214,184), header gradient RGB(112,26,26) → RGB(170,52,40), accent RGB(232,188,112).
- Shared demo core: `demos/pascal/common/CaptionGui.Core.pas` (service ensure/attach, client helper, JSON result writer, screenshot capture, image listing, log writer) and `CaptionDemo.Kit.pas`.
- Resource strings live in code constants; `.lfm` files carry captions and layout, so the window can be opened and edited in any LCL designer.

## Window inventory

### _1821_OFA_Studio - Single-image caption workbench

- Design file: `demos/pascal/_1821_OFA_Studio/CapOFAStudio.lfm`; code `CapOFAStudio.pas` (class `TOFAStudio`); boot `_1821_OFA_Studio.lpr`.
- Title: `OFA Lantern · 单图描述工作台 / Studio`
- Purpose: Turn one photo into one plain sentence with the local caption model (no LLM).
- Click path: 1. [Browse image...] or keep the sample photo; 2. pick the model in [Model] (all models of this repository run the single caption task); 3. click [Describe]; 4. read caption, timings and model info on the right. --auto describes once and writes _result.json + screenshot.
- Screenshot: `demos/screenshots/1821_ofa_studio.png`
- Real run: passed 1/1 assertions

### _1822_OFA_AlbumLab - Album narrative

- Design file: `demos/pascal/_1822_OFA_AlbumLab/CapOFAAlbumLab.lfm`; code `CapOFAAlbumLab.pas` (class `TOFAAlbumLab`); boot `_1822_OFA_AlbumLab.lpr`.
- Title: `OFA Lantern · 相册说明 / AlbumLab`
- Purpose: Caption a whole folder and write a Markdown album sheet (one section per photo: name, link, caption, ms).
- Click path: 1. pick folder and model; 2. click [Build album]; 3. preview the album on the left, log on the right; saved as _album.md. --auto completes it.
- Screenshot: `demos/screenshots/1822_ofa_albumlab.png`
- Real run: passed 2/2 assertions

### _1823_OFA_Batch - Batch describe queue

- Design file: `demos/pascal/_1823_OFA_Batch/CapOFABatch.lfm`; code `CapOFABatch.pas` (class `TOFABatch`); boot `_1823_OFA_Batch.lpr`.
- Title: `OFA Lantern · 批量描述队列 / Batch`
- Purpose: Caption every image of a folder and collect the sentences in one grid.
- Click path: 1. [Browse folder...] to choose a folder (default demos\assets); 2. pick model; 3. click [Describe all]; 4. read caption / ms / status per row, log on the right. --auto runs the whole folder.
- Screenshot: `demos/screenshots/1823_ofa_batch.png`
- Real run: passed 2/2 assertions

### _1824_OFA_Compare - Same-image model comparison

- Design file: `demos/pascal/_1824_OFA_Compare/CapOFACompare.lfm`; code `CapOFACompare.pas` (class `TOFACompare`); boot `_1824_OFA_Compare.lpr`.
- Title: `OFA Lantern · 同图多模型对比 / Compare`
- Purpose: Send one photo to every model of this repository (one caption run per model) and compare.
- Click path: 1. keep or pick the comparison photo; 2. click [Run all comparisons]; 3. read model / task / ms / caption per row. --auto runs every combination.
- Screenshot: `demos/screenshots/1824_ofa_compare.png`
- Real run: passed 2/2 assertions

### _1825_OFA_Gallery - Gallery browser

- Design file: `demos/pascal/_1825_OFA_Gallery/CapOFAGallery.lfm`; code `CapOFAGallery.pas` (class `TOFAGallery`); boot `_1825_OFA_Gallery.lpr`.
- Title: `OFA Lantern · 图库浏览描述 / Gallery`
- Purpose: Browse a folder as a small gallery and caption the photo you select.
- Click path: 1. click an image in the left list; 2. preview it in the middle; 3. click [Describe selection]; 4. read the [Caption] panel. --auto captions the first image.
- Screenshot: `demos/screenshots/1825_ofa_gallery.png`
- Real run: passed 1/1 assertions

### _1826_OFA_Diag - Service health check

- Design file: `demos/pascal/_1826_OFA_Diag/CapOFADiag.lfm`; code `CapOFADiag.pas` (class `TOFADiag`); boot `_1826_OFA_Diag.lpr`.
- Title: `OFA Lantern · 服务体检 / Diag`
- Purpose: One-click check of service info, protocol, default model, model list, readiness and a live caption probe.
- Click path: 1. runs by itself when opened; 2. [Re-check] runs it again; 3. read every [PASS]/[FAIL] row on the left and the log on the right. --auto prints the whole report.
- Screenshot: `demos/screenshots/1826_ofa_diag.png`
- Real run: passed 9/9 assertions

### _1827_OFA_WordBoard - Caption word board

- Design file: `demos/pascal/_1827_OFA_WordBoard/CapOFAWordBoard.lfm`; code `CapOFAWordBoard.pas` (class `TOFAWordBoard`); boot `_1827_OFA_WordBoard.lpr`.
- Title: `OFA Lantern · 描述词板 / WordBoard`
- Purpose: Split every caption into words (English words / Chinese character pairs), count frequencies and build a reusable word board.
- Click path: 1. pick folder and model; 2. click [Build word board]; 3. left captions, middle top words and share, right log; saved as _wordboard.txt. --auto builds it.
- Screenshot: `demos/screenshots/1827_ofa_wordboard.png`
- Real run: passed 2/2 assertions

### _1828_OFA_FastSnap - Fast snap streak

- Design file: `demos/pascal/_1828_OFA_FastSnap/CapOFAFastSnap.lfm`; code `CapOFAFastSnap.pas` (class `TOFAFastSnap`); boot `_1828_OFA_FastSnap.lpr`.
- Title: `OFA Lantern · 快拍连击 / FastSnap`
- Purpose: Shows the instant "photo in, sentence out" feel in large type; step photo by photo or snap them all.
- Click path: 1. images load from the folder; 2. click [Next] or [Snap all]; 3. read the big caption on the right and the per-image log below. --auto snaps everything.
- Screenshot: `demos/screenshots/1828_ofa_fastsnap.png`
- Real run: passed 2/2 assertions

## Visual review

Every screenshot in `demos/screenshots/` was opened and inspected after the `--auto` run: header gradient and purpose text render inside the gradient band, no clipped button captions, no overlapping controls, the working area shows real captions/timings from the local service and the theme colours match the family.

## Known limits

- The long description column of Compare/Batch grids clips very long sentences at the column edge; the full sentence is always in `<exe>_result.json`.
- Windows only (LCL with `Win32WidgetSet`); 96 DPI layout, no HiDPI scaling claims.
