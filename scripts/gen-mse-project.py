#!/usr/bin/env python3
# Spike: translate characters.json + anim_offsets.json into a
# Modular Sprite Editor v9 project (characters.mse.json, tracked -
# it becomes the source of truth for art data). One-off bootstrap -
# run from the repo root: python scripts/gen-mse-project.py
import json
import os
import struct
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
CHARS = os.path.join(ROOT, "godot", "assets", "characters")
OUT = os.path.join(CHARS, "characters.mse.json")


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    if head[:8] != b"\x89PNG\r\n\x1a\n" or head[12:16] != b"IHDR":
        raise ValueError("not a PNG: %s" % path)
    return struct.unpack(">II", head[16:24])


def merged_axes(char_cfg, overrides):
    # per anim: {frame_idx: [ax, ay]}; anim_offsets.json overrides
    # the table "axes" defaults (same merge as player_frames.gd).
    out = {}
    for name, a in char_cfg["anims"].items():
        axes = {}
        for fi, v in a.get("axes", {}).items():
            axes[int(fi)] = v
        for fi, v in overrides.get(name, {}).items():
            axes[int(fi)] = v
        out[name] = axes
    return out


def merged_boxes(char_cfg):
    # {kind: {key: rect}} char-level entries, then per-anim overlay.
    # Resolves to one rect per kind per step (frame key, else "default").
    char_boxes = {}
    for kind in ("hit", "hurt"):
        for fi, r in char_cfg.get(kind, {}).items():
            char_boxes.setdefault(kind, {})[fi] = r
    per_anim = {}
    for name, a in char_cfg["anims"].items():
        boxes = {}
        for kind in ("hit", "hurt"):
            merged = dict(char_boxes.get(kind, {}))
            for fi, r in a.get(kind, {}).items():
                merged[fi] = r
            boxes[kind] = merged
        per_anim[name] = boxes
    return per_anim


def box_for(boxes, kind, frame_idx):
    return boxes[kind].get(str(frame_idx), boxes[kind].get("default"))


def main():
    data = json.load(open(os.path.join(CHARS, "characters.json")))
    offs = json.load(open(os.path.join(CHARS, "anim_offsets.json")))

    proj = {
        "format_version": 9,
        "name": "Platform characters",
        "console": "megadrive",       # best-tested default; console exports unused
        "console_setup": "md_h40",
        "images": [], "palettes": [
            {"id": "pal_1", "name": "Palette 1", "colours": None, "cycles": []}],
        "palette_swaps": [],
        "modules": [], "frames": [], "animations": [],
        "timeline_scenes": [], "mappings": [],
        "collision_types": [
            {"id": "ctype_hit", "name": "Hit", "color": [255, 40, 40]},
            {"id": "ctype_hurt", "name": "Hurt", "color": [70, 130, 255]}],
        "point_types": [
            {"id": "ptype_muzzle", "name": "Muzzle", "color": [255, 220, 60]}],
        "event_types": [
            {"id": "evt_fire_projectile", "name": "fire_projectile",
             "color": [255, 140, 40]},
            {"id": "evt_melee_contact", "name": "melee_contact",
             "color": [255, 80, 80]}],
    }

    image_ids = {}   # strip path -> image id
    module_ids = {}  # (strip path, cell idx) -> module id

    for cid in data["order"]:
        cfg = data["characters"][cid]
        cw, ch = cfg["cell"]
        default_axis = [cw / 2, ch]
        axes = merged_axes(cfg, offs.get(cid, {}))
        boxes = merged_boxes(cfg)

        for anim_name, a in cfg["anims"].items():
            strip = a["strip"]
            png = os.path.join(CHARS, strip)
            w, h = png_size(png)
            if strip not in image_ids:
                img_id = "img_%s" % strip[:-4].replace("/", "_").replace("-", "_")
                proj["images"].append({
                    "id": img_id,
                    "file_path": os.path.relpath(png, os.path.dirname(OUT)).replace("\\", "/"),
                    "width": w, "height": h,
                    "transparent_color": None,
                    "palette_id": "pal_1"})
                image_ids[strip] = img_id
            img_id = image_ids[strip]

            n_cells = w // cw
            for ci in range(n_cells):
                key = (strip, ci)
                if key in module_ids:
                    continue
                mod_id = "mod_%s_%02d" % (img_id[4:], ci)
                proj["modules"].append({
                    "id": mod_id, "name": "%s %d" % (strip, ci),
                    "image_id": img_id,
                    "rect": [ci * cw, 0, cw, ch],
                    "pivot": [default_axis[0], default_axis[1]],
                    "type": "MD_IMAGE", "color": [255, 255, 255],
                    "rotated": False, "params": []})
                module_ids[key] = mod_id

            aframes = []
            for step, cell_i in enumerate(a["frames"]):
                frm_id = "frm_%s_%s_%02d" % (cid.replace("-", "_"), anim_name.replace("-", "_"), step)
                ax, ay = axes[anim_name].get(step, default_axis)
                pos = [cw / 2 - ax, ch - ay]
                fmod = {"id": "fmod_%s" % frm_id[4:], "ref_type": "module",
                        "ref_id": module_ids[(strip, cell_i)],
                        "position": pos, "flip_x": False, "flip_y": False,
                        "rotation_degrees": 0.0}
                crects = []
                for kind, type_id in (("hit", "ctype_hit"), ("hurt", "ctype_hurt")):
                    r = box_for(boxes[anim_name], kind, step)
                    if r is not None:
                        crects.append({
                            "id": "crect_%s_%s" % (frm_id[4:], kind),
                            "type_id": type_id,
                            "rect": [r[0], r[1], r[2] - r[0], r[3] - r[1]],
                            "role": ""})
                cpoints = []
                if cid == "hunter" and "shot_offset" in cfg and anim_name in ("attack", "crouch-shoot"):
                    cpoints.append({
                        "id": "pt_%s_muzzle" % frm_id[4:],
                        "type_id": "ptype_muzzle",
                        "x": cfg["shot_offset"][0], "y": cfg["shot_offset"][1],
                        "role": "muzzle"})
                proj["frames"].append({
                    "id": frm_id, "name": "%s.%s.%d" % (cid, anim_name, step + 1),
                    "fmodules": [fmod], "collision_rects": crects,
                    "control_points": cpoints, "group": cid,
                    "store_whole": False})
                ev = [{"type_id": "evt_%s" % m, "value": 0}
                      for m in ([a["events"][str(step)]] if str(step) in a.get("events", {}) else [])]
                aframes.append({"frame_id": frm_id, "duration_frames": 1,
                                "offset": [0, 0], "flip_x": False, "flip_y": False,
                                "rotation_degrees": 0.0, "events": ev})

            proj["animations"].append({
                "id": "anim_%s_%s" % (cid.replace("-", "_"), anim_name.replace("-", "_")),
                "name": "%s.%s" % (cid, anim_name),
                "group": cid,
                "playback_type": "loop" if a["loop"] else "forward",
                "loop_count": 0, "fps": a["fps"],
                "loop_start": 0, "next_animation_id": None,
                "aframes": aframes})

    with open(OUT, "w", newline="\n") as f:
        json.dump(proj, f, indent=2)
        f.write("\n")
    print("wrote %s: %d images, %d modules, %d frames, %d animations"
          % (OUT, len(proj["images"]), len(proj["modules"]),
             len(proj["frames"]), len(proj["animations"])))


if __name__ == "__main__":
    sys.exit(main())
