// SPDX-FileCopyrightText: 2026 António Sarmento
// SPDX-License-Identifier: Apache-2.0

//! KeyMint HAL service for the xdplus KeyMint TA on OP-TEE, recovery build:
//! kmr-hal's binder services (Android 14 API) over a TEEC session. Same TA,
//! channel and boot info as the Android 16 service.

use kmr_hal::{keymint, secureclock, sharedsecret, SerializedChannel};
use kmr_wire::{AsCborValue, PerformOpReq, PerformOpResponse, SetHalInfoRequest, SetHalVersionRequest};
use log::{error, info};
use std::ffi::CString;
use std::ops::DerefMut;
use std::sync::{Arc, Mutex};

const XDKM_CMD_PROCESS: u32 = 0;
const XDKM_CMD_BOOT_INFO: u32 = 1;
const XDKM_MAX_MSG: usize = 64 * 1024;
const TEEC_ERROR_TARGET_DEAD: u32 = 0xffff_3024;
// What Android's HAL reported to the TA. Keys are bound to those versions;
// reporting TWRP's own would refuse them, and higher ones would upgrade them
// past Android's reach. /metadata on a metadata-encryption build.
const HAL_INFO_FILES: [&str; 2] = ["/metadata/keymint/halinfo", "/data/vendor_de/keymint/halinfo"];

/// Android's (os_version, os_patchlevel, vendor_patchlevel, boot_patchlevel).
fn android_info() -> Option<(u32, u32, u32, u32)> {
    let s = HAL_INFO_FILES.iter().find_map(|f| std::fs::read_to_string(f).ok())?;
    let v: Vec<u32> = s.split_whitespace().filter_map(|x| x.parse().ok()).collect();
    (v.len() == 4).then(|| (v[0], v[1], v[2], v[3]))
}

extern "C" {
    fn xdkm_open() -> i32;
    fn xdkm_close();
    fn xdkm_call(cmd: u32, req: *const u8, req_len: usize, rsp: *mut u8, rsp_cap: usize, rsp_len: *mut usize) -> u32;
}

fn call(cmd: u32, req: &[u8], rsp: Option<&mut Vec<u8>>) -> u32 {
    let mut len = 0usize;
    let (p, cap) = match &rsp {
        Some(v) => (v.as_ptr() as *mut u8, v.len()),
        None => (std::ptr::null_mut(), 0),
    };
    // SAFETY: `req` is readable for its length and `p` writable for `cap`.
    let r = unsafe { xdkm_call(cmd, req.as_ptr(), req.len(), p, cap, &mut len) };
    if let Some(v) = rsp {
        v.truncate(len.min(cap));
    }
    r
}

#[derive(Debug)]
struct TeeChannel;

impl SerializedChannel for TeeChannel {
    const MAX_SIZE: usize = XDKM_MAX_MSG;

    fn execute(&mut self, req: &[u8]) -> binder::Result<Vec<u8>> {
        let mut rsp = vec![0u8; XDKM_MAX_MSG];
        let mut r = call(XDKM_CMD_PROCESS, req, Some(&mut rsp));
        if r == TEEC_ERROR_TARGET_DEAD {
            // The TA restarts with no per-boot state; keys agreed this boot are lost.
            error!("KeyMint TA died; reopening it");
            if let Err(e) = restart_ta(self) {
                error!("KeyMint TA restart failed: {e}");
            }
            rsp = vec![0u8; XDKM_MAX_MSG];
            r = call(XDKM_CMD_PROCESS, req, Some(&mut rsp));
        }
        if r != 0 {
            error!("KeyMint TA call failed: {r:#x}");
            return Err(binder::Status::new_exception(
                binder::ExceptionCode::TRANSACTION_FAILED,
                Some(&CString::new(format!("KeyMint TA call failed: {r:#x}")).unwrap()),
            ));
        }
        Ok(rsp)
    }
}

/// YYYYMMDD from a YYYY-MM-DD property.
fn patchlevel(prop: &str) -> u32 {
    let v = rustutils::system_properties::read(prop).ok().flatten().unwrap_or_default();
    v.replace('-', "").parse().unwrap_or(0)
}

fn vbmeta_digest() -> [u8; 32] {
    let mut d = [0u8; 32];
    let v = rustutils::system_properties::read("ro.boot.vbmeta.digest").ok().flatten().unwrap_or_default();
    for (i, b) in d.iter_mut().enumerate() {
        *b = v.get(2 * i..2 * i + 2).and_then(|h| u8::from_str_radix(h, 16).ok()).unwrap_or(0);
    }
    d
}

/// Open the TA's session and hand it the boot and HAL info.
fn start_ta(ch: &mut TeeChannel) -> Result<(), String> {
    // SAFETY: plain call; opens the process' single session.
    if unsafe { xdkm_open() } != 0 {
        return Err("cannot open a session to the KeyMint TA".to_string());
    }
    // The TA takes the boot state from the platform; only these two come from here.
    let mut boot = vbmeta_digest().to_vec();
    let boot_patch = android_info().map(|i| i.3).unwrap_or_else(|| match patchlevel("ro.vendor.boot_security_patch") {
        0 => patchlevel("ro.build.version.security_patch"),
        p => p,
    });
    boot.extend_from_slice(&boot_patch.to_le_bytes());
    let r = call(XDKM_CMD_BOOT_INFO, &boot, None);
    if r != 0 {
        error!("boot info refused: {r:#x}");
    }
    hal_info(ch)
}

fn restart_ta(ch: &mut TeeChannel) -> Result<(), String> {
    // SAFETY: plain call; closes the dead session.
    unsafe { xdkm_close() };
    start_ta(ch)
}

fn send(ch: &mut TeeChannel, req: PerformOpReq) -> Result<(), String> {
    let data = req.into_vec().map_err(|e| format!("encode: {e:?}"))?;
    let rsp = ch.execute(&data).map_err(|e| format!("{e:?}"))?;
    let r = PerformOpResponse::from_slice(&rsp).map_err(|e| format!("decode: {e:?}"))?;
    match r.error_code {
        0 => Ok(()),
        e => Err(format!("TA error {e}")),
    }
}

/// kmr-hal's send_hal_info, with the vendor patch level falling back to the
/// platform's when the vendor does not set it.
fn hal_info(ch: &mut TeeChannel) -> Result<(), String> {
    let release = rustutils::system_properties::read("ro.build.version.release").ok().flatten().unwrap_or_default();
    let mut parts = release.split('.').map(|p| p.parse::<u32>().unwrap_or(0));
    let os_version = parts.next().unwrap_or(0) * 10000 + parts.next().unwrap_or(0) * 100 + parts.next().unwrap_or(0);
    let os_patch = patchlevel("ro.build.version.security_patch");
    let vendor_patch = match patchlevel("ro.vendor.build.security_patch") {
        0 => os_patch,
        p => p,
    };
    let mut req = SetHalInfoRequest { os_version, os_patchlevel: os_patch / 100, vendor_patchlevel: vendor_patch };
    match android_info() {
        Some((v, p, vp, _)) => {
            req = SetHalInfoRequest { os_version: v, os_patchlevel: p, vendor_patchlevel: vp };
        }
        None => error!("no {HAL_INFO_FILES:?}: reporting recovery's own versions"),
    }
    info!("HAL->TA: environment info is {req:?}");
    send(ch, PerformOpReq::SetHalInfo(req))?;
    // Android 14's KeyMint AIDL is version 3.
    send(ch, PerformOpReq::SetHalVersion(SetHalVersionRequest { aidl_version: 300 }))
}

#[derive(Debug)]
struct HalServiceError(String);

impl From<String> for HalServiceError {
    fn from(s: String) -> Self {
        Self(s)
    }
}

fn main() {
    if let Err(HalServiceError(e)) = inner_main() {
        panic!("HAL service failed: {e:?}");
    }
}

fn inner_main() -> Result<(), HalServiceError> {
    android_logger::init_once(
        android_logger::Config::default()
            .with_tag("keymint-xdplus")
            .with_max_level(log::LevelFilter::Info)
            .with_log_buffer(android_logger::LogId::System),
    );
    std::panic::set_hook(Box::new(|p| error!("{p}")));
    let instance = std::env::args().nth(1).unwrap_or_else(|| "default".to_string());
    info!("KeyMint HAL for the OP-TEE TA starting, instance {instance}");

    binder::ProcessState::start_thread_pool();
    let channel = Arc::new(Mutex::new(TeeChannel));
    start_ta(channel.lock().unwrap().deref_mut()).map_err(|e| format!("Failed to start the KeyMint TA: {e}"))?;
    let add = |name: String, b: binder::SpIBinder| {
        binder::add_service(&name, b).map_err(|e| HalServiceError(format!("Failed to register {name}: {e:?}")))
    };
    add(
        format!("android.hardware.security.keymint.IKeyMintDevice/{instance}"),
        keymint::Device::new_as_binder(channel.clone()).as_binder(),
    )?;
    add(
        format!("android.hardware.security.secureclock.ISecureClock/{instance}"),
        secureclock::Device::new_as_binder(channel.clone()).as_binder(),
    )?;
    add(
        format!("android.hardware.security.sharedsecret.ISharedSecret/{instance}"),
        sharedsecret::Device::new_as_binder(channel.clone()).as_binder(),
    )?;
    info!("Joining thread pool now.");
    binder::ProcessState::join_thread_pool();
    Ok(())
}
