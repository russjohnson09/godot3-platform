//! Render a Modular Sprite Editor project to one GIF per animation,
//! collision rects and control points overlaid. Preview/debug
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
    Ok(())
}

fn main() {
    if let Err(e) = run() {
        eprintln!("mse-to-gifs: {e}");
        std::process::exit(1);
    }
}
