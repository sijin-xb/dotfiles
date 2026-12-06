#!/bin/bash
set -u
exec </dev/null

STATE="$HOME/.cache/we-layerd-matugen"
DMS_STATE="$HOME/.cache/DankMaterialShell"
DMS_CONFIG="$HOME/.config/dms"
mkdir -p "$STATE"

SOURCE="${WE_LAYERD_SOURCE:-}"
[[ -n "$SOURCE" && -d "$SOURCE" ]] || exit 0

PROJECT="$SOURCE/project.json"
[[ -f "$PROJECT" ]] || exit 0

FILE_NAME="$(python3 -I -c 'import json,sys;print(json.load(open(sys.argv[1])).get("file",""))' "$PROJECT" 2>/dev/null)"
[[ -n "$FILE_NAME" ]] || exit 0

MEDIA_PATH="$SOURCE/$FILE_NAME"
CACHE_DIR="$STATE/frames"
mkdir -p "$CACHE_DIR"

case "${FILE_NAME,,}" in
    *.mp4|*.webm|*.mkv|*.mov|*.avi|*.m4v)
        [[ -f "$MEDIA_PATH" ]] || exit 0
        KEY="$(printf '%s' "$MEDIA_PATH" | md5sum | cut -d' ' -f1)"
        FRAME="$CACHE_DIR/$KEY.jpg"
        STAMP="$CACHE_DIR/$KEY.stamp"
        mtime="$(stat -c '%Y' "$MEDIA_PATH" 2>/dev/null || echo 0)"
        if [[ ! -f "$FRAME" || ! -f "$STAMP" || "$(cat "$STAMP" 2>/dev/null)" != "$mtime" ]]; then
            dur="$(ffprobe -v error -select_streams v:0 -show_entries format=duration -of csv=p=0 "$MEDIA_PATH" 2>/dev/null)"
            [[ -n "$dur" ]] || exit 0
            scratch="$(mktemp -d "$CACHE_DIR/.pick.XXXXXX")" || exit 0
            trap 'rm -rf "$scratch"' EXIT
            picked="$(MEDIA_PATH="$MEDIA_PATH" DUR="$dur" OUT="$scratch" python3 -I /dev/stdin <<'PY'
import os
import subprocess
from PIL import Image
import numpy as np

media = os.environ["MEDIA_PATH"]
dur = float(os.environ["DUR"])
out = os.environ["OUT"]

best = None
for i, p in enumerate([0.10, 0.25, 0.40, 0.55, 0.70, 0.85]):
    t = max(0.0, min(dur * p, max(0.0, dur - 0.15)))
    small = os.path.join(out, "s%d.jpg" % i)
    full = os.path.join(out, "f%d.jpg" % i)
    for path, scale, q in ((small, 64, 5), (full, 512, 2)):
        subprocess.run(
            ["ffmpeg", "-v", "error", "-ss", "%.3f" % t, "-i", media,
             "-frames:v", "1", "-vf", "scale=%d:-1" % scale,
             "-q:v", str(q), "-y", path],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
    if not (os.path.exists(small) and os.path.exists(full)):
        continue
    arr = np.asarray(Image.open(small).convert("RGB")).astype(np.float64)
    score = arr.reshape(-1, 3).mean() + arr.reshape(-1, 3).std() * 0.5
    if best is None or score > best[0]:
        best = (score, full)

if best is None:
    raise SystemExit(1)
print(best[1])
PY
)"
            [[ -n "$picked" && -s "$picked" ]] || exit 0
            mv "$picked" "$FRAME"
            printf '%s' "$mtime" > "$STAMP"
        fi
        ;;
    *)
        FRAME=""
        for candidate in "$SOURCE/preview.jpg" "$SOURCE/preview.png" "$SOURCE/preview.gif"; do
            if [[ -f "$candidate" ]]; then
                FRAME="$candidate"
                break
            fi
        done
        if [[ -z "$FRAME" ]]; then
            FRAME="$(find "$SOURCE" -maxdepth 1 -type f \( -iname 'preview.*' -o -iname 'thumbnail.*' \) | head -n 1)"
        fi
        ;;
esac

[[ -n "${FRAME:-}" && -s "$FRAME" ]] || exit 0

LAST="$STATE/last_frame"
if [[ -f "$LAST" && "$(cat "$LAST")" == "$FRAME" ]]; then
    exit 0
fi

SHELL_DIR=""
for pid in $(pgrep -x dms 2>/dev/null); do
    candidate="$(tr '\0' '\n' < "/proc/$pid/cmdline" 2>/dev/null | sed -n 's#^-p ##p' | head -1)"
    if [[ -n "$candidate" && -d "$candidate" ]]; then
        SHELL_DIR="$candidate"
        break
    fi
done
if [[ -z "$SHELL_DIR" || ! -d "$SHELL_DIR" ]]; then
    for d in /run/user/"$(id -u)"/dms-shell/*/; do
        [[ -d "$d" ]] && SHELL_DIR="${d%/}" && break
    done
fi
[[ -n "${SHELL_DIR:-}" && -d "$SHELL_DIR" ]] || exit 0

SCHEME="$(python3 -I -c 'import json,sys
try: print(json.load(open(sys.argv[1])).get("matugenScheme") or "scheme-tonal-spot")
except Exception: print("scheme-tonal-spot")' "$DMS_CONFIG/settings.json" 2>/dev/null)"

command -v dms >/dev/null 2>&1 || exit 0

dms matugen generate --kind image --value "$FRAME" --mode dark \
    --state-dir "$DMS_STATE" --shell-dir "$SHELL_DIR" --config-dir "$DMS_CONFIG" \
    --matugen-type "${SCHEME:-scheme-tonal-spot}" >/dev/null 2>&1

SEED="$(python3 -I -c '
import json, sys
frame = sys.argv[1]
try:
    entries = json.load(open(sys.argv[2])).get("entries", {})
except Exception:
    sys.exit(0)
matched = [v.get("seed") for k, v in entries.items() if k.startswith(frame + "|")]
if not matched:
    matched = [v.get("seed") for v in sorted(entries.values(), key=lambda e: e.get("used", 0), reverse=True)]
for seed in matched:
    if seed:
        print(seed)
        break
' "$FRAME" "$DMS_STATE/matugen-seeds.json" 2>/dev/null)"

if [[ -n "$SEED" ]] && command -v matugen >/dev/null 2>&1; then
    matugen color hex "$SEED" -t "${SCHEME:-scheme-tonal-spot}" -m dark >/dev/null 2>&1
fi

printf '%s' "$FRAME" > "$LAST"
