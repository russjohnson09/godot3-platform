//! Render a Modular Sprite Editor project to one GIF per animation
//! and one `scene.<name>.gif` per timeline scene, collision rects
//! and control points overlaid. Preview/debug
//! output - goes to local/mse-gifs/ (gitignored) by default.
//!
//! Frame space: origin is the character axis point. A module's
//! pivot lands at fmodules[].position (+ aframes[].offset), so its
//! top-left sits at position - pivot. Collision rects and control
//! points are already in frame space.
//!
//!   mse_to_gifs [project.json] [--out DIR] [--scale N]

use gif::{Encoder, Frame, Repeat};
use image::{Rgba, RgbaImage};
use serde_json::Value;
use std::collections::HashMap;
use std::fs;
use std::path::{Path, PathBuf};

const BG: [u8; 4] = [38, 38, 44, 255];

type Res<T> = Result<T, String>;

fn root() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../..")
}

fn f64v(v: &Value) -> f64 {
    v.as_f64().unwrap_or(0.0)
}

fn rgb(v: &Value) -> [u8; 3] {
    let a = v.as_array().cloned().unwrap_or_default();
    [
        f64v(&a[0]) as u8,
        f64v(&a.get(1).cloned().unwrap_or(Value::Null)) as u8,
        f64v(&a.get(2).cloned().unwrap_or(Value::Null)) as u8,
    ]
}

// ---- frame-space geometry ----

struct Drawn {
    img: usize,           // image index
    rect: [i64; 4],       // module rect in sheet space (x, y, w, h)
    at: [f64; 2],         // module top-left in frame space
    flip_x: bool,
    flip_y: bool,
}

struct FrameGeom {
    parts: Vec<Drawn>,
    crects: Vec<([f64; 4], [u8; 3])>, // xywh + colour
    cpoints: Vec<([f64; 2], [u8; 3])>,
}

fn geom(
    p: &Value,
    frame_id: &str,
    offset: [f64; 2],
    images: &HashMap<String, usize>,
    img_dims: &[RgbaImage],
) -> Res<FrameGeom> {
    let frame = p["frames"]
        .as_array()
        .and_then(|f| f.iter().find(|f| f["id"] == frame_id))
        .ok_or_else(|| format!("frame {frame_id} not found"))?;
    let mut g = FrameGeom { parts: vec![], crects: vec![], cpoints: vec![] };
    for fm in frame["fmodules"].as_array().cloned().unwrap_or_default() {
        if fm["ref_type"] != "module" {
            continue;
        }
        let module = p["modules"]
            .as_array()
            .and_then(|m| m.iter().find(|m| m["id"] == fm["ref_id"]))
            .ok_or_else(|| format!("module {:?} not found", fm["ref_id"]))?;
        let r = module["rect"].as_array().cloned().unwrap_or_default();
        let pivot = module["pivot"].as_array().cloned().unwrap_or_default();
        let pos = fm["position"].as_array().cloned().unwrap_or_default();
        let img = images
            .get(module["image_id"].as_str().unwrap_or(""))
            .copied()
            .ok_or_else(|| format!("image {:?} not found", module["image_id"]))?;
        let _ = img_dims;
        g.parts.push(Drawn {
            img,
            rect: [
                f64v(&r[0]) as i64,
                f64v(&r[1]) as i64,
                f64v(&r[2]) as i64,
                f64v(&r[3]) as i64,
            ],
            at: [
                f64v(&pos[0]) - f64v(&pivot[0]) + offset[0],
                f64v(&pos[1]) - f64v(&pivot[1]) + offset[1],
            ],
            flip_x: fm["flip_x"].as_bool().unwrap_or(false),
            flip_y: fm["flip_y"].as_bool().unwrap_or(false),
        });
    }
    let ctype: HashMap<String, [u8; 3]> = p["collision_types"]
        .as_array()
        .cloned()
        .unwrap_or_default()
        .iter()
        .map(|t| (t["id"].as_str().unwrap_or("").to_string(), rgb(&t["color"])))
        .collect();
    let ptype: HashMap<String, [u8; 3]> = p["point_types"]
        .as_array()
        .cloned()
        .unwrap_or_default()
        .iter()
        .map(|t| (t["id"].as_str().unwrap_or("").to_string(), rgb(&t["color"])))
        .collect();
    for c in frame["collision_rects"].as_array().cloned().unwrap_or_default() {
        let r = c["rect"].as_array().cloned().unwrap_or_default();
        let col = ctype.get(c["type_id"].as_str().unwrap_or("")).copied().unwrap_or([255, 255, 255]);
        g.crects.push((
            [f64v(&r[0]) + offset[0], f64v(&r[1]) + offset[1], f64v(&r[2]), f64v(&r[3])],
            col,
        ));
    }
    for c in frame["control_points"].as_array().cloned().unwrap_or_default() {
        let col = ptype.get(c["type_id"].as_str().unwrap_or("")).copied().unwrap_or([255, 255, 255]);
        g.cpoints.push(([f64v(&c["x"]) + offset[0], f64v(&c["y"]) + offset[1]], col));
    }
    Ok(g)
}

// ---- raster ----

// 5x7 pixel font (rows top->bottom, '#' = on). Enough for labels:
// A-Z, 0-9, space, '_', '-', '.', ':', '!'. Case-insensitive.
fn glyph(c: char) -> [&'static str; 7] {
    match c.to_ascii_uppercase() {
        ' ' => ["     ", "     ", "     ", "     ", "     ", "     ", "     "],
        'A' => [" ### ", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"],
        'B' => ["#### ", "#   #", "#   #", "#### ", "#   #", "#   #", "#### "],
        'C' => [" ### ", "#   #", "#    ", "#    ", "#    ", "#   #", " ### "],
        'D' => ["#### ", "#   #", "#   #", "#   #", "#   #", "#   #", "#### "],
        'E' => ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#####"],
        'F' => ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#    "],
        'G' => [" ### ", "#   #", "#    ", "#  ##", "#   #", "#   #", " ####"],
        'H' => ["#   #", "#   #", "#   #", "#####", "#   #", "#   #", "#   #"],
        'I' => [" ### ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", " ### "],
        'J' => ["#####", "    #", "    #", "    #", "    #", "#   #", " ### "],
        'K' => ["#   #", "#  # ", "# #  ", "##   ", "# #  ", "#  # ", "#   #"],
        'L' => ["#    ", "#    ", "#    ", "#    ", "#    ", "#    ", "#####"],
        'M' => ["#   #", "## ##", "# # #", "# # #", "#   #", "#   #", "#   #"],
        'N' => ["#   #", "#   #", "##  #", "# # #", "#  ##", "#   #", "#   #"],
        'O' => [" ### ", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "],
        'P' => ["#### ", "#   #", "#   #", "#### ", "#    ", "#    ", "#    "],
        'Q' => [" ### ", "#   #", "#   #", "#   #", "# # #", "#  # ", " ## #"],
        'R' => ["#### ", "#   #", "#   #", "#### ", "# #  ", "#  # ", "#   #"],
        'S' => [" ####", "#    ", "#    ", " ### ", "    #", "    #", "#### "],
        'T' => ["#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  "],
        'U' => ["#   #", "#   #", "#   #", "#   #", "#   #", "#   #", " ### "],
        'V' => ["#   #", "#   #", "#   #", "#   #", "#   #", " # # ", "  #  "],
        'W' => ["#   #", "#   #", "#   #", "# # #", "# # #", "## ##", "#   #"],
        'X' => ["#   #", "#   #", " # # ", "  #  ", " # # ", "#   #", "#   #"],
        'Y' => ["#   #", "#   #", " # # ", "  #  ", "  #  ", "  #  ", "  #  "],
        'Z' => ["#####", "    #", "   # ", "  #  ", " #   ", "#    ", "#####"],
        '0' => [" ### ", "#   #", "#  ##", "# # #", "##  #", "#   #", " ### "],
        '1' => ["  #  ", " ##  ", "# #  ", "  #  ", "  #  ", "  #  ", "#####"],
        '2' => [" ### ", "#   #", "    #", "   # ", "  #  ", " #   ", "#####"],
        '3' => ["#### ", "    #", "    #", " ### ", "    #", "    #", "#### "],
        '4' => ["   # ", "  ## ", " # # ", "#  # ", "#####", "   # ", "   # "],
        '5' => ["#####", "#    ", "#### ", "    #", "    #", "#   #", " ### "],
        '6' => [" ### ", "#    ", "#    ", "#### ", "#   #", "#   #", " ### "],
        '7' => ["#####", "    #", "   # ", "  #  ", " #   ", " #   ", " #   "],
        '8' => [" ### ", "#   #", "#   #", " ### ", "#   #", "#   #", " ### "],
        '9' => [" ### ", "#   #", "#   #", " ####", "    #", "    #", " ### "],
        '_' => ["     ", "     ", "     ", "     ", "     ", "     ", "#####"],
        '-' => ["     ", "     ", "     ", " ### ", "     ", "     ", "     "],
        '.' => ["     ", "     ", "     ", "     ", "     ", " ##  ", " ##  "],
        ':' => ["     ", " ##  ", " ##  ", "     ", " ##  ", " ##  ", "     "],
        '!' => ["  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "     ", "  #  "],
        _ => ["#####", "#   #", "#   #", "#   #", "#   #", "#   #", "#####"],
    }
}

fn text(buf: &mut RgbaImage, x: i64, y: i64, s: &str, c: [u8; 3]) {
    let col = [c[0], c[1], c[2], 255];
    for (i, ch) in s.chars().enumerate() {
        for (dy, row) in glyph(ch).iter().enumerate() {
            for (dx, bit) in row.chars().enumerate() {
                if bit == '#' {
                    px(buf, x + (i * 6 + dx) as i64, y + dy as i64, col);
                }
            }
        }
    }
}

fn px(buf: &mut RgbaImage, x: i64, y: i64, c: [u8; 4]) {
    if x >= 0 && y >= 0 && (x as u32) < buf.width() && (y as u32) < buf.height() {
        buf.put_pixel(x as u32, y as u32, Rgba(c));
    }
}

fn outline(buf: &mut RgbaImage, r: [f64; 4], c: [u8; 3]) {
    let (x, y, w, h) = (r[0] as i64, r[1] as i64, r[2] as i64, r[3] as i64);
    let col = [c[0], c[1], c[2], 255];
    for i in x..x + w {
        px(buf, i, y, col);
        px(buf, i, y + h - 1, col);
    }
    for j in y..y + h {
        px(buf, x, j, col);
        px(buf, x + w - 1, j, col);
    }
}

fn cross(buf: &mut RgbaImage, at: [f64; 2], c: [u8; 3]) {
    let (x, y) = (at[0] as i64, at[1] as i64);
    let col = [c[0], c[1], c[2], 255];
    for d in -1..=1i64 {
        px(buf, x + d, y, col);
        px(buf, x, y + d, col);
    }
}

// The frame-space origin - the character axis point everything
// registers against. Bigger than a control-point cross.
fn axis(buf: &mut RgbaImage, at: [f64; 2], c: [u8; 3]) {
    let (x, y) = (at[0] as i64, at[1] as i64);
    let col = [c[0], c[1], c[2], 255];
    for d in -2..=2i64 {
        px(buf, x + d, y, col);
        px(buf, x, y + d, col);
    }
}

fn blit(dst: &mut RgbaImage, src: &RgbaImage, d: &Drawn, shift: [i64; 2]) {
    for sy in 0..d.rect[3] {
        for sx in 0..d.rect[2] {
            let (rx, ry) = (
                if d.flip_x { d.rect[2] - 1 - sx } else { sx },
                if d.flip_y { d.rect[3] - 1 - sy } else { sy },
            );
            let p = src.get_pixel((d.rect[0] + rx) as u32, (d.rect[1] + ry) as u32);
            if p[3] == 0 {
                continue;
            }
            let x = d.at[0] as i64 + sx + shift[0];
            let y = d.at[1] as i64 + sy + shift[1];
            if x >= 0 && y >= 0 && (x as u32) < dst.width() && (y as u32) < dst.height() {
                let b = dst.get_pixel(x as u32, y as u32);
                let a = p[3] as u32;
                let blend = |s: u8, d: u8| ((s as u32 * a + d as u32 * (255 - a)) / 255) as u8;
                dst.put_pixel(
                    x as u32,
                    y as u32,
                    Rgba([blend(p[0], b[0]), blend(p[1], b[1]), blend(p[2], b[2]), 255]),
                );
            }
        }
    }
}

fn upscale(src: &RgbaImage, scale: u32) -> RgbaImage {
    if scale == 1 {
        return src.clone();
    }
    let mut out = RgbaImage::new(src.width() * scale, src.height() * scale);
    for y in 0..out.height() {
        for x in 0..out.width() {
            out.put_pixel(x, y, *src.get_pixel(x / scale, y / scale));
        }
    }
    out
}

// ---- timeline scene evaluation ----
//
// Narrow subset of MSE's timeline semantics, enough for our scenes:
// linear/step easing (other easings treated as linear), stepped
// flips/visibility/source swaps, linear paths, animation sources
// (frame/module sources drawn static). Rotation and scale are
// reserved in MSE and not rendered there either.

fn find_by_id<'a>(p: &'a Value, list: &str, id: &str) -> Option<&'a Value> {
    p[list].as_array()?.iter().find(|e| e["id"].as_str() == Some(id))
}

// Step index for a time inside [0, total): largest i with cum[i] <= t.
fn step_index(cum: &[f64], t: f64) -> usize {
    cum.iter().take_while(|&&c| c <= t).count().saturating_sub(1)
}

// Resolve which aframe index plays at local time lt. mode is the
// object playback_mode; "as_animated" uses the animation's own
// playback_type and may hand off to next_animation_id.
fn anim_step(p: &Value, anim_id: &str, lt: f64, mode: &str, depth: u8) -> Res<usize> {
    if depth > 8 {
        return Err("next_animation_id chain too deep".into());
    }
    let anim = find_by_id(p, "animations", anim_id)
        .ok_or_else(|| format!("animation {anim_id} not found"))?;
    let aframes = anim["aframes"].as_array().cloned().unwrap_or_default();
    let n = aframes.len();
    if n == 0 {
        return Err(format!("animation {anim_id} has no steps"));
    }
    let fps = f64v(&anim["fps"]).max(1.0);
    let mut cum = vec![0.0f64];
    for af in &aframes {
        cum.push(cum.last().unwrap() + f64v(&af["duration_frames"]) / fps);
    }
    let total = *cum.last().unwrap();
    let cum = &cum[..n];
    let lt = lt.max(0.0);
    let loop_start = (f64v(&anim["loop_start"]) as usize).min(n - 1);
    let loop_count = f64v(&anim["loop_count"]) as usize;
    let next = anim["next_animation_id"].as_str();

    // ended: hand off to follow-up (as_animated only) or hold last
    let ended = |over: f64| -> Res<usize> {
        if mode == "as_animated" {
            if let Some(nid) = next {
                return anim_step(p, nid, over, mode, depth + 1);
            }
        }
        Ok(n - 1)
    };

    let ptype = if mode == "as_animated" {
        anim["playback_type"].as_str().unwrap_or("loop")
    } else {
        match mode {
            "once" => "forward",
            "loop" | "ping_pong" | "backward" => mode,
            _ => "loop",
        }
    };
    // object overrides never hand off and (except once) repeat forever
    let override_mode = mode != "as_animated";

    match ptype {
        "forward" => {
            if lt < total {
                Ok(step_index(cum, lt))
            } else {
                ended(lt - total)
            }
        }
        "loop" => {
            let tail = (total - cum[loop_start]).max(f64::EPSILON);
            let passes = 1 + if lt >= total { ((lt - total) / tail) as usize } else { 0 };
            if !override_mode && loop_count > 0 && passes >= loop_count {
                let cycle_end = total + (loop_count - 1) as f64 * tail;
                return ended(lt - cycle_end.max(total));
            }
            let mut t = lt;
            while t >= total {
                t = cum[loop_start] + (t - total) % tail;
            }
            Ok(step_index(cum, t))
        }
        "backward" => {
            let t = if lt >= total { lt % total } else { lt };
            Ok(n - 1 - step_index(cum, t))
        }
        "ping_pong" => {
            // forward pass, then a return pass skipping the endpoints
            let back = (total - (cum[1].min(total)) - (total - cum[n - 1])).max(0.0);
            let cycle = total + back;
            let t = lt % cycle;
            if t < total {
                Ok(step_index(cum, t))
            } else {
                let tb = t - total; // 0..back across cum[1]..cum[n-1]
                Ok(n - 1 - step_index(&cum[1..], tb) - 1)
            }
        }
        _ => Ok(step_index(cum, lt % total)),
    }
}

// Object state at scene time t: interpolated position, stepped
// flip/visible, and the frame geom of its current source step.
struct ObjState {
    x: f64,
    y: f64,
    geom: FrameGeom,
}

fn obj_state(
    p: &Value,
    obj: &Value,
    t: f64,
    images: &HashMap<String, usize>,
    img_dims: &[RgbaImage],
) -> Res<Option<ObjState>> {
    let keys = obj["keyframes"].as_array().cloned().unwrap_or_default();
    if keys.is_empty() {
        return Ok(None);
    }
    // latest key <= t for stepped values; next key for interpolation
    let prev = keys.iter().rev().find(|k| f64v(&k["time"]) <= t);
    let next = keys.iter().find(|k| f64v(&k["time"]) > t);
    let base = prev.or_else(|| keys.first()).unwrap();
    let (mut x, mut y) = (f64v(&base["x"]), f64v(&base["y"]));
    if let (Some(a), Some(b)) = (prev, next) {
        if b["easing"].as_str() != Some("step") {
            let f = ((t - f64v(&a["time"])) / (f64v(&b["time"]) - f64v(&a["time"]))).clamp(0.0, 1.0);
            x = f64v(&a["x"]) + (f64v(&b["x"]) - f64v(&a["x"])) * f;
            y = f64v(&a["y"]) + (f64v(&b["y"]) - f64v(&a["y"])) * f;
        }
    }
    if !base["visible"].as_bool().unwrap_or(true) {
        return Ok(None);
    }
    // latest source swap <= t starts its anim at that key
    let swap = keys
        .iter()
        .rev()
        .find(|k| f64v(&k["time"]) <= t && !k["source_id"].is_null());
    let (src_type, src_id, t0, src_off) = match swap {
        Some(k) => (
            k["source_type"].as_str().unwrap_or("animation").to_string(),
            k["source_id"].as_str().unwrap_or("").to_string(),
            f64v(&k["time"]),
            k["source_offset"].as_array().cloned().unwrap_or_default(),
        ),
        None => (
            obj["source_type"].as_str().unwrap_or("none").to_string(),
            obj["source_id"].as_str().unwrap_or("").to_string(),
            0.0,
            vec![],
        ),
    };
    if src_type == "none" || src_id.is_empty() {
        return Ok(None);
    }
    let speed = f64v(&obj["playback_speed"]).max(0.01);
    let off0 = if t0 == 0.0 { f64v(&obj["playback_offset"]) } else { 0.0 };
    let lt = (t - t0) * speed + off0;
    let so = [
        f64v(&src_off[0]),
        f64v(&src_off.get(1).cloned().unwrap_or(Value::Null)),
    ];
    let root_motion = obj["use_source_root_motion"].as_bool().unwrap_or(false);

    let mut g = match src_type.as_str() {
        "animation" => {
            let anim = find_by_id(p, "animations", &src_id)
                .ok_or_else(|| format!("animation {src_id} not found"))?;
            let aframes = anim["aframes"].as_array().cloned().unwrap_or_default();
            let mode = obj["playback_mode"].as_str().unwrap_or("as_animated");
            let i = anim_step(p, &src_id, lt, mode, 0)?;
            let af = &aframes[i.min(aframes.len() - 1)];
            let mut off = so;
            if root_motion {
                let afo = af["offset"].as_array().cloned().unwrap_or_default();
                off[0] += f64v(&afo[0]);
                off[1] += f64v(&afo.get(1).cloned().unwrap_or(Value::Null));
            }
            geom(p, af["frame_id"].as_str().ok_or("aframe: no frame_id")?, off, images, img_dims)?
        }
        "frame" => geom(p, &src_id, so, images, img_dims)?,
        "module" => {
            // bare module drawn with its pivot on the object origin
            let m = find_by_id(p, "modules", &src_id)
                .ok_or_else(|| format!("module {src_id} not found"))?;
            let r = m["rect"].as_array().cloned().unwrap_or_default();
            let pv = m["pivot"].as_array().cloned().unwrap_or_default();
            let img = images
                .get(m["image_id"].as_str().unwrap_or(""))
                .copied()
                .ok_or_else(|| format!("image {:?} not found", m["image_id"]))?;
            FrameGeom {
                parts: vec![Drawn {
                    img,
                    rect: [
                        f64v(&r[0]) as i64,
                        f64v(&r[1]) as i64,
                        f64v(&r[2]) as i64,
                        f64v(&r[3]) as i64,
                    ],
                    at: [so[0] - f64v(&pv[0]), so[1] - f64v(&pv[1])],
                    flip_x: false,
                    flip_y: false,
                }],
                crects: vec![],
                cpoints: vec![],
            }
        }
        _ => return Ok(None),
    };
    // object flip mirrors frame-space geometry about the origin
    let (fx, fy) = (
        base["flip_x"].as_bool().unwrap_or(false),
        base["flip_y"].as_bool().unwrap_or(false),
    );
    if fx || fy {
        for d in &mut g.parts {
            if fx {
                d.at[0] = -d.at[0] - d.rect[2] as f64;
                d.flip_x = !d.flip_x;
            }
            if fy {
                d.at[1] = -d.at[1] - d.rect[3] as f64;
                d.flip_y = !d.flip_y;
            }
        }
        for (r, _) in &mut g.crects {
            if fx {
                r[0] = -r[0] - r[2];
            }
            if fy {
                r[1] = -r[1] - r[3];
            }
        }
        for (pt, _) in &mut g.cpoints {
            if fx {
                pt[0] = -pt[0];
            }
            if fy {
                pt[1] = -pt[1];
            }
        }
    }
    Ok(Some(ObjState { x, y, geom: g }))
}

fn render_scene(
    p: &Value,
    scene: &Value,
    images: &HashMap<String, usize>,
    img_dims: &[RgbaImage],
    out_dir: &Path,
    scale: u32,
) -> Res<()> {
    let fps = f64v(&scene["fps"]).max(1.0);
    let ticks = (f64v(&scene["duration_frames"]) as usize)
        .max((f64v(&scene["duration_seconds"]) * fps) as usize)
        .max(1);
    let mut objs = scene["objects"].as_array().cloned().unwrap_or_default();
    objs.sort_by_key(|o| f64v(&o["draw_order"]) as i64);

    // evaluate every tick once; bbox covers the whole scene
    let mut states: Vec<Vec<Option<ObjState>>> = Vec::new();
    let mut min = [f64::MAX; 2];
    let mut max = [f64::MIN; 2];
    let mut grow = |x: f64, y: f64| {
        min[0] = min[0].min(x);
        min[1] = min[1].min(y);
        max[0] = max[0].max(x);
        max[1] = max[1].max(y);
    };
    for tick in 0..ticks {
        let t = tick as f64 / fps;
        let mut row = Vec::new();
        for obj in &objs {
            let st = obj_state(p, obj, t, images, img_dims)?;
            if let Some(s) = &st {
                grow(s.x - 2.0, s.y - 2.0);
                grow(s.x + 2.0, s.y + 2.0);
                for d in &s.geom.parts {
                    grow(s.x + d.at[0], s.y + d.at[1]);
                    grow(s.x + d.at[0] + d.rect[2] as f64, s.y + d.at[1] + d.rect[3] as f64);
                }
                for (r, _) in &s.geom.crects {
                    grow(s.x + r[0], s.y + r[1]);
                    grow(s.x + r[0] + r[2], s.y + r[1] + r[3]);
                }
                for (pt, _) in &s.geom.cpoints {
                    grow(s.x + pt[0] - 1.0, s.y + pt[1] - 1.0);
                    grow(s.x + pt[0] + 1.0, s.y + pt[1] + 1.0);
                }
            }
            row.push(st);
        }
        states.push(row);
    }
    if max[0] <= min[0] {
        return Ok(());
    }
    let shift = [-(min[0] as i64) + 1, -(min[1] as i64) + 1];
    let (w, h) = (
        (max[0] - min[0]) as u32 + 2,
        (max[1] - min[1]) as u32 + 2,
    );
    let name = scene["name"].as_str().unwrap_or("scene").replace(['/', '\\'], "_");
    let path = out_dir.join(format!("scene.{name}.gif"));
    let mut file = fs::File::create(&path).map_err(|e| format!("{path:?}: {e}"))?;
    let mut enc = Encoder::new(&mut file, (w * scale) as u16, (h * scale) as u16, &[])
        .map_err(|e| e.to_string())?;
    enc.set_repeat(Repeat::Infinite).map_err(|e| e.to_string())?;

    for row in &states {
        let mut canvas = RgbaImage::from_pixel(w, h, Rgba(BG));
        for st in row.iter().flatten() {
            let so = [st.x as i64 + shift[0], st.y as i64 + shift[1]];
            for d in &st.geom.parts {
                blit(&mut canvas, &img_dims[d.img as usize], d, so);
            }
            for (r, c) in &st.geom.crects {
                outline(
                    &mut canvas,
                    [r[0] + st.x + shift[0] as f64, r[1] + st.y + shift[1] as f64, r[2], r[3]],
                    *c,
                );
            }
            for (pt, c) in &st.geom.cpoints {
                cross(&mut canvas, [pt[0] + st.x + shift[0] as f64, pt[1] + st.y + shift[1] as f64], *c);
            }
            axis(&mut canvas, [so[0] as f64, so[1] as f64], [80, 220, 80]);
        }
        let mut buf = upscale(&canvas, scale).into_raw();
        let mut frame = Frame::from_rgba_speed((w * scale) as u16, (h * scale) as u16, &mut buf, 10);
        frame.delay = (100.0 / fps).round().max(2.0) as u16;
        enc.write_frame(&frame).map_err(|e| e.to_string())?;
    }
    println!("{}: {} ticks, {w}x{h} x{scale}", path.display(), states.len());
    Ok(())
}

// ---- main ----

fn run() -> Res<()> {
    let mut args = std::env::args().skip(1);
    let mut project = root().join("godot/assets/characters/characters.mse.json");
    let mut out_dir = root().join("local/mse-gifs");
    let mut scale: u32 = 4;
    while let Some(a) = args.next() {
        match a.as_str() {
            "--out" => out_dir = PathBuf::from(args.next().ok_or("--out needs a value")?),
            "--scale" => {
                scale = args.next().ok_or("--scale needs a value")?.parse().map_err(|_| "bad --scale")?
            }
            s if s.starts_with("--") => return Err(format!("unknown flag {s}")),
            s => project = PathBuf::from(s),
        }
    }

    let p: Value = serde_json::from_str(
        &fs::read_to_string(&project).map_err(|e| format!("{project:?}: {e}"))?,
    )
    .map_err(|e| format!("project JSON: {e}"))?;
    let base = project.parent().unwrap_or(Path::new("."));

    let mut images = HashMap::new();
    let mut img_dims = Vec::new();
    for i in p["images"].as_array().cloned().unwrap_or_default() {
        let path = base.join(i["file_path"].as_str().ok_or("image: no file_path")?);
        images.insert(i["id"].as_str().unwrap().to_string(), img_dims.len());
        img_dims.push(
            image::open(&path)
                .map_err(|e| format!("{path:?}: {e}"))?
                .to_rgba8(),
        );
    }
    fs::create_dir_all(&out_dir).map_err(|e| format!("{out_dir:?}: {e}"))?;

    for anim in p["animations"].as_array().cloned().unwrap_or_default() {
        let fps = f64v(&anim["fps"]).max(1.0);
        let aframes = anim["aframes"].as_array().cloned().unwrap_or_default();
        let etypes: HashMap<String, (String, [u8; 3])> = p["event_types"]
            .as_array()
            .cloned()
            .unwrap_or_default()
            .iter()
            .map(|t| {
                (
                    t["id"].as_str().unwrap_or("").to_string(),
                    (t["name"].as_str().unwrap_or("").to_string(), rgb(&t["color"])),
                )
            })
            .collect();
        // per-step event labels: (name, colour) stacked top-left
        let events: Vec<Vec<(String, [u8; 3])>> = aframes
            .iter()
            .map(|af| {
                af["events"]
                    .as_array()
                    .cloned()
                    .unwrap_or_default()
                    .iter()
                    .map(|e| {
                        let tid = e["type_id"].as_str().unwrap_or("");
                        let v = f64v(&e["value"]);
                        match etypes.get(tid) {
                            Some((n, c)) if v != 0.0 => (format!("{n}:{v}"), *c),
                            Some((n, c)) => (n.clone(), *c),
                            None => (tid.to_string(), [255, 255, 255]),
                        }
                    })
                    .collect()
            })
            .collect();
        let geoms: Vec<FrameGeom> = aframes
            .iter()
            .map(|af| {
                let off = af["offset"].as_array().cloned().unwrap_or_default();
                geom(
                    &p,
                    af["frame_id"].as_str().ok_or("aframe: no frame_id")?,
                    [f64v(&off[0]), f64v(&off.get(1).cloned().unwrap_or(Value::Null))],
                    &images,
                    &img_dims,
                )
            })
            .collect::<Res<_>>()?;

        // canvas = bbox of everything drawn, plus 1px pad
        let mut min = [f64::MAX; 2];
        let mut max = [f64::MIN; 2];
        let mut grow = |x: f64, y: f64| {
            min[0] = min[0].min(x);
            min[1] = min[1].min(y);
            max[0] = max[0].max(x);
            max[1] = max[1].max(y);
        };
        grow(-2.0, -2.0); // the axis point is always drawn
        grow(2.0, 2.0);
        for g in &geoms {
            for d in &g.parts {
                grow(d.at[0], d.at[1]);
                grow(d.at[0] + d.rect[2] as f64, d.at[1] + d.rect[3] as f64);
            }
            for (r, _) in &g.crects {
                grow(r[0], r[1]);
                grow(r[0] + r[2], r[1] + r[3]);
            }
            for (pt, _) in &g.cpoints {
                grow(pt[0] - 1.0, pt[1] - 1.0);
                grow(pt[0] + 1.0, pt[1] + 1.0);
            }
        }
        if max[0] <= min[0] {
            continue;
        }
        let shift = [-(min[0] as i64) + 1, -(min[1] as i64) + 1];
        // labels draw top-left: canvas must fit the widest one
        let label_w = events
            .iter()
            .flatten()
            .map(|(n, _)| n.chars().count() as u32 * 6)
            .max()
            .unwrap_or(0)
            + 2;
        let label_h = events
            .iter()
            .map(|e| e.len() as u32 * 8)
            .max()
            .unwrap_or(0)
            + 1;
        let (w, h) = (
            ((max[0] - min[0]) as u32 + 2).max(label_w),
            ((max[1] - min[1]) as u32 + 2).max(label_h),
        );

        let name = anim["name"].as_str().unwrap_or("anim").replace(['/', '\\'], "_");
        let path = out_dir.join(format!("{name}.gif"));
        let mut file = fs::File::create(&path).map_err(|e| format!("{path:?}: {e}"))?;
        let mut enc = Encoder::new(&mut file, (w * scale) as u16, (h * scale) as u16, &[])
            .map_err(|e| e.to_string())?;
        enc.set_repeat(Repeat::Infinite).map_err(|e| e.to_string())?;

        for ((af, g), ev) in aframes.iter().zip(&geoms).zip(&events) {
            let mut canvas = RgbaImage::from_pixel(w, h, Rgba(BG));
            for d in &g.parts {
                blit(&mut canvas, &img_dims[d.img as usize], d, shift);
            }
            for (r, c) in &g.crects {
                outline(&mut canvas, [r[0] + shift[0] as f64, r[1] + shift[1] as f64, r[2], r[3]], *c);
            }
            for (pt, c) in &g.cpoints {
                cross(&mut canvas, [pt[0] + shift[0] as f64, pt[1] + shift[1] as f64], *c);
            }
            axis(&mut canvas, [shift[0] as f64, shift[1] as f64], [80, 220, 80]);
            for (i, (n, c)) in ev.iter().enumerate() {
                text(&mut canvas, 1, 1 + i as i64 * 8, n, *c);
            }
            let mut buf = upscale(&canvas, scale).into_raw();
            let mut frame =
                Frame::from_rgba_speed((w * scale) as u16, (h * scale) as u16, &mut buf, 10);
            frame.delay = (f64v(&af["duration_frames"]) / fps * 100.0).round().max(2.0) as u16;
            enc.write_frame(&frame).map_err(|e| e.to_string())?;
        }
        println!("{}: {} frames, {w}x{h} x{scale}", path.display(), geoms.len());
    }

    for scene in p["timeline_scenes"].as_array().cloned().unwrap_or_default() {
        render_scene(&p, &scene, &images, &img_dims, &out_dir, scale)?;
    }
    Ok(())
}

fn main() {
    if let Err(e) = run() {
        eprintln!("mse-to-gifs: {e}");
        std::process::exit(1);
    }
}
