# zCaption-OFA

**给 Pascal 用的本地“图 → 一句话”描述服务：纯图像描述模型瞬间出句，不经过大语言模型，不 OCR、不联网。单后端 OFA-CN，中文描述。**

zCaption-OFA 把一张普通照片变成一句中文描述。给它公园里牵狗散步的照片，它会回答 `带着狗狗去旅行` 这样的中文短句——纯图像描述模型即时输出，不是 OCR，也不是大语言模型对话。

本仓库是从多引擎仓库 zCaption-LF 按“一个上游引擎一个独立项目”的工艺剥离出来的单后端仓库：只含 OFA-CN 中文描述模型（ofa-cn-base / ofa-cn-large），保留同一套 LingoFuse 协议（App `Caption`，endpoint `ipc:caption`）和 6 个 Pascal 客户端单元，并提供 9 个 Lazarus/FPC Demo（1 个 CLI + 8 个 LCL 窗口），全部带 `.lfm` 设计文件并实机跑通截图。原 zCaption-LF 仓库保持不变。

## 技术定位

- **任务**：单张图片描述（图 → 一句话语义文字）；单任务 `caption`：中文短句，beam 8 / no-repeat-3-gram 默认参数。
- **任务粒度**：仅 `caption` 一句话（本仓模型不支持 `detailed` / `more_detailed`，传了会返回 `UNSUPPORTED_TASK`）。
- **模型**：OFA-CN caption base（约 160M 参数，caption_cn_base.pt）与 large（约 443M 参数，caption_cn_large.pt），Apache-2.0 许可；只支持 `caption` 单任务，中文输出；推理走 `${CAPTION_LAB_ROOT}/repos/OFA` 上游建模代码 + 内置的推理专用 fairseq 兼容层 `src/captionlf/workers/_ofa_compat.py`（无需安装真正的 fairseq）。
- **不是 OCR，也不是大语言模型对话接口**：输出由纯图像描述模型直接生成，CPU 上每张图通常几秒钟。
- **运行时**：OFA-CN 专属环境 `envs/ofa`（Python 3.11 + PyTorch CPU），依赖清单 `requirements/worker-ofa-py311.txt`，适配器 `src/captionlf/workers/ofa.py`；另外需要把上游 OFA 源码（`OFA-Sys/OFA`，验证提交 `a36b91ce86ff105ac8d9e513aa88f42b85e33479`）放到 `${CAPTION_LAB_ROOT}/repos/OFA`（不进本仓库）。
- **Pascal 侧**：FPC 3.2.2 兼容客户端单元 + 9 个 Lazarus/FPC Demo（1 个控制台 CLI + 8 个 LCL 窗口，全部 `.lfm` 设计文件 + `.pas` 成对实现）。
- **权重不进 Git**：`download_models.py` 从专属 ModelScope 仓库下载并做 SHA-256 校验。
- **与 zCaption-LF 的关系**：同协议（App `Caption` / `ipc:caption` / `caption.*`），客户端单元接口一致，只是把多引擎大仓库拆成单后端独立项目；同一时刻只运行一个家族的服务。

## 本次发布实测结果

以下数字全部来自本仓真实运行（Windows x64 CPU，Python 3.11 + PyTorch CPU wheel；证据存档在 `source-data/demo/`）。

- `pmmake demos\pascal\pmmake.pms --build --mode=Release`：9 个 Lazarus/FPC 工程全部编译链接成功（`builds=9 buildfailed=0`）。
- Pascal Demo 全量实跑（`scripts\run_caption_demos.ps1`）：9/9 个 Demo 程序全部通过，断言 22/22 通过（`all_pass=true`）；结果 JSON、运行日志与截图均在仓内。
- 控制台 CLI（1820_OFA_CLI）：模型 `ofa-cn-base`，任务 `caption`，描述 `带着狗狗去旅行`，推理 5.49 s。
- 窗口 Studio：通过（ofa-cn-base / caption，1/1 项断言通过，首条 `带着狗狗去旅行`，6.14 s，整窗 27 s）。
- 窗口 AlbumLab：通过（ofa-cn-base / caption，2/2 项断言通过，首条 `带着狗狗去旅行`，5.46 s，整窗 22 s）。
- 窗口 Batch：通过（ofa-cn-base / caption，2/2 项断言通过，首条 `带着狗狗去旅行`，5.26 s，整窗 22 s）。
- 窗口 Compare：通过（ofa-cn-base / caption，2/2 项断言通过，首条 `带着狗狗去旅行`，5.70 s，整窗 76 s）。
- 窗口 Gallery：通过（ofa-cn-base / caption，1/1 项断言通过，首条 `带着狗狗去旅行`，5.30 s，整窗 16 s）。
- 窗口 Diag：通过（ofa-cn-base / caption，9/9 项断言通过，首条 `带着狗狗去旅行`，5.09 s，整窗 15 s）。
- 窗口 WordBoard：通过（ofa-cn-base / caption，2/2 项断言通过，首条 `带着狗狗去旅行`，5.12 s，整窗 21 s）。
- 窗口 FastSnap：通过（ofa-cn-base / caption，2/2 项断言通过，首条 `带着狗狗去旅行`，5.19 s，整窗 22 s）。
- GPU 未在本轮验证：配置可填 `device: cuda` / `dtype: float16`，但发布口径只声明 CPU 已验证。

## 下载并校验模型

模型不进 Git 仓库。默认服务从 `${CAPTION_LAB_ROOT}/models/<模型目录>` 读取；`download_models.py` 只用 Python 标准库。

```powershell
$env:CAPTION_LAB_ROOT = (Join-Path (Get-Location) 'data')   # 任意数据根目录
python download_models.py                    # 从 ModelScope 下载全部文件（支持断点续传）
python download_models.py --model ofa-cn-base
python scripts\download_models.py --check    # 校验文件大小
python scripts\download_models.py --check --hash   # 校验大小与 SHA-256
```

本仓的 ModelScope 仓库：`PassByYou888/ofa-cn-caption-base`；`PassByYou888/ofa-cn-caption-large`。上游项目、提交、许可与文件清单见 `docs/MODELS.md`；`config/models.json` 记录每个文件的字节数与 SHA-256。

## 快速开始（Windows x64）

1. **准备数据根目录**：设置 `CAPTION_LAB_ROOT`（例如 `(Join-Path (Get-Location) 'data')`）。模型放 `<root>\models\...`，本仓 worker 虚拟环境放 `<root>\envs/ofa\...`，上游 OFA 源码放 `<root>\repos\OFA\...`。
2. **下载模型**：`python download_models.py`，再 `python scripts\download_models.py --check --hash`。
3. **创建 Python 3.11 worker 环境**：OFA-CN 专属环境 `envs/ofa`（Python 3.11 + PyTorch CPU），依赖清单 `requirements/worker-ofa-py311.txt`，适配器 `src/captionlf/workers/ofa.py`；另外需要把上游 OFA 源码（`OFA-Sys/OFA`，验证提交 `a36b91ce86ff105ac8d9e513aa88f42b85e33479`）放到 `${CAPTION_LAB_ROOT}/repos/OFA`（不进本仓库）。
   ```powershell
   pip install torch==2.16.0 torchvision==0.29.2 --index-url https://download.pytorch.org/whl/cpu
   pip install -r requirements\worker-ofa-py311.txt
   ```
4. **跑一次自检**（模型加载 + 真实描述）：
   ```powershell
   $env:HF_HUB_OFFLINE = "1"; $env:TRANSFORMERS_OFFLINE = "1"
   & "$env:CAPTION_LAB_ROOT\envs/ofa\Scripts\python.exe" -X utf8 caption_lf_service.py --selftest --image demos\assets\park_dog.jpg --model ofa-cn-base --task caption
   ```
5. **启动常驻服务**（或让 Pascal Demo 自动拉起）：
   ```powershell
   .\scripts\start_service.ps1 -Background -LogFile logs\caption_service_stdout.log
   python tests\lf_client_smoke.py ipc:caption demos\assets\park_dog.jpg
   ```
   服务监听 `ipc:caption` 并按 `config/service.json` 预载 `ofa-cn-base`，其余模型按需启动。
6. **取 LingoFuse 运行时 DLL 并编译 Pascal Demo**：
   ```powershell
   .\scripts\fetch_runtime.ps1 -Source "<LingoFuse 二进制目录>"
   .\scripts\build_pascal_demo.ps1            # 调 pmmake，产物在 demos\pascal\Binary\
   ```
7. **运行 Demo**（在仓库根目录执行，相对路径对客户端与服务端一致）：
   ```powershell
   .\demos\pascal\Binary\_1820_OFA_CLI.exe --image=demos\assets\park_dog.jpg
   .\demos\pascal\Binary\_1821_OFA_Studio.exe --auto --image=demos\assets\park_dog.jpg --shot=demos\screenshots\shot.png
   ```
   全部 9 个 Demo 的用途、点击路径与截图见 `docs/DEMOS.md` 与 `demos/README.md`；跑整套用 `scripts\run_caption_demos.ps1`。

详细步骤见 `docs/BUILD_AND_RUN.md`。

## 架构

```mermaid
flowchart LR
    A[Pascal client or demo] -->|LingoFuse JSON over ipc:caption| B[zCaption-OFA Python service]
    B --> C[Worker process: OFA adapter]
    C --> E[Local model directory ${CAPTION_LAB_ROOT}/models]
    A -->|caption sentence or structured error| A
```

Pascal 侧链路：`Caption.Facade` → `Caption.Service.Manager`（附着或拉起 Python 服务）→ `Caption.Client`（LingoFuse 传输）→ `Caption.Json` / `Caption.Types` / `Caption.Protocol`。每次调用都是同一 JSON 信封：

```json
{"ok": true, "v": 1, "api": "caption.caption", "data": {"caption": "带着狗狗去旅行", "model": "ofa-cn-base", "task": "caption"}}
```

失败时返回 `{"ok": false, "error": {"code": "...", "message": "..."}}`；完整方法与错误码见 `docs/API.md`。

## 仓库结构

- `caption_lf_service.py` — 服务入口（`--selftest`、`--info`、`--models`、`--endpoint`、`--config`）。
- `src/captionlf/` — `config.py`、`proto.py`、`lfbridge.py`、`engine.py`、`workers/`（`ofa` 适配器与 `worker_main.py`）。
- `config/service.json` — 服务配置（endpoint、预载、2 个模型条目、超时与 worker 解释器）。
- `config/models.json` — 模型清单（大小、SHA-256、上游与 ModelScope 仓库）。
- `clients/pascal/` — `Caption.Types.pas`、`Caption.Json.pas`、`Caption.Protocol.pas`、`Caption.Client.pas`、`Caption.Service.Manager.pas`、`Caption.Facade.pas` 与 `README.md`。
- `clients/pascal/lf/`、`vendor/lingofuse/` — 未改动的 LingoFuse Pascal / Python 绑定。
- `demos/pascal/_1820_OFA_CLI/` — 控制台 Demo。
- `demos/pascal/_NNNN_OFA_<角色>/` — 8 个 LCL 窗口 Demo（每个都是 `Cap*.lfm` 设计文件 + `Cap*.pas` + `.lpr`），清单见 `demos/LEDGER.md`。
- `demos/pascal/common/` — 共享演示核心 `CaptionGui.Core.pas`、主题单元 `CaptionGui.Theme.pas`（Lantern Vermilion）与 `CaptionDemo.Kit.pas`。
- `demos/pascal/zcore/` — 随仓自带的 Z 核心库单元。
- `demos/pascal/pmmake.pms` — Pascal Make 构建脚本（自动发现全部 `.lpi`/`.lpr`，产物在 `demos/pascal/Binary/`）。
- `demos/assets/` — 两张真实测试照片（Pexels License，署名见 `demos/README.md`）；`demos/screenshots/` — 实机截图。
- `scripts/` — `download_models.py`、`start_service.ps1`、`fetch_runtime.ps1`、`build_pascal_demo.ps1`、`run_caption_demos.ps1`。
- `requirements/worker-ofa-py311.txt` — worker 依赖锁定；`tests/` — Python 冒烟脚本；`source-data/demo/` — 脱敏后的实测证据；`docs/` — API、模型、依赖、构建运行、Demo、UI 设计文档。

## 文档

- `docs/API.md` — 服务身份、协议、每个 `caption.*` 方法、参数、返回与错误码。
- `docs/MODELS.md` — ModelScope 仓库、上游项目、许可、大小与主权重 SHA-256。
- `docs/DEPENDENCIES.md` — worker 包、Pascal 工具链、运行时 DLL 与数据根目录布局。
- `docs/BUILD_AND_RUN.md` — 本地搭建、启动服务、冒烟与 Pascal 编译的分步说明。
- `docs/DEMOS.md`、`demos/README.md`、`demos/LEDGER.md` — 9 个 Demo 的用途、点击路径、`--auto` 开关、截图与实跑台账。
- `docs/UI_DESIGN.md` — 8 个窗口的窗体清单、尺寸、字体、配色、主题、点击路径与截图清单。
- `clients/pascal/README.md` — Pascal 客户端分层与代码示例；`PLATFORM_COMPATIBILITY.md` — 已验证与未验证组合；`llms.txt` — 机器可读摘要。

## 许可与法律风险清单

- **项目代码与文档**：Apache License 2.0（`LICENSE`）。不需要单独的 CLA。
- **模型权重不进 Git**：从公开的 ModelScope 镜像（`PassByYou888/*`）下载，用户按上游许可使用；再分发须保留上游许可与署名。
- **OFA**：Apache-2.0，全文见 `LICENSES/OFA-Apache-2.0.txt`。上游 OFA 仓库不随仓分发，搭建时克隆到 `${CAPTION_LAB_ROOT}/repos/OFA`（Apache-2.0）；`src/captionlf/workers/_ofa_compat.py` 是本项目自写的推理专用兼容层（只实现 OFA 描述推理用到的一小部分 fairseq 公共接口，未拷贝 fairseq 源码）。
- **LingoFuse 绑定与 DLL 运行时**：MIT（`LICENSES/lingofuse-MIT.txt`）；DLL 二进制不在仓内分发；mimalloc 为 MIT。
- **PyTorch、Transformers、timm、einops 等 Python 包**：由用户从官方发行渠道安装，不在仓内打包，各自保留许可与署名义务。
- **Pascal 工具链**：Lazarus/FPC 不在仓内分发；`demos/pascal/zcore` 随仓自带 Z 核心库源码，按其上游许可使用。
- **Demo 照片**：两张真实照片，Pexels License（可免费使用，署名见 `demos/README.md`）；没有用 AI 生成图冒充真实场景。
- **合规提示**：本仓不含 GPLv3 引擎二进制与模型权重；模型与运行时许可均为宽松许可。商用再分发前请复核上游模型页与已安装 Python 包，保留 `THIRD_PARTY_NOTICES.md` 列出的全部署名与许可文本。

## 项目依赖

- **Python 控制进程**：仅标准库（Python 3.10+，本机用 3.14 验证），加 `vendor/lingofuse` 绑定。
- **Python worker 环境**（`envs` 目录，Python 3.11 x64）：`requirements/worker-ofa-py311.txt` 锁定版本，要点：
  - `torch==2.16.0`（CPU wheel 已验证）与 `torchvision==0.29.2`、`transformers==4.46.3`、`timm==1.0.32`、`einops==0.8.2`
  - `ftfy==6.0.3`、`zhconv==1.4.3`、`omegaconf==2.3.1`、`hydra-core==1.3.8`、`numpy==2.4.6`、`pillow==13.0.0`
  - 上游 OFA 源码在 `${CAPTION_LAB_ROOT}/repos/OFA`（不进仓）；`src/captionlf/workers/_ofa_compat.py` 提供最小 fairseq 兼容接口，不需要 fairseq wheel 或 Cython 构建。
- **LingoFuse 运行时**：`LingoFuse64.dll`、`z_ipc_64.dll`、`mimalloc64.dll`、`mimalloc-redirect.dll`（`deploy/` 与 `demos/pascal/Binary/`，不进 Git）。
- **Pascal 工具链**：Lazarus 2.x + FPC 3.2.2（x86-64）；窗口使用 LCL，随仓 `demos/pascal/zcore` 与 `clients/pascal/lf`。
- **相关项目**：多引擎母仓 zCaption-LF（GitHub `PassByYou888/zCaption-LF`）；同协议的单后端兄弟仓 zCaption-Florence2 / zCaption-BLIP / zCaption-OFA / zCaption-mPLUG，接口一致、同一时刻只跑一个家族服务。

## 技术体系构成

- **S17 AI 系统** — OFA 图像描述模型集成、模型清单与校验、单 worker 进程监管与 `caption.caption` 推理能力（中文）。
- **S07 跨语言 RPC 与分布式系统** — LingoFuse 服务（App `Caption`，endpoint `ipc:caption`）、JSON 信封协议、Pascal 客户端单元与“附着或自启”服务管理器。
- **S13 桌面 GUI 工程（Lazarus/FPC LCL）** — 8 个以 `.lfm` 设计文件驱动的差异化窗口与主题单元 `CaptionGui.Theme.pas`（Lantern Vermilion）。

## 代码量统计

只统计仓内非生成、非文档、非图片的源码文件（`.py` / `.pas` / `.lpr` / `.lfm` / `.ps1` / `.sh` / `.bat`）；不含 `Binary`、`Temp`、`logs`、`deploy`、`docs`、`source-data`、`LICENSES` 与图片、JSON 清单。物理行 = 文件总行数；代码行 = 去掉空行与纯注释行；`.lpi` 项目描述文件不计代码行。合计含随仓自带的 `vendor/lingofuse/` 绑定与 `demos/pascal/zcore/` Z 核心库；自有文件口径为去掉 `vendor/`。

- 合计：174 个代码文件，212,167 物理行，184,088 代码行，7,036,797 字节。
- Python：56 个文件，25,278 物理行，18,827 代码行。
- Pascal：113 个文件，186,646 物理行，165,058 代码行。
- PowerShell：4 个文件，239 物理行，199 代码行。
- Shell：1 个文件，4 物理行，4 代码行。
- 自有文件口径（不含 `vendor/lingofuse/`，仍含 `demos/pascal/zcore/`）：131 个文件，189,372 物理行，167,357 代码行。

## AI 重生成成本假设估算

这是“假设用大语言模型从零重新生成以上已跟踪代码”的估算，不代表实际发生费用，也不代表代码全部由 AI 生成。沿用保守复核口径：读代码按 20 倍输入 token 计，生成按 8 倍输出 token 计（含重试与复核）。

- 源码体积 7,036,797 字节 → 源码 token 约 2,104,705（字节 × 0.2991）。
- 工程输入 2,104,705 × 20 = 42,094,100 tokens；输出 2,104,705 × 8 = 16,837,640 tokens。
- 低价编程套餐价位（DeepSeek 风格，输入 ¥9 / 输出 ¥27 每百万 token）：约 ¥833。
- 高端前沿模型价位（Claude/GPT 风格，输入 $2 / 输出 $10 每百万 token，汇率 7.1）：约 $252.56（¥1793）。
- 换算约 14031 秒的 AI 输出（按 1,200 token/s），另加读 prompt、搭环境、编译调试与多轮验证。

除重生成外，真实项目还花了人工复核、环境搭建、模型下载、CPU 基准与多轮编译修改，这些不在估算内。

## Demo 列表与实机截图

相册说明 AlbumLab、描述词板 WordBoard（中文按双字词统计）、同图双模型对比 Compare（ofa-cn-base 对 5.4 GB 的 ofa-cn-large）等 8 个窗口围绕“朱砂灯笼 + 中文相册文案”展开。 全部用 Lazarus + FPC + LCL 编写，每个窗口都有同名 `.lfm` 设计文件（`object ... end` 文本格式）与 `.pas` 成对实现，正文 ≥12pt（`Font.Height=-16`），顶部写明用途与点击路径。默认示例图为 `demos/assets/park_dog.jpg`（Pexels 7210524 by Blue Bird，1280x853）；截图为 Demo 在真实推理后自截的客户区。

**1820 · 控制台 CLI** — 不带窗口的命令行工具：读一张图、调本仓模型、打印描述与耗时，写 `_result.json` 与 `_run.log`。实跑输出：`带着狗狗去旅行`。

**1821 · Studio** — 本仓库主工作台，把一张图片直接变成一句话描述（纯图像描述模型即时输出，不经过大语言模型）。 实跑：`带着狗狗去旅行`

![_1821_OFA_Studio](demos/screenshots/1821_ofa_studio.png)

**1822 · AlbumLab** — 把一个图片目录批量描述后自动编写成一份 Markdown 相册说明（每图一节：图名、引用链接、描述、耗时）。 实跑：`带着狗狗去旅行`

![_1822_OFA_AlbumLab](demos/screenshots/1822_ofa_albumlab.png)

**1823 · Batch** — 对目录内所有图片批量生成一句话描述，汇总为表格便于导出核对。 实跑：`带着狗狗去旅行`

![_1823_OFA_Batch](demos/screenshots/1823_ofa_batch.png)

**1824 · Compare** — 同一张图片交给本仓全部模型（每个模型各跑一次 caption）并排对比描述差异。 实跑：`带着狗狗去旅行`

![_1824_OFA_Compare](demos/screenshots/1824_ofa_compare.png)

**1825 · Gallery** — 把图片目录当作小图库浏览，逐张查看原图并即时生成描述。 实跑：`带着狗狗去旅行`

![_1825_OFA_Gallery](demos/screenshots/1825_ofa_gallery.png)

**1826 · Diag** — 一键体检本仓服务——服务信息、协议版本、默认模型、模型清单与就绪状态，并做一次真实描述探针。 实跑：`带着狗狗去旅行`

![_1826_OFA_Diag](demos/screenshots/1826_ofa_diag.png)

**1827 · WordBoard** — 批量描述后把每句描述拆成词条（英文按单词、中文按双字词）统计频次，生成可复用的“描述词板”。 实跑：`带着狗狗去旅行`

![_1827_OFA_WordBoard](demos/screenshots/1827_ofa_wordboard.png)

**1828 · FastSnap** — 把“图进句出”的即时感放大——大字号展示当前图片的一句话描述，可逐张 [下一张] 或一键 [连拍全部]。 实跑：`带着狗狗去旅行`

![_1828_OFA_FastSnap](demos/screenshots/1828_ofa_fastsnap.png)

## 关于作者

**老张（QQ: 600585）** — 独立开发者，Z 系列开源工具。

- QQ: 600585
- GitHub: [PassByYou888](https://github.com/PassByYou888)
- ModelScope: [PassByYou888](https://www.modelscope.cn/models/PassByYou888)
