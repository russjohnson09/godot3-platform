//! Port of scripts/gen-mse-project.py: translate characters.json +
//! anim_offsets.json into a Modular Sprite Editor v9 project
//! (characters.mse.json, tracked - it becomes the source of truth
//! for art data). One-off bootstrap; run from the repo root:
//!   cargo run --manifest-path rust/tools/Cargo.toml --bin gen_mse_project
//! Output is byte-identical to the Python version.

use serde_json::{json, Map, Value};
use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};

fn root() -> PathBuf {
    // rust/tools -> repo root
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../..")
}

fn png_size(path: &Path) -> Result<(u32, u32), String> {
    let head = fs::read(path).map_err(|e| format!("{path:?}: {e}"))?;
    if head.len() < 24 || head[..8] != [0x89, b'P', b'N', b'G', 0x0d, 0x0a, 0x1a, 0x0a]
        || head[12..16] != *b"IHDR"
    {
        return Err(format!("not a PNG: {path:?}"));
    }
    let w = u32::from_be_bytes(head[16..20].try_into().unwrap());
    let h = u32::from_be_bytes(head[20..24].try_into().unwrap());
    Ok((w, h))
}

fn i64v(v: &Value) -> Option<i64> {
    v.as_i64()
}

fn f64v(v: &Value) -> f64 {
    v.as_f64().unwrap_or(0.0)
}

// number preserving int-ness: ints stay ints, else float
fn num(v: &Value) -> Value {
    if let Some(i) = v.as_i64() {
        Value::Number(i.into())
    } else {
        json!(f64v(v))
    }
}

fn sub_i(a: &Value, b: &Value) -> Value {
    match (a.as_i64(), b.as_i64()) {
        (Some(x), Some(y)) => Value::Number((x - y).into()),
        _ => json!(f64v(a) - f64v(b)),
    }
}

fn map_at<'a>(m: &'a Map<String, Value>, k: &str) -> Option<&'a Map<String, Value>> {
    m.get(k).and_then(|v| v.as_object())
}

// per anim: {frame_idx: [ax, ay]}; anim_offsets.json overrides the
// table "axes" defaults (same merge as player_frames.gd).
fn merged_axes(cfg: &Map<String, Value>, overrides: &Map<String, Value>) -> Map<String, Value> {
    let mut out = Map::new();
    for (name, a) in map_at(cfg, "anims").into_iter().flatten() {
        let mut axes = Map::new();
        if let Some(ax) = a.get("axes").and_then(|v| v.as_object()) {
            for (fi, v) in ax {
                axes.insert(fi.clone(), v.clone());
            }
        }
        if let Some(ov) = overrides.get(name).and_then(|v| v.as_object()) {
            for (fi, v) in ov {
                axes.insert(fi.clone(), v.clone());
            }
        }
        out.insert(name.clone(), Value::Object(axes));
    }
    out
}

// {kind: {key: rect}} char-level entries, then per-anim overlay.
// Resolves to one rect per kind per step (frame key, else "default").
fn merged_boxes(cfg: &Map<String, Value>) -> HashMap<String, Map<String, Value>> {
    let mut char_boxes: HashMap<String, Map<String, Value>> = HashMap::new();
    for kind in ["hit", "hurt"] {
        if let Some(b) = cfg.get(kind).and_then(|v| v.as_object()) {
            char_boxes.insert(kind.to_string(), b.clone());
        }
    }
    let mut per_anim = HashMap::new();
    for (name, a) in map_at(cfg, "anims").into_iter().flatten() {
        let mut boxes = Map::new();
        for kind in ["hit", "hurt"] {
            let mut merged = char_boxes.get(kind).cloned().unwrap_or_default();
            if let Some(b) = a.get(kind).and_then(|v| v.as_object()) {
                for (fi, r) in b {
                    merged.insert(fi.clone(), r.clone());
                }
            }
            boxes.insert(kind.to_string(), Value::Object(merged));
        }
        per_anim.insert(name.clone(), boxes);
    }
    per_anim
}

fn box_for<'a>(boxes: &'a Map<String, Value>, kind: &str, step: usize) -> Option<&'a Value> {
    map_at(boxes, kind)
        .and_then(|b| b.get(&step.to_string()).or_else(|| b.get("default")))
}

fn main() -> Result<(), String> {
    let chars_dir = root().join("godot/assets/characters");
    let out_path = chars_dir.join("characters.mse.json");
    let data: Value = serde_json::from_str(
        &fs::read_to_string(chars_dir.join("characters.json")).map_err(|e| e.to_string())?,
    )
    .map_err(|e| format!("characters.json: {e}"))?;
    let offs: Value = serde_json::from_str(
        &fs::read_to_string(chars_dir.join("anim_offsets.json")).map_err(|e| e.to_string())?,
    )
    .map_err(|e| format!("anim_offsets.json: {e}"))?;
    let data = data.as_object().ok_or("characters.json: not an object")?;
    let offs = offs.as_object().ok_or("anim_offsets.json: not an object")?;

    let order = data["order"].as_array().ok_or("order: not an array")?;
    // One palette per character: every frame draws from a single
    // palette, like a hardware sprite on the Mega Drive. Shared
    // palettes overflow the 15 slots (e.g. enemies/ = 41 colours).
    let palettes: Vec<Value> = order
        .iter()
        .map(|cid| {
            let cid = cid.as_str().unwrap();
            json!({"id": format!("pal_{}", cid.replace('-', "_")),
                   "name": cid, "colours": null, "cycles": []})
        })
        .collect();

    let mut proj = json!({
        "format_version": 9,
        "name": "Platform characters",
        "console": "megadrive",       // best-tested default; console exports unused
        "console_setup": "md_h40",
        "images": [], "palettes": palettes,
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
    });
    let proj = proj.as_object_mut().unwrap();

    let mut image_ids: HashMap<String, String> = HashMap::new();
    let mut module_ids: HashMap<(String, usize), String> = HashMap::new();

    for cid in order {
        let cid = cid.as_str().ok_or("order entry: not a string")?;
        let cfg = map_at(data.get("characters").unwrap().as_object().unwrap(), cid)
            .ok_or_else(|| format!("no character {cid}"))?;
        let cell = cfg["cell"].as_array().ok_or("cell: not an array")?;
        let cw = cell[0].as_i64().unwrap();
        let ch = cell[1].as_i64().unwrap();
        let default_axis = json!([cw as f64 / 2.0, ch]);
        let overrides = offs.get(cid).and_then(|v| v.as_object()).cloned().unwrap_or_default();
        let axes = merged_axes(cfg, &overrides);
        let boxes = merged_boxes(cfg);

        for (anim_name, a) in cfg["anims"].as_object().ok_or("anims: not an object")? {
            let a = a.as_object().unwrap();
            let strip = a["strip"].as_str().ok_or("strip: not a string")?;
            let png = chars_dir.join(strip);
            let (w, _h) = png_size(&png)?;
            let img_id = image_ids.entry(strip.to_string()).or_insert_with(|| {
                let id = format!(
                    "img_{}",
                    strip[..strip.len() - 4].replace('/', "_").replace('-', "_")
                );
                proj["images"].as_array_mut().unwrap().push(json!({
                    "id": id,
                    "file_path": strip,
                    "width": w, "height": _h,
                    "transparent_color": null,
                    "palette_id": format!("pal_{}", cid.replace('-', "_"))}));
                id
            }).clone();

            let n_cells = w as i64 / cw;
            for ci in 0..n_cells {
                let key = (strip.to_string(), ci as usize);
                if module_ids.contains_key(&key) {
                    continue;
                }
                let mod_id = format!("mod_{}_{:02}", &img_id[4..], ci);
                proj["modules"].as_array_mut().unwrap().push(json!({
                    "id": mod_id,
                    "name": format!("{strip} {ci}"),
                    "image_id": img_id,
                    "rect": [ci * cw, 0, cw, ch],
                    "pivot": default_axis,
                    "type": "MD_IMAGE", "color": [255, 255, 255],
                    "rotated": false, "params": []}));
                module_ids.insert(key, mod_id);
            }

            let mut aframes = Vec::new();
            for (step, cell_i) in a["frames"].as_array().ok_or("frames: not an array")?.iter().enumerate() {
                let cell_i = i64v(cell_i).unwrap() as usize;
                let frm_id = format!(
                    "frm_{}_{}_{:02}",
                    cid.replace('-', "_"),
                    anim_name.replace('-', "_"),
                    step
                );
                let axis = map_at(&axes, anim_name)
                    .and_then(|m| m.get(&step.to_string()))
                    .cloned()
                    .unwrap_or_else(|| default_axis.clone());
                let ax = &axis[0];
                let ay = &axis[1];
                let pos = json!([cw as f64 / 2.0 - f64v(ax), sub_i(&json!(ch), ay)]);
                let fmod = json!({
                    "id": format!("fmod_{}", &frm_id[4..]),
                    "ref_type": "module",
                    "ref_id": module_ids[&(strip.to_string(), cell_i)],
                    "position": pos,
                    "flip_x": false, "flip_y": false,
                    "rotation_degrees": 0.0});
                let mut crects = Vec::new();
                for (kind, type_id) in [("hit", "ctype_hit"), ("hurt", "ctype_hurt")] {
                    if let Some(r) = boxes.get(anim_name).and_then(|b| box_for(b, kind, step)) {
                        let r = r.as_array().unwrap();
                        crects.push(json!({
                            "id": format!("crect_{}_{}", &frm_id[4..], kind),
                            "type_id": type_id,
                            "rect": [num(&r[0]), num(&r[1]), sub_i(&r[2], &r[0]), sub_i(&r[3], &r[1])],
                            "role": ""}));
                    }
                }
                let mut cpoints = Vec::new();
                if cid == "hunter"
                    && cfg.contains_key("shot_offset")
                    && (anim_name == "attack" || anim_name == "crouch-shoot")
                {
                    let so = cfg["shot_offset"].as_array().unwrap();
                    cpoints.push(json!({
                        "id": format!("pt_{}_muzzle", &frm_id[4..]),
                        "type_id": "ptype_muzzle",
                        "x": num(&so[0]), "y": num(&so[1]),
                        "role": "muzzle"}));
                }
                proj["frames"].as_array_mut().unwrap().push(json!({
                    "id": frm_id,
                    "name": format!("{cid}.{anim_name}.{}", step + 1),
                    "fmodules": [fmod],
                    "collision_rects": crects,
                    "control_points": cpoints,
                    "group": cid,
                    "store_whole": false}));
                let mut ev = Vec::new();
                if let Some(m) = a.get("events")
                    .and_then(|e| e.as_object())
                    .and_then(|e| e.get(&step.to_string()))
                    .and_then(|v| v.as_str())
                {
                    ev.push(json!({"type_id": format!("evt_{m}"), "value": 0}));
                }
                aframes.push(json!({
                    "frame_id": frm_id,
                    "duration_frames": 1,
                    "offset": [0, 0],
                    "flip_x": false, "flip_y": false,
                    "rotation_degrees": 0.0,
                    "events": ev}));
            }

            proj["animations"].as_array_mut().unwrap().push(json!({
                "id": format!("anim_{}_{}", cid.replace('-', "_"), anim_name.replace('-', "_")),
                "name": format!("{cid}.{anim_name}"),
                "group": cid,
                "playback_type": if a["loop"].as_bool().unwrap_or(false) { "loop" } else { "forward" },
                "loop_count": 0,
                "fps": a["fps"],
                "loop_start": 0,
                "next_animation_id": null,
                "aframes": aframes}));
        }
    }

    let mut text = serde_json::to_string_pretty(&Value::Object(proj.clone()))
        .map_err(|e| e.to_string())?;
    text.push('\n');
    fs::write(&out_path, text).map_err(|e| format!("{out_path:?}: {e}"))?;
    println!(
        "wrote {}: {} images, {} modules, {} frames, {} animations",
        out_path.display(),
        proj["images"].as_array().unwrap().len(),
        proj["modules"].as_array().unwrap().len(),
        proj["frames"].as_array().unwrap().len(),
        proj["animations"].as_array().unwrap().len()
    );
    Ok(())
}
