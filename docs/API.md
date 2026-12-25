# zCaption-OFA API Reference (Protocol v1)

The service registers in LingoFuse as App `Caption` on endpoint `ipc:caption` (both configurable in `config/service.json`). Every call transports UTF-8 JSON text through the LingoFuse data handle; the Python binding uses `write_json` / `read_json`, the Pascal client uses `WriteStringBytes` / `ReadStringBytes`.

## Request and response envelope

Request body:

```json
{"v": 1, "seq": 7, "data": {"model": "ofa-cn-base", "image": "demos/assets/park_dog.jpg", "task": "caption"}}
```

`v` and `seq` are optional. A bare parameter object is also accepted; the service detects the `data` key to distinguish the two forms.

Success envelope:

```json
{"ok": true, "v": 1, "api": "caption.caption", "data": {"caption": "...", "model": "ofa-cn-base", "task": "caption", "device": "cpu", "elapsed_ms": 2500.0, "wall_ms": 2600.0, "image_width": 1280, "image_height": 853, "max_new_tokens": 40}, "meta": {"elapsed_ms": 2603.1, "uid": "...", "ts": 1797949941, "api": "caption.caption"}}
```

Failure envelope:

```json
{"ok": false, "v": 1, "api": "caption.caption", "error": {"code": "IMAGE_NOT_FOUND", "message": "image not found: ..."}, "meta": {"elapsed_ms": 1.2, "uid": "", "ts": 1797949941, "api": "caption.caption"}}
```

`error.message` is safe to show to the user; `error.detail` (optional, truncated) is for operators.

## Methods

### caption.info

No parameters. Returns the service summary.

- `service` - `"zCaption-OFA"`
- `version` - service version string
- `protocol` - `1`
- `app` - LingoFuse application name (`"Caption"`)
- `default_model` - `"ofa-cn-base"`
- `models_total` - number of configured model entries (2)
- `models_ready` - model ids whose worker is currently loaded
- `uptime_s`, `caption_count`, `fail_count` - runtime counters
- `python` - worker host Python version string

### caption.health

Same fields as `caption.info`, plus `models`: an object keyed by model id with the status row of each model (see `caption.list_models`).

### caption.list_models

No parameters. Returns `{"models": [...], "default": "ofa-cn-base"}`. Each row contains:

- `id` - `ofa-cn-base`, `ofa-cn-large`
- `title`, `upstream`, `license`, `languages`, `tasks`, `device`, `notes`
- `enabled` - whether the model is allowed to run
- `python_ok` - worker Python path exists
- `model_ok` - all required model files are present
- `running` - worker process is alive
- `status` - one of `ready`, `stopped`, `disabled`, `python_missing`, `model_incomplete`
- `load_s` - worker load time in seconds when running, otherwise `null`

### caption.caption

Parameters:

- `image` (required, string) - path to a local image readable by Pillow (JPEG, PNG, BMP, WEBP, ...). Relative paths are resolved against the service working directory.
- `model` (optional, string) - model id or alias; defaults to `default_model` (`ofa-cn-base`).
- `task` (optional, string) - `caption` (default). This family supports `caption` only; any other task returns `UNSUPPORTED_TASK`..
- `max_new_tokens` (optional, integer) - output length cap clamped to 8..512; defaults come from `config/service.json`.

Result `data` fields:

- `caption` - the generated sentence(s), Chinese
- `model`, `task`, `device` - resolved values (`device` is `cpu` in verified runs)
- `elapsed_ms` - model inference time inside the worker
- `wall_ms` - full service-side round trip, including a cold model load if this was the first call
- `image_width`, `image_height` - source image dimensions
- `max_new_tokens` - effective cap

Model aliases in this repository: ofa-cn-base: ofa-cn; ofa-cn-large: ofa-cn-large-zh.

If a model worker is stopped, the service starts it on demand; the first call includes model loading time. `ofa-cn-base` is preloaded when the service starts.

### caption.ping

Returns `{"pong": true, "uptime_s": <number>}`.

### caption.bye

Parameters: optional `reason`. Releases the caller's LingoFuse handle; the service keeps running.

### caption.shutdown

Parameters: optional `reason`. Stops all model workers and exits the service process. Treat the connection closing as success; Pascal `TCaptionClient.Shutdown` ignores the post-shutdown transport error.

## Error codes

- `BAD_REQUEST` - malformed JSON, wrong parameter type
- `UNKNOWN_API` - unknown method name
- `UNKNOWN_MODEL` - model id/alias not found
- `MODEL_DISABLED` - model exists but `enabled: false` in a custom configuration
- `MODEL_NOT_READY` - worker exists but cannot accept calls yet
- `MODEL_MISSING` - required model files are absent from the model directory
- `MODEL_LOAD_FAILED` - worker failed to start or the model failed to load
- `IMAGE_EMPTY` - missing or empty `image` parameter
- `IMAGE_NOT_FOUND` - path does not exist or cannot be stat-ed
- `IMAGE_TOO_LARGE` - file size exceeds `max_image_bytes` (default 33,554,432 bytes)
- `IMAGE_UNREADABLE` - zero-byte file or Pillow cannot decode the image
- `UNSUPPORTED_TASK` - task not supported by the selected model
- `INFERENCE_FAILED` - model execution failed, including out-of-memory
- `INTERNAL` - unhandled service error

## Pascal client mapping

- `TCaptionClient.Info` -> `caption.info`
- `TCaptionClient.ListModels` -> `caption.list_models`
- `TCaptionClient.Caption(ImagePath, Model, Task, MaxNewTokens)` -> `caption.caption`, returns `TCAPTIONResult`
- `TCaptionFacade.Describe(ImagePath, Model, Task)` -> one call returning the caption text; empty text on failure, error text in `LastMessage`
- `TCaptionFacade.EnsureService` -> attaches to an existing `ipc:caption` service or launches `caption_lf_service.py` using `config/service.json`, then waits for readiness
- `TCaptionFacade.Models` -> `caption.list_models` as `TCAPTIONModelList`

See `clients/pascal/README.md` for unit layering and a code example.
