//! Convert characters.mse.json (art data source of truth) into the
//! art fields of characters.json, preserving gameplay constants.
//! Rewrites per-anim strip/frames/fps/loop/axes/events/hit/hurt and
//! char-level box defaults; passes through playable, sprite_y,
//! melee, attack_time, cell, order, contact_damage, and any other
//! unknown field untouched.
//!
//!   mse_to_characters [project.json] [--chars characters.json] [--out out.json]

use serde_json::{Map, Value};
use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;

type Res<T> = Result<T, String>;
type Rect = Vec<Value>; // [x1, y1, x2, y2]
type StepMap = HashMap<String, Rect>; // step -> rect
type KindMap = HashMap<String, StepMap>; // kind -> step map
type FrameBoxes = HashMap<String, KindMap>; // anim -> kind map

fn root() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../..")
}

fn f64v(v: &Value) -> f64 {
    v.as_f64().unwrap_or(0.0)
}

// numbers in the output: ints when integral (mse stores x.0 floats)
fn n(v: f64) -> Value {
    if v == v.trunc() && v.abs() < 1e15 {
        Value::from(v as i64)
    } else {
        Value::from(v)
    }
}

// ---- characters.json's json_pretty format (player_frames.gd):
// objects expand with 2-space indents, scalar-only arrays stay
// inline, nested arrays expand. Trailing newline on write.
fn pretty(v: &Value, depth: usize) -> String {
    match v {
        Value::Object(m) => {
            if m.is_empty() {
                return "{}".into();
            }
            let pad1 = "  ".repeat(depth + 1);
            let pad = "  ".repeat(depth);
            let parts: Vec<String> = m
                .iter()
                .map(|(k, val)| format!("{pad1}{}: {}", esc(k), pretty(val, depth + 1)))
                .collect();
            format!("{{\n{}\n{pad}}}", parts.join(",\n"))
        }
        Value::Array(a) => {
            if a.iter().all(|e| !e.is_array() && !e.is_object()) {
                let inner: Vec<String> = a.iter().map(|e| scalar(e)).collect();
                return format!("[{}]", inner.join(", "));
            }
            let pad1 = "  ".repeat(depth + 1);
            let pad = "  ".repeat(depth);
            let parts: Vec<String> = a
                .iter()
                .map(|e| format!("{pad1}{}", pretty(e, depth + 1)))
                .collect();
            format!("[\n{}\n{pad}]", parts.join(",\n"))
        }
        other => scalar(other),
    }
}

fn scalar(v: &Value) -> String {
    match v {
        Value::String(s) => esc(s),
        Value::Null => "null".into(),
        Value::Bool(b) => b.to_string(),
        Value::Number(n) => n.to_string(),
        _ => unreachable!(),
    }
}

fn esc(s: &str) -> String {
    let mut out = String::from("\"");
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

// ---- mse lookups ----

struct Mse {
    image_path: HashMap<String, String>,
    module: HashMap<String, (String, [f64; 4])>, // id -> (image_id, rect xywh)
    frame: HashMap<String, Value>,
    evt_name: HashMap<String, String>, // type_id -> name
}

fn mse_ctx(p: &Value) -> Res<Mse> {
    let mut image_path = HashMap::new();
    for i in p["images"].as_array().ok_or("images: not an array")? {
        image_path.insert(
            i["id"].as_str().ok_or("image: no id")?.to_string(),
            i["file_path"].as_str().ok_or("image: no file_path")?.to_string(),
        );
    }
    let mut module = HashMap::new();
    for m in p["modules"].as_array().ok_or("modules: not an array")? {
        let r = m["rect"].as_array().ok_or("module: no rect")?;
        module.insert(
            m["id"].as_str().ok_or("module: no id")?.to_string(),
            (
                m["image_id"].as_str().ok_or("module: no image_id")?.to_string(),
                [f64v(&r[0]), f64v(&r[1]), f64v(&r[2]), f64v(&r[3])],
            ),
        );
    }
    let mut frame = HashMap::new();
    for f in p["frames"].as_array().ok_or("frames: not an array")? {
        frame.insert(f["id"].as_str().ok_or("frame: no id")?.to_string(), f.clone());
    }
    let mut evt_name = HashMap::new();
    for t in p["event_types"].as_array().cloned().unwrap_or_default() {
        if let (Some(id), Some(name)) = (t["id"].as_str(), t["name"].as_str()) {
            evt_name.insert(id.to_string(), name.to_string());
        }
    }
    Ok(Mse { image_path, module, frame, evt_name })
}

// Char-level default: every anim carries the identical rect on
// every step (a rect on only some steps must stay per-step).
fn uniform_box(boxes: &FrameBoxes, anim_order: &[String], steps: &HashMap<String, usize>, kind: &str) -> Option<Rect> {
    let mut first: Option<&Rect> = None;
    for an in anim_order {
        let m = boxes.get(an)?.get(kind)?;
        if m.len() != *steps.get(an)? {
            return None;
        }
        let here = m.values().next()?;
        if !m.values().all(|v| v == here) {
            return None;
        }
        if let Some(f) = first {
            if here != f {
                return None;
            }
        } else {
            first = Some(here);
        }
    }
    first.cloned()
}

// Per-anim entries: "default" when the rect covers every step and
// is identical, else explicit steps only.
fn anim_box(m: &StepMap, nsteps: usize) -> Option<Value> {
    if m.is_empty() {
        return None;
    }
    let first = m.values().next().unwrap();
    if m.len() == nsteps && m.values().all(|v| v == first) {
        let mut o = Map::new();
        o.insert("default".to_string(), Value::Array(first.clone()));
        Some(Value::Object(o))
    } else {
        let mut o = Map::new();
        let mut steps: Vec<&String> = m.keys().collect();
        steps.sort_by_key(|s| s.parse::<usize>().unwrap_or(0));
        for s in steps {
            o.insert(s.clone(), Value::Array(m[s].clone()));
        }
        Some(Value::Object(o))
    }
}

fn run() -> Res<()> {
    let mut args = std::env::args().skip(1);
    let chars_dir = root().join("godot/assets/characters");
    let mut project = chars_dir.join("characters.mse.json");
    let mut chars = chars_dir.join("characters.json");
    let mut out_path: Option<PathBuf> = None;
    while let Some(a) = args.next() {
        match a.as_str() {
            "--chars" => chars = PathBuf::from(args.next().ok_or("--chars needs a value")?),
            "--out" => out_path = Some(PathBuf::from(args.next().ok_or("--out needs a value")?)),
            s if s.starts_with("--") => return Err(format!("unknown flag {s}")),
            s => project = PathBuf::from(s),
        }
    }
    let out_path = out_path.unwrap_or_else(|| chars.clone());

    let p: Value = serde_json::from_str(
        &fs::read_to_string(&project).map_err(|e| format!("{project:?}: {e}"))?,
    )
    .map_err(|e| format!("project JSON: {e}"))?;
    let chars_v: Value = serde_json::from_str(
        &fs::read_to_string(&chars).map_err(|e| format!("{chars:?}: {e}"))?,
    )
    .map_err(|e| format!("characters.json: {e}"))?;
    let mse = mse_ctx(&p)?;

    // animations grouped by character (group field, else name prefix)
    let mut by_char: HashMap<String, Vec<Value>> = HashMap::new();
    let mut char_order = Vec::new();
    for a in p["animations"].as_array().ok_or("animations: not an array")? {
        let name = a["name"].as_str().ok_or("animation: no name")?;
        let cid = a["group"]
            .as_str()
            .filter(|g| !g.is_empty())
            .map(str::to_string)
            .unwrap_or_else(|| name.split('.').next().unwrap_or(name).to_string());
        let mut a = a.clone();
        a["anim_name"] = Value::String(name.splitn(2, '.').nth(1).unwrap_or(name).to_string());
        by_char.entry(cid.clone()).or_insert_with(|| {
            char_order.push(cid.clone());
            Vec::new()
        }).push(a);
    }

    let chars_obj = chars_v["characters"].as_object().cloned().unwrap_or_default();
    let mut order: Vec<String> = chars_v["order"]
        .as_array()
        .map(|o| o.iter().filter_map(|c| c.as_str().map(str::to_string)).collect())
        .unwrap_or_default();
    for cid in char_order {
        if !order.contains(&cid) {
            order.push(cid);
        }
    }

    let mut new_chars = Map::new();
    for cid in &order {
        let anims_mse = match by_char.get(cid) {
            Some(a) => a.clone(),
            None => continue,
        };
        // anim order: original file order, then mse-only anims
        let mut anim_order: Vec<String> = chars_obj
            .get(cid)
            .and_then(|c| c["anims"].as_object())
            .map(|m| m.keys().cloned().collect())
            .unwrap_or_default();
        for a in &anims_mse {
            let an = a["anim_name"].as_str().unwrap().to_string();
            if !anim_order.contains(&an) {
                anim_order.push(an);
            }
        }

        let mut anim_entries: HashMap<String, Map<String, Value>> = HashMap::new();
        let mut boxes: FrameBoxes = HashMap::new();
        let mut steps: HashMap<String, usize> = HashMap::new();
        let mut muzzle: Option<Value> = None;

        for a in &anims_mse {
            let anim = a["anim_name"].as_str().unwrap().to_string();
            let aframes = a["aframes"].as_array().cloned().unwrap_or_default();
            let mut strip = String::new();
            let mut frames_v = Vec::new();
            let mut axes = Map::new();
            let mut events = Map::new();
            let mut kinds: KindMap = HashMap::new();

            for (step, af) in aframes.iter().enumerate() {
                let fid = af["frame_id"].as_str().ok_or("aframe: no frame_id")?;
                let frame = mse
                    .frame
                    .get(fid)
                    .ok_or_else(|| format!("frame {fid} not found"))?;
                let fmod = frame["fmodules"]
                    .as_array()
                    .and_then(|f| f.iter().find(|f| f["ref_type"] == "module"))
                    .ok_or_else(|| format!("frame {fid}: no module part"))?;
                let (image_id, rect) = mse
                    .module
                    .get(fmod["ref_id"].as_str().ok_or("fmod: no ref_id")?)
                    .ok_or_else(|| format!("module {:?} not found", fmod["ref_id"]))?;
                if strip.is_empty() {
                    strip = mse
                        .image_path
                        .get(image_id)
                        .cloned()
                        .ok_or_else(|| format!("image {image_id} not found"))?;
                }
                let (rw, rh) = (rect[2], rect[3]);
                frames_v.push(Value::from((rect[0] / rw) as i64));

                // axis = inverse of pos = [cell_w/2 - ax, cell_h - ay]
                let pos = fmod["position"].as_array().cloned().unwrap_or_default();
                let ax = rw / 2.0 - f64v(&pos[0]);
                let ay = rh - f64v(&pos.get(1).cloned().unwrap_or(Value::Null));
                if ax != rw / 2.0 || ay != rh {
                    axes.insert(step.to_string(), Value::Array(vec![n(ax), n(ay)]));
                }

                for c in frame["collision_rects"].as_array().cloned().unwrap_or_default() {
                    let kind = c["type_id"]
                        .as_str()
                        .unwrap_or("")
                        .strip_prefix("ctype_")
                        .unwrap_or("")
                        .to_string();
                    if kind.is_empty() {
                        continue;
                    }
                    let r = c["rect"].as_array().cloned().unwrap_or_default();
                    let ab = kinds.entry(kind).or_default();
                    ab.insert(
                        step.to_string(),
                        vec![
                            n(f64v(&r[0])), n(f64v(&r[1])),
                            n(f64v(&r[0]) + f64v(&r[2])), n(f64v(&r[1]) + f64v(&r[3])),
                        ],
                    );
                }
                for cp in frame["control_points"].as_array().cloned().unwrap_or_default() {
                    if cp["role"].as_str() == Some("muzzle") && muzzle.is_none() {
                        muzzle = Some(Value::Array(vec![n(f64v(&cp["x"])), n(f64v(&cp["y"]))]));
                    }
                }
                for e in af["events"].as_array().cloned().unwrap_or_default() {
                    let tid = e["type_id"].as_str().unwrap_or("");
                    let name = mse
                        .evt_name
                        .get(tid)
                        .cloned()
                        .unwrap_or_else(|| tid.strip_prefix("evt_").unwrap_or(tid).to_string());
                    events.insert(step.to_string(), Value::String(name));
                }
            }

            let mut entry = Map::new();
            entry.insert("strip".into(), Value::String(strip));
            entry.insert("frames".into(), Value::Array(frames_v));
            entry.insert("fps".into(), a["fps"].clone());
            entry.insert(
                "loop".into(),
                Value::Bool(a["playback_type"].as_str() == Some("loop")),
            );
            if !axes.is_empty() {
                entry.insert("axes".into(), Value::Object(axes));
            }
            if !events.is_empty() {
                entry.insert("events".into(), Value::Object(events));
            }
            anim_entries.insert(anim.clone(), entry);
            steps.insert(anim.clone(), aframes.len());
            boxes.insert(anim, kinds);
        }

        // box emission: uniform-everywhere kind -> char-level
        // "default"; otherwise per-anim entries on the anims
        let mut char_boxes = Map::new();
        for kind in ["hit", "hurt"] {
            match uniform_box(&boxes, &anim_order, &steps, kind) {
                Some(r) => {
                    let mut o = Map::new();
                    o.insert("default".to_string(), Value::Array(r));
                    char_boxes.insert(kind.to_string(), Value::Object(o));
                }
                None => {
                    for an in &anim_order {
                        if let Some(m) = boxes.get(an).and_then(|k| k.get(kind)) {
                            if let Some(v) = anim_box(m, steps[an]) {
                                anim_entries.get_mut(an).unwrap().insert(kind.to_string(), v);
                            }
                        }
                    }
                }
            }
        }

        // rebuild character object: original key order, regenerated
        // anims + box defaults + shot_offset, rest passed through
        let orig = chars_obj.get(cid).and_then(|c| c.as_object()).cloned().unwrap_or_default();
        let new_anims: Map<String, Value> = anim_order
            .iter()
            .map(|an| (an.clone(), Value::Object(anim_entries[an].clone())))
            .collect();
        let mut out = Map::new();
        for (k, v) in &orig {
            match k.as_str() {
                "anims" => {
                    out.insert(k.clone(), Value::Object(new_anims.clone()));
                    for (k2, v2) in &char_boxes {
                        out.insert(k2.clone(), v2.clone());
                    }
                }
                "hit" | "hurt" => {}
                "shot_offset" => {
                    out.insert(k.clone(), muzzle.clone().unwrap_or_else(|| v.clone()));
                }
                _ => {
                    out.insert(k.clone(), v.clone());
                }
            }
        }
        if !orig.contains_key("anims") {
            out.insert("anims".into(), Value::Object(new_anims));
            for (k2, v2) in &char_boxes {
                out.insert(k2.clone(), v2.clone());
            }
        }
        new_chars.insert(cid.clone(), Value::Object(out));
    }

    let mut top = chars_v.as_object().cloned().unwrap_or_default();
    top.insert("characters".to_string(), Value::Object(new_chars));
    let text = pretty(&Value::Object(top), 0) + "\n";
    fs::write(&out_path, &text).map_err(|e| format!("{out_path:?}: {e}"))?;
    println!("wrote {}", out_path.display());
    Ok(())
}

fn main() {
    if let Err(e) = run() {
        eprintln!("mse-to-characters: {e}");
        std::process::exit(1);
    }
}
