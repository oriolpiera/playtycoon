#!/usr/bin/env python3
"""Generate opaque square app logo / icon concepts with the local ComfyUI server.

Same FLUX.2 [klein] 4B GGUF backbone as generate_assets.py, but the logo
workflow keeps the full-bleed background (no BiRefNet cutout) so the result
works as a launcher icon.

Examples:
  ~/src/ComfyUI/.venv/bin/python tools/art/generate_logo.py \
    --prompt "a golden coin with an embossed joystick next to a tiny striped-awning shop" \
    --name coin_shop --seed 42
"""

from __future__ import annotations

import argparse
import json
import sys
import time
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(SCRIPT_DIR))

from generate_assets import (  # noqa: E402
    DEFAULT_COMFY_DIR,
    REPO_ROOT,
    build_workflow,
    find_output_image,
    queue_and_wait,
    server_ready,
    slugify,
)

DEFAULT_LOGO_WORKFLOW = SCRIPT_DIR / "workflow_logo_api.json"
DEFAULT_OUTDIR = REPO_ROOT / "assets" / "logo"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--prompt", required=True, help="Logo emblem description (text is banned by the template)")
    parser.add_argument("--name", help="Output file stem (default: slug of the prompt)")
    parser.add_argument("--outdir", type=Path, default=DEFAULT_OUTDIR)
    parser.add_argument("--workflow", type=Path, default=DEFAULT_LOGO_WORKFLOW)
    parser.add_argument("--server", default="http://127.0.0.1:8188")
    parser.add_argument("--comfy-dir", type=Path, default=DEFAULT_COMFY_DIR)
    parser.add_argument("--comfy-output", type=Path, default=None)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--variations", type=int, default=1)
    parser.add_argument("--size", type=int, default=1024)
    parser.add_argument("--steps", type=int, default=None)
    parser.add_argument("--timeout", type=float, default=3600.0)
    args = parser.parse_args()

    if not server_ready(args.server.rstrip("/")):
        raise SystemExit(f"No ComfyUI server at {args.server}. Start one first (tools/art/generate_assets.py --launch).")

    args.outdir = args.outdir.expanduser().resolve()
    args.outdir.mkdir(parents=True, exist_ok=True)
    comfy_output = (args.comfy_output or (args.comfy_dir.expanduser() / "output")).expanduser().resolve()
    template = json.loads(args.workflow.read_text(encoding="utf-8"))
    name = args.name or slugify(args.prompt)

    failures = 0
    for variation in range(args.variations):
        seed = args.seed + variation
        suffix = "" if args.variations == 1 else f"_v{variation}"
        stem = f"{name}{suffix}"
        print(f"\n[logo] {stem} (seed {seed}, {args.size}px): {args.prompt}", flush=True)
        wf = build_workflow(template, args.prompt, seed, stem, args.size, args)
        started = time.time()
        entry = queue_and_wait(args.server.rstrip("/"), wf, args.timeout)
        image_info = find_output_image(entry)
        raw_path = comfy_output / image_info.get("subfolder", "") / image_info["filename"]
        if not raw_path.is_file():
            raise RuntimeError(f"ComfyUI reported {raw_path} but the file is missing")
        dest = args.outdir / f"{stem}.png"
        dest.write_bytes(raw_path.read_bytes())
        print(f"[done] {dest} in {time.time() - started:.1f}s", flush=True)
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
