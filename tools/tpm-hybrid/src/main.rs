//! Split-routing TPM 2.0 proxy between QEMU and swtpm.
//!
//! QEMU connects to the control socket that swtpm used to own. The proxy
//! relays every control message to a second swtpm control socket, except
//! CMD_SET_DATAFD, which carries the data-channel socket as SCM_RIGHTS. For
//! that message the proxy swaps in its own socketpair end, so TPM commands
//! pass through the router below.
//!
//! Routing:
//!   NV_ReadPublic / NV_Read on 0x01C00002, 0x01C0000A, 0x01C00016
//!       answered from --ek-cert when given, otherwise passed to swtpm
//!   CreatePrimary, ActivateCredential, MakeCredential
//!       forwarded to --host-tpm when given, otherwise passed to swtpm
//!   PCR_Extend, PCR_Read, PCR_Reset, PCR_Event
//!       always swtpm, so guest PCRs never touch the host TPM
//!   everything else
//!       swtpm
//!
//! See docs/tpm/attestation.md for why a hardware quote cannot cover guest
//! PCRs.

mod proto;

use proto::*;
use sha2::{Digest, Sha256};
use std::fs;
use std::io::{self, Read, Write};
use std::os::unix::io::{AsRawFd, RawFd};
use std::os::unix::net::{UnixListener, UnixStream};
use std::path::PathBuf;
use std::process::exit;
use std::sync::Arc;

struct Config {
    listen: PathBuf,
    upstream: PathBuf,
    host_tpm: Option<PathBuf>,
    ek_cert: Option<Vec<u8>>,
    verbose: bool,
}

fn usage() -> ! {
    eprintln!(
        "usage: tpm-hybrid --listen <sock> --upstream <swtpm sock> \
         [--host-tpm /dev/tpmrm0] [--ek-cert <der>] [--verbose]\n\
         \n\
         Point the QEMU chardev at --listen and start swtpm with --ctrl on\n\
         --upstream instead of the socket QEMU uses."
    );
    exit(2)
}

fn parse_args() -> Config {
    let mut listen = None;
    let mut upstream = None;
    let mut host_tpm = None;
    let mut ek_cert = None;
    let mut verbose = false;

    let mut it = std::env::args().skip(1);
    while let Some(a) = it.next() {
        match a.as_str() {
            "--listen" => listen = it.next().map(PathBuf::from),
            "--upstream" => upstream = it.next().map(PathBuf::from),
            "--host-tpm" => host_tpm = it.next().map(PathBuf::from),
            "--ek-cert" => {
                let p = it.next().unwrap_or_else(|| usage());
                match fs::read(&p) {
                    Ok(v) => ek_cert = Some(v),
                    Err(e) => {
                        eprintln!("cannot read {p}: {e}");
                        exit(2)
                    }
                }
            }
            "--verbose" => verbose = true,
            _ => usage(),
        }
    }
    Config {
        listen: listen.unwrap_or_else(|| usage()),
        upstream: upstream.unwrap_or_else(|| usage()),
        host_tpm,
        ek_cert,
        verbose,
    }
}

/// Read one TPM command from a stream. Returns None on clean EOF.
fn read_cmd(s: &mut impl Read) -> io::Result<Option<Vec<u8>>> {
    let mut head = [0u8; 10];
    match s.read_exact(&mut head) {
        Ok(()) => {}
        Err(e) if e.kind() == io::ErrorKind::UnexpectedEof => return Ok(None),
        Err(e) => return Err(e),
    }
    let size = u32::from_be_bytes([head[2], head[3], head[4], head[5]]) as usize;
    if !(10..=4096).contains(&size) {
        return Err(io::Error::new(io::ErrorKind::InvalidData, "bad size"));
    }
    let mut buf = vec![0u8; size];
    buf[..10].copy_from_slice(&head);
    s.read_exact(&mut buf[10..])?;
    Ok(Some(buf))
}

fn swtpm_roundtrip(s: &mut UnixStream, cmd: &[u8]) -> io::Result<Vec<u8>> {
    s.write_all(cmd)?;
    s.flush()?;
    let mut head = [0u8; 10];
    s.read_exact(&mut head)?;
    let size = u32::from_be_bytes([head[2], head[3], head[4], head[5]]) as usize;
    if !(10..=4096).contains(&size) {
        return Err(io::Error::new(io::ErrorKind::InvalidData, "bad resp size"));
    }
    let mut buf = vec![0u8; size];
    buf[..10].copy_from_slice(&head);
    s.read_exact(&mut buf[10..])?;
    Ok(buf)
}

fn host_roundtrip(path: &PathBuf, cmd: &[u8]) -> io::Result<Vec<u8>> {
    let mut f = fs::OpenOptions::new().read(true).write(true).open(path)?;
    f.write_all(cmd)?;
    let mut head = [0u8; 10];
    f.read_exact(&mut head)?;
    let size = u32::from_be_bytes([head[2], head[3], head[4], head[5]]) as usize;
    let mut buf = vec![0u8; size];
    buf[..10].copy_from_slice(&head);
    f.read_exact(&mut buf[10..])?;
    Ok(buf)
}

/// TPMT_NV_PUBLIC for a read-only, platform-created endorsement index.
fn nv_public(index: u32, data_size: u16) -> Vec<u8> {
    let mut v = Vec::new();
    v.extend_from_slice(&index.to_be_bytes());
    v.extend_from_slice(&0x000Bu16.to_be_bytes()); // SHA-256
    v.extend_from_slice(&0x420F_0408u32.to_be_bytes()); // PPWRITE|OWNERWRITE|AUTHWRITE|AUTHREAD|NO_DA|WRITTEN
    v.extend_from_slice(&0u16.to_be_bytes()); // empty authPolicy
    v.extend_from_slice(&data_size.to_be_bytes());
    v
}

fn name_of(public: &[u8]) -> Vec<u8> {
    let mut h = Sha256::new();
    h.update(public);
    let mut name = Vec::new();
    name.extend_from_slice(&0x000Bu16.to_be_bytes());
    name.extend_from_slice(&h.finalize());
    name
}

fn synthesize(cmd: &[u8], code: u32, cert: &[u8]) -> Option<Vec<u8>> {
    let idx = nv_index(cmd, code)?;
    if !is_ek_cert_index(idx) {
        return None;
    }
    let mut out = Vec::new();
    out.extend_from_slice(&0x8001u16.to_be_bytes());
    out.extend_from_slice(&0u32.to_be_bytes()); // size patched below
    out.extend_from_slice(&0u32.to_be_bytes()); // rc success

    match code {
        CC_NV_READPUBLIC => {
            let public = nv_public(idx, cert.len() as u16);
            let name = name_of(&public);
            out.extend_from_slice(&(name.len() as u16).to_be_bytes());
            out.extend_from_slice(&name);
            out.extend_from_slice(&public);
        }
        CC_NV_READ => {
            let size = u16::from_be_bytes([cmd[18], cmd[19]]) as usize;
            let off = u16::from_be_bytes([cmd[20], cmd[21]]) as usize;
            let end = (off + size).min(cert.len());
            let slice = if off < cert.len() { &cert[off..end] } else { &[][..] };
            out.extend_from_slice(&(slice.len() as u16).to_be_bytes());
            out.extend_from_slice(slice);
        }
        _ => return None,
    }
    let n = out.len() as u32;
    out[2..6].copy_from_slice(&n.to_be_bytes());
    Some(out)
}

fn route(cmd: &[u8], cfg: &Config, swtpm: &mut UnixStream) -> io::Result<Vec<u8>> {
    let h = match parse_header(cmd) {
        Some(h) => h,
        None => return swtpm_roundtrip(swtpm, cmd),
    };
    if cfg.verbose {
        eprintln!("tpm cc=0x{:08x} size={}", h.code, h.size);
    }

    if let Some(cert) = &cfg.ek_cert {
        if let Some(resp) = synthesize(cmd, h.code, cert) {
            if cfg.verbose {
                eprintln!("  served from --ek-cert");
            }
            return Ok(resp);
        }
    }
    if is_host_forwarded(h.code) {
        if let Some(p) = &cfg.host_tpm {
            if cfg.verbose {
                eprintln!("  forwarded to {}", p.display());
            }
            match host_roundtrip(p, cmd) {
                Ok(r) => return Ok(r),
                Err(e) => {
                    eprintln!("host tpm error: {e}");
                }
            }
        }
    }
    if is_pcr_command(h.code) && cfg.verbose {
        eprintln!("  local to swtpm (PCR)");
    }
    swtpm_roundtrip(swtpm, cmd)
}

fn pump(mut qemu_fd: UnixStream, mut swtpm_data: UnixStream, cfg: Arc<Config>) {
    let mut qbuf = match qemu_fd.try_clone() {
        Ok(v) => v,
        Err(_) => return,
    };
    loop {
        let cmd = match read_cmd(&mut qbuf) {
            Ok(Some(c)) => c,
            _ => break,
        };
        let resp = match route(&cmd, &cfg, &mut swtpm_data) {
            Ok(r) => r,
            Err(e) => {
                eprintln!("route error: {e}");
                break;
            }
        };
        if qemu_fd.write_all(&resp).is_err() {
            break;
        }
        let _ = qemu_fd.flush();
    }
}

fn control_loop(qemu: UnixStream, cfg: Arc<Config>) {
    let qfd = qemu.as_raw_fd();
    let mut up = match UnixStream::connect(&cfg.upstream) {
        Ok(s) => s,
        Err(e) => {
            eprintln!("cannot reach upstream {}: {e}", cfg.upstream.display());
            return;
        }
    };
    let ufd = up.as_raw_fd();

    loop {
        let (head, fd) = match recv_with_fd(qfd, 4) {
            Ok(v) => v,
            Err(_) => break,
        };
        if head.len() < 4 {
            break;
        }
        let cmd = u32::from_be_bytes([head[0], head[1], head[2], head[3]]);
        let req = ctrl_req_len(cmd);
        let payload = if req > 0 {
            let (p, _) = match recv_with_fd(qfd, req) {
                Ok(v) => v,
                Err(_) => break,
            };
            p
        } else {
            Vec::new()
        };

        if cmd == CMD_SET_DATAFD {
            // fd is QEMU's end of the data socketpair.
            let qemu_data = match fd {
                Some(f) => unsafe { <UnixStream as std::os::unix::io::FromRawFd>::from_raw_fd(f) },
                None => {
                    eprintln!("SET_DATAFD without a data fd");
                    break;
                }
            };
            let (a, b) = match UnixStream::pair() {
                Ok(v) => v,
                Err(e) => {
                    eprintln!("socketpair: {e}");
                    break;
                }
            };
            let mut msg = cmd.to_be_bytes().to_vec();
            msg.extend_from_slice(&payload);
            if let Err(e) = send_with_fd(ufd, &msg, b.as_raw_fd()) {
                eprintln!("relay SET_DATAFD: {e}");
                break;
            }
            drop(b);

            let mut resp = vec![0u8; ctrl_resp_len(cmd)];
            if up.read_exact(&mut resp).is_err() {
                break;
            }
            if qemu.as_raw_fd() != -1 {
                let mut q = &qemu;
                let _ = q.write_all(&resp);
            }

            let cfg2 = Arc::clone(&cfg);
            std::thread::spawn(move || pump(qemu_data, a, cfg2));
            continue;
        }

        let mut msg = cmd.to_be_bytes().to_vec();
        msg.extend_from_slice(&payload);
        if up.write_all(&msg).is_err() {
            break;
        }
        let mut resp = vec![0u8; ctrl_resp_len(cmd)];
        if up.read_exact(&mut resp).is_err() {
            break;
        }
        let mut q = &qemu;
        if q.write_all(&resp).is_err() {
            break;
        }
    }
}

fn main() {
    let cfg = Arc::new(parse_args());
    let _ = fs::remove_file(&cfg.listen);
    let listener = match UnixListener::bind(&cfg.listen) {
        Ok(l) => l,
        Err(e) => {
            eprintln!("bind {}: {e}", cfg.listen.display());
            exit(1)
        }
    };
    eprintln!(
        "tpm-hybrid listening on {} -> {}",
        cfg.listen.display(),
        cfg.upstream.display()
    );
    for conn in listener.incoming() {
        match conn {
            Ok(qemu) => {
                let cfg = Arc::clone(&cfg);
                std::thread::spawn(move || control_loop(qemu, cfg));
            }
            Err(e) => eprintln!("accept: {e}"),
        }
    }
}

// Keep the RawFd import used on all platforms.
const _: fn(RawFd) = |_| {};
