//! GDNative FFI layer - the only engine-aware file.
//!
//! Hand-rolled against godot_headers (branch 3.6, vendored in
//! `godot_headers/`): the gdnative crate/bindgen fails on modern
//! toolchains, and this surface is small enough to own outright.
//! CoreApi layout is generated from the real header so field offsets
//! are correct by construction.

use crate::core_api::*;
use crate::sim::Sim;
use core::ffi::c_void;

const GDNATIVE_EXT_NATIVESCRIPT: u32 = 1;

static mut CORE: *const CoreApi = core::ptr::null();
static mut NS: *const NativescriptApi = core::ptr::null();

// ---- entry points Godot calls -------------------------------------------

#[no_mangle]
pub extern "C" fn godot_gdnative_init(opts: *mut GdnativeInitOptions) {
    unsafe {
        CORE = (*opts).api_struct;
        for i in 0..(*CORE).num_extensions as isize {
            let ext = *(*CORE).extensions.offset(i);
            if (*ext).type_ == GDNATIVE_EXT_NATIVESCRIPT {
                NS = ext as *const NativescriptApi;
            }
        }
    }
}

#[no_mangle]
pub extern "C" fn godot_gdnative_terminate(_opts: *mut c_void) {}

#[no_mangle]
pub extern "C" fn godot_nativescript_init(handle: *mut c_void) {
    // void return: the engine invokes this through (void (*)(void *))
    // and wasm call_indirect type-checks the signature exactly.
    unsafe {
        register_class(handle);
    }
}

#[no_mangle]
pub extern "C" fn godot_nativescript_terminate(_handle: *mut c_void) {}

// ---- class registration --------------------------------------------------

unsafe fn register_class(handle: *mut c_void) {
    let create = InstanceCreateFunc {
        create_func: Some(sim_create),
        method_data: core::ptr::null_mut(),
        free_func: None,
    };
    let destroy = InstanceDestroyFunc {
        destroy_func: Some(sim_destroy),
        method_data: core::ptr::null_mut(),
        free_func: None,
    };
    ((*NS).register_class.unwrap())(
        handle,
        b"PacmanSim\0".as_ptr(),
        b"Reference\0".as_ptr(),
        create,
        destroy,
    );
    register_method(handle, b"step\0", 0);
    register_method(handle, b"pac_x\0", 1);
    register_method(handle, b"pac_y\0", 2);
    register_method(handle, b"pac_dir\0", 3);
    register_method(handle, b"ghost_x\0", 4);
    register_method(handle, b"ghost_y\0", 5);
    register_method(handle, b"ghost_dir\0", 6);
    register_method(handle, b"ghost_state\0", 7);
    register_method(handle, b"maze\0", 8);
    register_method(handle, b"score\0", 9);
    register_method(handle, b"lives\0", 10);
    register_method(handle, b"level\0", 11);
    register_method(handle, b"dots_left\0", 12);
    register_method(handle, b"mode\0", 13);
    // tags 14-19: phase, fright_timer, fruit_x/y, fruit_kind, reset
    register_method(handle, b"ghost_target_x\0", 20);
    register_method(handle, b"ghost_target_y\0", 21);
    register_method(handle, b"fright_flash\0", 22);
    register_method(handle, b"ghost_frightened\0", 23);
    register_method(handle, b"ghost_next_dir\0", 24);
    register_method(handle, b"phase\0", 14);
    register_method(handle, b"fright_timer\0", 15);
    register_method(handle, b"fruit_x\0", 16);
    register_method(handle, b"fruit_y\0", 17);
    register_method(handle, b"fruit_kind\0", 18);
    register_method(handle, b"reset\0", 19);
}

unsafe fn register_method(handle: *mut c_void, name: &'static [u8], tag: usize) {
    let m = InstanceMethod {
        method: Some(dispatch),
        method_data: tag as *mut c_void,
        free_func: None,
    };
    ((*NS).register_method.unwrap())(
        handle,
        b"PacmanSim\0".as_ptr(),
        name.as_ptr(),
        MethodAttributes { rpc_type: 0 },
        m,
    );
}

// ---- Sim lifecycle (user_data is a Box<Sim>) ------------------------------

unsafe extern "C" fn sim_create(_obj: *mut c_void, _md: *mut c_void) -> *mut c_void {
    Box::into_raw(Box::new(Sim::new())) as *mut c_void
}

unsafe extern "C" fn sim_destroy(_obj: *mut c_void, _md: *mut c_void, data: *mut c_void) {
    drop(Box::from_raw(data as *mut Sim));
}

// ---- method dispatch ------------------------------------------------------

unsafe fn arg_int(args: *mut *mut Variant, i: isize) -> i64 {
    ((*CORE).godot_variant_as_int.unwrap())(*args.offset(i))
}
unsafe fn ret_real(x: f64) -> Variant {
    let mut v = Variant([0; 24]);
    ((*CORE).godot_variant_new_real.unwrap())(&mut v, x);
    v
}
unsafe fn ret_int(x: i64) -> Variant {
    let mut v = Variant([0; 24]);
    ((*CORE).godot_variant_new_int.unwrap())(&mut v, x);
    v
}
fn nil() -> Variant {
    Variant([0; 24])
}

unsafe extern "C" fn dispatch(
    _obj: *mut c_void,
    method_data: *mut c_void,
    user_data: *mut c_void,
    num_args: i32,
    args: *mut *mut Variant,
) -> Variant {
    let sim = &mut *(user_data as *mut Sim);
    match method_data as usize {
        0 => {
            // step(input:int) -> int (EV_* bitflags)
            let input = if num_args > 0 { arg_int(args, 0) } else { 0 };
            ret_int(sim.step(input as u32) as i64)
        }
        1 => ret_real(sim.pac_x as f64),
        2 => ret_real(sim.pac_y as f64),
        3 => ret_int(sim.pac_dir_i()),
        4 => ret_real(sim.ghosts[arg_int(args, 0) as usize].x as f64),
        5 => ret_real(sim.ghosts[arg_int(args, 0) as usize].y as f64),
        6 => ret_int(sim.ghost_dir_i(arg_int(args, 0) as usize)),
        7 => ret_int(sim.ghosts[arg_int(args, 0) as usize].state),
        8 => ret_int(sim.maze(arg_int(args, 0) as i32, arg_int(args, 1) as i32)),
        9 => ret_int(sim.score as i64),
        10 => ret_int(sim.lives as i64),
        11 => ret_int(sim.level as i64),
        12 => ret_int(sim.dots_left as i64),
        13 => ret_int(sim.mode),
        14 => ret_int(sim.phase),
        15 => ret_int(sim.fright_timer as i64),
        16 => ret_real(sim.fruit_x() as f64),
        17 => ret_real(sim.fruit_y() as f64),
        18 => ret_int(sim.fruit_kind()),
        19 => {
            *sim = Sim::new();
            nil()
        }
        20 => ret_int(sim.ghost_target_px(arg_int(args, 0) as usize).0 as i64),
        21 => ret_int(sim.ghost_target_px(arg_int(args, 0) as usize).1 as i64),
        22 => ret_int(sim.fright_flash_on() as i64),
        23 => ret_int(sim.ghosts[arg_int(args, 0) as usize].frightened as i64),
        24 => ret_int(sim.ghost_next_dir_i(arg_int(args, 0) as usize)),
        _ => nil(),
    }
}
