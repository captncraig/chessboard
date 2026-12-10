#!/usr/bin/env python3
"""Make OpenSCAD's colour 3MFs load in colour in slicers.

OpenSCAD (lazy-union) writes each top-level color() as its own object, but it records the colour
only per triangle; every object points at the "Default" material, and slicers ignore per-triangle
colours. This rewrites each 3MF in place so that each object:
  - points at its own colour,
  - is named after it (dark, white, diffuser), and
  - is assigned a filament slot: dark = 1, white = 2, diffuser = 3, the same in every file,
    both for PrusaSlicer (Metadata/Slic3r_PE_model.config) and for Bambu Studio / OrcaSlicer
    (Metadata/model_settings.config).

Usage: color3mf.py file.3mf [...]
"""
import re
import sys
import zipfile
from collections import Counter
from xml.sax.saxutils import quoteattr

# OpenSCAD colour (as written in the 3MF) -> (name, filament slot)
PALETTE = {
    "#222222FF": ("dark", 1),
    "#FFFFFFFF": ("white", 2),
    "#ADD8E699": ("diffuser", 3),
}
MODEL = "3D/3dmodel.model"


def process(path):
    with zipfile.ZipFile(path) as z:
        files = {n: z.read(n) for n in z.namelist()}
    model = files[MODEL].decode()

    bases = re.findall(r'<base name="[^"]*" displaycolor="([^"]+)"\s*/>', model)
    objects = []  # (id, name, slot, triangles)

    def fix_object(m):
        head, body = m.group(1), m.group(2)
        oid = re.search(r'\bid="(\d+)"', head).group(1)
        idx = Counter(re.findall(r'<triangle [^>]*?\bp1="(\d+)"', body)).most_common(1)
        idx = int(idx[0][0]) if idx else 0
        colour = bases[idx].upper()
        if colour not in PALETTE:
            sys.exit(f"{path}: object {oid} has colour {colour}, not in PALETTE")
        name, slot = PALETTE[colour]
        objects.append((oid, name, slot, body.count("<triangle ")))
        head = re.sub(r'\bname="[^"]*"', f"name={quoteattr(name)}", head)
        head = re.sub(r'\bpindex="\d+"', f'pindex="{idx}"', head)
        return head + body + "</object>"

    model = re.sub(r"(<object [^>]*>)(.*?)</object>", fix_object, model, flags=re.S)
    if not objects:
        sys.exit(f"{path}: no objects")

    prusa = ['<?xml version="1.0" encoding="UTF-8"?>', "<config>"]
    bambu = ['<?xml version="1.0" encoding="UTF-8"?>', "<config>"]
    for oid, name, slot, ntri in objects:
        prusa += [
            f'  <object id="{oid}" instances_count="1">',
            f'    <metadata type="object" key="name" value="{name}"/>',
            f'    <metadata type="object" key="extruder" value="{slot}"/>',
            f'    <volume firstid="0" lastid="{ntri - 1}">',
            f'      <metadata type="volume" key="name" value="{name}"/>',
            '      <metadata type="volume" key="volume_type" value="ModelPart"/>',
            "    </volume>",
            "  </object>",
        ]
        bambu += [
            f'  <object id="{oid}">',
            f'    <metadata key="name" value="{name}"/>',
            f'    <metadata key="extruder" value="{slot}"/>',
            "  </object>",
        ]
    prusa.append("</config>")
    bambu.append("</config>")

    files[MODEL] = model.encode()
    files["Metadata/Slic3r_PE_model.config"] = "\n".join(prusa).encode()
    files["Metadata/model_settings.config"] = "\n".join(bambu).encode()
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for n, data in files.items():
            z.writestr(n, data)
    print(f"{path}: " + ", ".join(f"{name} -> slot {slot}" for _, name, slot, _ in objects))


if __name__ == "__main__":
    for p in sys.argv[1:]:
        process(p)
