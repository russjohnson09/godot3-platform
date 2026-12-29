# GDNative over wasm: build + debugging history

How `pacman-sim` was made to run inside the HTML5 export, and every
dead end hit along the way. Read this before touching the web build.

## Anatomy of the export

Three wasm binaries ship in `builds/web/` — all required:

| File | Role |
|---|---|
| `index.wasm` (~1.6 MB) | **Main module** — the relocatable host: Emscripten runtime, libc/system libs, owns the shared memory + function table. Thin on purpose. |
| `index.side.wasm` (~21 MB) | **The engine itself**, built position-independent and loaded *as a dynamic library* by the host at boot. |
| `libpacman_sim_web.so` (~74 KB) | **Our sim** — another side module, `dlopen`ed when the GDNative lib initializes. |

Browsers have no `dlopen`, so Emscripten emulates it: every loadable
binary is a *side module* linking into the main module's shared
memory and table. A normal wasm engine binary could never load
`pacman_sim` — so in the GDNative export variant Godot inverts the
usual arrangement: the thin host owns the runtime, and the engine
becomes a side module loaded at startup, exactly like our lib.

The `.so` suffix on our lib is a naming trick only — the bytes are
real wasm. See "The fix" below for why the name matters.

## Toolchain version saga

- Official Godot **3.6** export templates were built with emsdk
  **3.1.39** (LLVM 17). The side module must be compiled with the
  same emsdk so the dylink ABI and wasm-opt version line up.
- rustc **1.100** emits `wasm-opt` flags (e.g.
  `--enable-bulk-memory-opt`) that 3.1.39's bundled binaryen does not
  understand — link fails. Pinned to rustc **1.75.0**, the LLVM-17
  era matching that emsdk.
- `wasm32-unknown-emscripten` side modules need the PIC sysroot:
  `embuilder build libc --pic` after activating the SDK, or linking
  fails looking for `libc_pic`.
- `Cargo.lock` stays at **version 3** so the pinned 1.75 cargo can
  parse it.
- Final flags: `RUSTFLAGS="-Clink-arg=-sSIDE_MODULE=2 -Cpanic=abort"`
  → `target/wasm32-unknown-emscripten/release/pacman_sim.wasm`
  (~73 KB). `SIDE_MODULE=2` disables the startup init code Godot
  doesn't want.

## The browser dlsym mystery

Symptom: page loads, boot menu renders, selecting the game prints

    Can't resolve symbol godot_gdnative_init.
    Tried to lookup unknown symbol "godot_gdnative_init" in
    dynamic lib: libpacman_sim.wasm.

What was verified, in order:

1. `wasm-dis` on the side module: `dylink.0` custom section is first,
   `godot_gdnative_init` / `_nativescript_init` / `godot_gdnative_singleton`
   / `godot_nativescript_terminate` all exported. Structurally valid.
2. Standalone dltest: emcc `MAIN_MODULE=2` main + our wasm under
   node — `dlopen`/`dlsym` both succeed. **The wasm is not the bug.**
3. HTTP server log: `libpacman_sim.wasm` is **never fetched**. Six
   engine files per load, no more.
4. `config["gdnativeLibs"]` in `index.html` correctly lists the lib,
   and `index.js` calls
   `loadDynamicLibrary(lib, {loadAsync: true})` for each at init.
5. Emscripten's `dlopenInternal`/`loadDynamicLibrary`
   (`src/library_dylink.js`): on a name miss it creates a fresh DSO
   with `exports = 'loading'`; `dlsym` errors with exactly the seen
   message when `lib.exports` lacks the symbol — or is a stub.
6. Root cause in `index.js`: Godot's `Module.locateFile` rewrites
   **every** path ending in `.wasm` to `${loadPath}.wasm`:

       } else if (path.endsWith('.wasm')) {
           return `${loadPath}.wasm`;
       }

   So the async preload fetched **`index.wasm` — the host module,
   not our lib** — instantiated it, and stored its exports on the DSO
   named `libpacman_sim.wasm`. `dlopen` found the DSO fine; `dlsym`
   correctly reported that the host exports no
   `godot_gdnative_init`.

## The fix: name it `.so`

`locateFile` only special-cases `.worker.js`, `.audio.worklet.js`,
`.js`, `.side.wasm`, and `.wasm`. Any other name is returned
unchanged. Renaming the staged lib to `libpacman_sim_web.so`
(`HTML5.wasm32` entry in `pacman_sim.gdnlib` + staging step in
`scripts/build-pacman-sim.sh`) makes the preload fetch the real
bytes, instantiate the real side module, and dlsym resolves.
`.so` is also the conventional suffix Emscripten uses for side
modules (its `canHandle` preload check even requires it), so this
aligns with upstream assumptions rather than fighting them.

## Second bug: signature mismatch at `call_indirect`

With the real bytes loading, the next console error was
`RuntimeError: function signature mismatch`. wasm `call_indirect`
checks **return types too** — unlike native, where a stray return
register is ignored. Our `godot_nativescript_init` returned `u8`;
the engine invokes it through a `void (*)(void *)` typedef
(`nativescript.cpp` init path). One-line fix in `godot.rs` — return
`()`. When adding new engine-facing callbacks, match the header
signature *exactly* — wasm is unforgiving where native ABI is lax.

## Export gotchas worth remembering

- The `--export` output path is **project-relative**
  (`builds/web/index.html`), and `DirAccess` must already exist —
  otherwise `export_project` returns `ERR_FILE_BAD_PATH` and the
  only printed output is "Project export for preset failed."
- `add_message` export diagnostics do **not** print to stdout in
  `--no-window` exports — silent failures are normal.
- `godot/builds/` contains a `.gdignore` so exported artifacts
  (PNGs, wasm, pck) are never re-imported as project resources.
  Without it, re-exporting into a populated dir made the editor
  import `index.png`, creating stale `.import` sidecars that then
  poisoned later exports.
- `gdnative/bin/` is gitignored — all binaries (dll/so/wasm-named-so)
  are staged by the build scripts.

## Verification

Local server: `python -m http.server <port>` inside
`godot/builds/web/`, load `index.html`, pick "technically pacman".
Confirmed working end-to-end: `index.side.wasm` + `index.pck` +
`libpacman_sim_web.so` fetch once each, the side module instantiates
at init, `dlopen`/`dlsym` at scene load hit the resolved DSO, and
the game plays. Deploy = copy `builds/web/` to any static host.
