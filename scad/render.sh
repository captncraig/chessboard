#!/usr/bin/env bash
# Render every printable part into scad/out/ as colour 3MF (for printing)
# and binary STL (for viewing on GitHub).
#
# Needs a recent OpenSCAD development snapshot (for --backend=manifold and lazy-union).
#   OPENSCAD=openscad-nightly scad/render.sh
# Override flags/formats for other versions, e.g. the 2021 release:
#   OPENSCAD_FLAGS="" FORMATS="stl" scad/render.sh
set -euo pipefail
cd "$(dirname "$0")"

OPENSCAD=${OPENSCAD:-openscad}
read -r -a FLAGS <<< "${OPENSCAD_FLAGS---backend=manifold --enable=lazy-union}"
read -r -a FMTS <<< "${FORMATS:-3mf stl}"
OUT=out
mkdir -p "$OUT"

render() {
  local name=$1 file=$2; shift 2
  for fmt in "${FMTS[@]}"; do
    local extra=()
    [ "$fmt" = stl ] && extra=(--export-format binstl)
    echo "== $name.$fmt"
    "$OPENSCAD" -q "${FLAGS[@]}" "$@" "${extra[@]}" -o "$OUT/$name.$fmt" "$file"
    # give each colour its own material and filament slot, so slicers load it in colour
    # (an if, not "[ ] && ...": that returns 1 for stl, which ends render() and set -e stops the script)
    if [ "$fmt" = 3mf ]; then python3 tools/color3mf.py "$OUT/$name.3mf"; fi
  done
}

render frame_quarter frame.scad

for i in 0 1 2 3; do
  render "border_corner_$i" border.scad -D "piece=$i"
  render "border_side_$i" border.scad -D "piece=$((i + 4))"
done

for part in shell base; do
  render "controller_$part" controller.scad -D "part=\"$part\""
done

for part in cap_light cap_dark; do
  render "$part" caps.scad -D "part=\"$part\""
done
