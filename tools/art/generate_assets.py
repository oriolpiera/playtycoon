#!/usr/bin/env python3
"""Batch-generate farm tycoon game assets with a local ComfyUI server.

Pipeline (see workflow_tycoon_api.json):
  FLUX.2 [klein] 4B GGUF (Apache 2.0) + Qwen3-4B text encoder -> image
  BiRefNet (MIT) native ComfyUI background removal -> RGBA PNG
  Pillow auto-crop with a safety margin -> output_godot/<name>.png

The distilled model runs at CFG 1.0 (single positive condition), so a negative
prompt has no effect. Keep exclusions inside the positive prompt instead.

Examples:
  python generate_assets.py --prompt "a small colorful burger stand with a giant burger sign on the roof" --name burger_stand
  python generate_assets.py --list assets.txt --outdir ../../output_godot
  python generate_assets.py --list assets.txt --launch --seed 42 --variations 2

Requires Pillow. The ComfyUI venv python already provides it:
  ~/src/ComfyUI/.venv/bin/python tools/art/generate_assets.py ...
"""

from __future__ import annotations

import argparse
import copy
import json
import os
import re
import signal
import subprocess
import sys
import time
import urllib.error
import urllib.request
import uuid
from pathlib import Path

from PIL import Image

SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
DEFAULT_WORKFLOW = SCRIPT_DIR / "workflow_tycoon_api.json"
DEFAULT_OUTDIR = REPO_ROOT / "output_godot"
DEFAULT_COMFY_DIR = Path(os.environ.get("COMFYUI_DIR", Path.home() / "src" / "ComfyUI"))
DEFAULT_MARGIN = 16

# Documented negative prompt. Ignored by the distilled model at CFG 1.0, kept
# here as the reference for any future CFG>1 / base-model workflow.
NEGATIVE_PROMPT = (
    "blurry, realistic photo, dark, gritty, complex background, floor grid, "
    "drop shadow, cropped, cut off, watermark, text, low poly jagged edges"
)


def http_json(url: str, payload: dict | None = None, timeout: float = 10.0):
    data = None
    headers = {}
    if payload is not None:
        data = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def server_ready(server: str) -> bool:
    try:
        http_json(f"{server}/api/system_stats", timeout=2.0)
        return True
    except (urllib.error.URLError, OSError, TimeoutError, ValueError):
        return False


def start_server(args) -> subprocess.Popen:
    comfy_dir = args.comfy_dir.expanduser().resolve()
    main_py = comfy_dir / "main.py"
    if not main_py.is_file():
        raise SystemExit(f"ComfyUI not found at {comfy_dir} (set --comfy-dir or COMFYUI_DIR)")
    python = args.comfy_python or (comfy_dir / ".venv" / "bin" / "python")
    log_path = args.outdir / ".comfyui.log"
    log_path.parent.mkdir(parents=True, exist_ok=True)
    log_file = open(log_path, "ab")
    cmd = [
        str(python),
        str(main_py),
        "--listen",
        "127.0.0.1",
        "--port",
        str(args.port),
        "--disable-auto-launch",
    ]
    if args.device == "cpu":
        cmd.append("--cpu")
    print(f"[comfy] launching: {' '.join(cmd)} (log: {log_path})")
    proc = subprocess.Popen(cmd, cwd=str(comfy_dir), stdout=log_file, stderr=subprocess.STDOUT)
    deadline = time.time() + args.startup_timeout
    while time.time() < deadline:
        if proc.poll() is not None:
            raise SystemExit(f"ComfyUI exited early (code {proc.returncode}); see {log_path}")
        if server_ready(args.server):
            print("[comfy] server is ready")
            return proc
        time.sleep(2)
    proc.terminate()
    raise SystemExit(f"ComfyUI did not become ready within {args.startup_timeout}s; see {log_path}")


def queue_and_wait(server: str, workflow: dict, timeout: float) -> dict:
    client_id = str(uuid.uuid4())
    body = {"prompt": workflow, "client_id": client_id}
    try:
        queued = http_json(f"{server}/api/prompt", body, timeout=30.0)
    except urllib.error.HTTPError as exc:
        details = exc.read().decode("utf-8", "replace")
        raise RuntimeError(f"ComfyUI rejected the workflow: HTTP {exc.code}: {details}") from exc
    prompt_id = queued["prompt_id"]
    started = time.time()
    while time.time() - started < timeout:
        try:
            history = http_json(f"{server}/api/history/{prompt_id}", timeout=30.0)
        except (urllib.error.URLError, OSError, TimeoutError):
            history = {}
        entry = history.get(prompt_id)
        if entry:
            status = entry.get("status", {})
            if status.get("status_str") == "error":
                raise RuntimeError(f"ComfyUI execution failed: {json.dumps(status.get('messages', []))}")
            if status.get("completed") or entry.get("outputs"):
                return entry
        time.sleep(2)
    raise RuntimeError(f"Timed out after {timeout}s waiting for prompt {prompt_id}")


def postprocess(raw_path: Path, dest: Path, margin: int) -> dict:
    img = Image.open(raw_path)
    has_alpha = img.mode in ("RGBA", "LA") or "transparency" in img.info
    if not has_alpha:
        raise RuntimeError(f"BiRefNet output has no alpha channel ({raw_path})")
    img = img.convert("RGBA")
    alpha = img.getchannel("A")
    bbox = alpha.getbbox()
    if bbox is None:
        raise RuntimeError(f"Result image is fully transparent ({raw_path})")
    left = max(0, bbox[0] - margin)
    top = max(0, bbox[1] - margin)
    right = min(img.width, bbox[2] + margin)
    bottom = min(img.height, bbox[3] + margin)
    img = img.crop((left, top, right, bottom))
    dest.parent.mkdir(parents=True, exist_ok=True)
    img.save(dest, format="PNG")

    alpha = img.getchannel("A")
    hist = alpha.histogram()
    total = img.width * img.height
    transparent = sum(hist[:8]) / total
    opaque = sum(hist[248:]) / total
    corners = [
        alpha.getpixel((0, 0)),
        alpha.getpixel((img.width - 1, 0)),
        alpha.getpixel((0, img.height - 1)),
        alpha.getpixel((img.width - 1, img.height - 1)),
    ]
    # Residual near-white pixels that are still opaque: a rough white-background
    # residue indicator (not a hard failure; white assets are legitimate).
    pixels = img.load()
    near_white_opaque = 0
    opaque_count = 0
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = pixels[x, y]
            if a > 200:
                opaque_count += 1
                if r > 245 and g > 245 and b > 245:
                    near_white_opaque += 1
    return {
        "size": img.size,
        "source_size": Image.open(raw_path).size,
        "bbox": bbox,
        "transparent_ratio": round(transparent, 4),
        "opaque_ratio": round(opaque, 4),
        "corner_alpha": corners,
        "opaque_near_white_ratio": round(near_white_opaque / max(1, opaque_count), 4),
    }


def slugify(text: str) -> str:
    slug = re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")
    return slug[:48] or "asset"


def parse_assets_file(path: Path) -> list[tuple[str, str, int | None]]:
    """Parse assets.txt. Lines are 'name | description' or 'name | size | description'."""
    items = []
    for raw_line in path.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#"):
            continue
        parts = [part.strip() for part in line.split("|")]
        if len(parts) >= 3 and parts[1].isdigit():
            name, size, desc = parts[0], int(parts[1]), " | ".join(parts[2:])
        elif len(parts) == 2:
            name, size, desc = parts[0], None, parts[1]
        else:
            name, size, desc = slugify(line), None, line
        items.append((name, desc, size))
    return items


def build_workflow(template: dict, description: str, seed: int, name: str, size: int | None, args) -> dict:
    wf = copy.deepcopy(template)
    prompt_template = wf["4"]["inputs"]["text"]
    if "[ASSET_DESCRIPTION]" not in prompt_template:
        raise SystemExit("workflow node 4 text must contain [ASSET_DESCRIPTION]")
    wf["4"]["inputs"]["text"] = prompt_template.replace("[ASSET_DESCRIPTION]", description)
    wf["6"]["inputs"]["noise_seed"] = seed
    wf["16"]["inputs"]["filename_prefix"] = f"tycoon/{name}_s{seed}"
    wf["5"]["inputs"]["width"] = size
    wf["5"]["inputs"]["height"] = size
    wf["8"]["inputs"]["width"] = size
    wf["8"]["inputs"]["height"] = size
    if args.steps:
        wf["8"]["inputs"]["steps"] = args.steps
    return wf


def find_output_image(entry: dict) -> dict:
    for node_out in entry.get("outputs", {}).values():
        for image in node_out.get("images", []):
            return image
    raise RuntimeError(f"No image output in ComfyUI history entry: {json.dumps(entry)[:500]}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    src = parser.add_mutually_exclusive_group(required=True)
    src.add_argument("--prompt", help="Single asset description")
    src.add_argument("--list", type=Path, help="assets.txt file (lines: 'name | description', 'name | size | description' or just description)")
    parser.add_argument("--name", help="Output file stem for --prompt (default: slug of description)")
    parser.add_argument("--outdir", type=Path, default=DEFAULT_OUTDIR)
    parser.add_argument("--workflow", type=Path, default=DEFAULT_WORKFLOW)
    parser.add_argument("--server", default=None, help="ComfyUI server URL (default: http://127.0.0.1:<port>)")
    parser.add_argument("--port", type=int, default=8188)
    parser.add_argument("--launch", action="store_true", help="Start local ComfyUI headless if not already running")
    parser.add_argument("--comfy-dir", type=Path, default=DEFAULT_COMFY_DIR)
    parser.add_argument("--comfy-python", type=Path, default=None)
    parser.add_argument("--comfy-output", type=Path, default=None,
                        help="ComfyUI output dir (default: <comfy-dir>/output; used when attaching to a running server)")
    parser.add_argument("--device", choices=["cpu", "gpu"], default="cpu", help="Device passed to ComfyUI when --launch is used")
    parser.add_argument("--seed", type=int, default=42, help="Base seed")
    parser.add_argument("--variations", type=int, default=1, help="Number of seeds per asset (seed + i)")
    parser.add_argument("--size", type=int, default=None, help="Override square resolution (default: 1024 from workflow)")
    parser.add_argument("--steps", type=int, default=None, help="Override steps (default: 4 from workflow)")
    parser.add_argument("--margin", type=int, default=DEFAULT_MARGIN, help="Safety margin in px around the alpha bbox")
    parser.add_argument("--timeout", type=float, default=3600.0, help="Per-asset timeout in seconds")
    parser.add_argument("--startup-timeout", type=float, default=240.0)
    parser.add_argument("--keep-server", action="store_true", help="Leave a server started with --launch running on exit")
    args = parser.parse_args()

    args.outdir = args.outdir.expanduser().resolve()
    args.outdir.mkdir(parents=True, exist_ok=True)
    if args.server is None:
        args.server = f"http://127.0.0.1:{args.port}"
    args.server = args.server.rstrip("/")
    if args.comfy_output is None:
        args.comfy_output = args.comfy_dir.expanduser() / "output"
    args.comfy_output = args.comfy_output.expanduser().resolve()

    template = json.loads(args.workflow.read_text(encoding="utf-8"))
    default_size = template["5"]["inputs"]["width"]
    if args.size:
        default_size = args.size
    if args.prompt:
        assets = [(args.name or slugify(args.prompt), args.prompt, None)]
    else:
        assets = parse_assets_file(args.list.expanduser())
    if not assets:
        raise SystemExit("No assets to generate")

    proc = None
    if not server_ready(args.server):
        if not args.launch:
            raise SystemExit(
                f"No ComfyUI server at {args.server}. Start one or pass --launch (CPU mode by default)."
            )
        proc = start_server(args)

    failures = 0
    try:
        for name, description, asset_size in assets:
            for variation in range(args.variations):
                seed = args.seed + variation
                suffix = "" if args.variations == 1 else f"_v{variation}"
                stem = f"{name}{suffix}"
                size = args.size or asset_size or default_size
                print(f"\n[asset] {stem} (seed {seed}, {size}px): {description}", flush=True)
                wf = build_workflow(template, description, seed, stem, size, args)
                started = time.time()
                entry = queue_and_wait(args.server, wf, args.timeout)
                image_info = find_output_image(entry)
                raw_path = args.comfy_output / image_info.get("subfolder", "") / image_info["filename"]
                if not raw_path.is_file():
                    raise RuntimeError(f"ComfyUI reported {raw_path} but the file is missing")
                elapsed = time.time() - started
                dest = args.outdir / f"{stem}.png"
                stats = postprocess(raw_path, dest, args.margin)
                print(
                    f"[done] {dest} in {elapsed:.1f}s | size={stats['size'][0]}x{stats['size'][1]} "
                    f"| transparent={stats['transparent_ratio']:.1%} | opaque={stats['opaque_ratio']:.1%} "
                    f"| corner_alpha={stats['corner_alpha']} | opaque_near_white={stats['opaque_near_white_ratio']:.1%}"
                )
                if min(stats["corner_alpha"]) > 8:
                    print("[warn] corner alpha is not transparent; background removal may have failed")
                    failures += 1
                if stats["transparent_ratio"] < 0.02:
                    print("[warn] almost no transparent pixels; background removal may have failed")
                    failures += 1
    finally:
        if proc is not None and not args.keep_server:
            proc.send_signal(signal.SIGTERM)
            try:
                proc.wait(timeout=15)
            except subprocess.TimeoutExpired:
                proc.kill()
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
