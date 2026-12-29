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
pub extern "C" fn godot_nativescript_init(handle: *mut c_void) -> u8 {
    unsafe {
        register_class(handle);
        1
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
        b"PongSim\0".as_ptr(),
        b"Reference\0".as_ptr(),
        create,
        destroy,
    );
    register_method(handle, b"step\0", 0);
    register_method(handle, b"ball_x\0", 1);
    register_method(handle, b"ball_y\0", 2);
    register_method(handle, b"paddle_left_y\0", 3);
    register_method(handle, b"paddle_right_y\0", 4);
    register_method(handle, b"score\0", 5);
    register_method(handle, b"phase\0", 6);
    register_method(handle, b"set_ai\0", 7);
    register_method(handle, b"reset\0", 8);
}

unsafe fn register_method(handle: *mut c_void, name: &'static [u8], tag: usize) {
    let m = InstanceMethod {
        method: Some(dispatch),
        method_data: tag as *mut c_void,
        free_func: None,
    };
    ((*NS).register_method.unwrap())(
        handle,
        b"PongSim\0".as_ptr(),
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
unsafe fn arg_real(args: *mut *mut Variant, i: isize) -> f64 {
    ((*CORE).godot_variant_as_real.unwrap())(*args.offset(i))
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
            // step(input:int, dt:real) -> int (EV_* bitflags)
            let input = if num_args > 0 { arg_int(args, 0) } else { 0 };
            let dt = if num_args > 1 { arg_real(args, 1) } else { 0.0 };
            ret_int(sim.step(input as u32, dt as f32) as i64)
        }
        1 => ret_real(sim.ball[0] as f64),
        2 => ret_real(sim.ball[1] as f64),
        3 => ret_real(sim.paddle_y[0] as f64),
        4 => ret_real(sim.paddle_y[1] as f64),
        5 => {
            let side = if num_args > 0 { arg_int(args, 0) } else { 0 };
            ret_int(sim.score[side as usize] as i64)
        }
        6 => ret_int(sim.phase as i64),
        7 => {
            if num_args > 0 {
                sim.ai = arg_int(args, 0) != 0;
            }
            Variant([0; 24])
        }
        8 => {
            *sim = Sim::new();
            Variant([0; 24])
        }
        _ => Variant([0; 24]),
    }
}
