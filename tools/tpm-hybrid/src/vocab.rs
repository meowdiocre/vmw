//! SCM_RIGHTS helpers and the TPM 2.0 command vocabulary the router uses.
//!
//! QEMU hands the data-channel socket to swtpm as ancillary data on the
//! control channel, so the proxy has to speak sendmsg/recvmsg directly.

use std::io;
use std::os::unix::io::RawFd;

/// Receive exactly `n` bytes and at most one attached fd.
pub fn recv_with_fd(fd: RawFd, n: usize) -> io::Result<(Vec<u8>, Option<RawFd>)> {
    let mut buf = vec![0u8; n];
    let mut iov = libc::iovec {
        iov_base: buf.as_mut_ptr() as *mut libc::c_void,
        iov_len: n,
    };
    // Room for one SCM_RIGHTS header plus one fd.
    let mut cmsg_buf = [0u8; 64];
    let mut msg: libc::msghdr = unsafe { std::mem::zeroed() };
    msg.msg_iov = &mut iov;
    msg.msg_iovlen = 1;
    msg.msg_control = cmsg_buf.as_mut_ptr() as *mut libc::c_void;
    msg.msg_controllen = cmsg_buf.len();

    let got = unsafe { libc::recvmsg(fd, &mut msg, libc::MSG_WAITALL) };
    if got < 0 {
        return Err(io::Error::last_os_error());
    }
    buf.truncate(got as usize);

    let mut out_fd = None;
    unsafe {
        let mut cmsg = libc::CMSG_FIRSTHDR(&msg);
        while !cmsg.is_null() {
            if (*cmsg).cmsg_level == libc::SOL_SOCKET && (*cmsg).cmsg_type == libc::SCM_RIGHTS {
                let p = libc::CMSG_DATA(cmsg) as *const RawFd;
                out_fd = Some(std::ptr::read_unaligned(p));
                break;
            }
            cmsg = libc::CMSG_NXTHDR(&msg, cmsg);
        }
    }
    Ok((buf, out_fd))
}

/// Send `data` with `fd` attached as SCM_RIGHTS.
pub fn send_with_fd(sock: RawFd, data: &[u8], fd: RawFd) -> io::Result<()> {
    let mut iov = libc::iovec {
        iov_base: data.as_ptr() as *mut libc::c_void,
        iov_len: data.len(),
    };
    let mut cmsg_buf = [0u8; 64];
    let mut msg: libc::msghdr = unsafe { std::mem::zeroed() };
    msg.msg_iov = &mut iov;
    msg.msg_iovlen = 1;
    msg.msg_control = cmsg_buf.as_mut_ptr() as *mut libc::c_void;
    msg.msg_controllen = unsafe { libc::CMSG_SPACE(std::mem::size_of::<RawFd>() as u32) } as usize;

    unsafe {
        let cmsg = libc::CMSG_FIRSTHDR(&msg);
        (*cmsg).cmsg_level = libc::SOL_SOCKET;
        (*cmsg).cmsg_type = libc::SCM_RIGHTS;
        (*cmsg).cmsg_len = libc::CMSG_LEN(std::mem::size_of::<RawFd>() as u32) as usize;
        std::ptr::write_unaligned(libc::CMSG_DATA(cmsg) as *mut RawFd, fd);
    }

    let sent = unsafe { libc::sendmsg(sock, &msg, 0) };
    if sent < 0 {
        return Err(io::Error::last_os_error());
    }
    Ok(())
}

// ---- swtpm control channel ------------------------------------------------

pub const CMD_GET_CAPABILITY: u32 = 0x01;
pub const CMD_INIT: u32 = 0x02;
pub const CMD_SHUTDOWN: u32 = 0x03;
pub const CMD_GET_TPMESTABLISHED: u32 = 0x04;
pub const CMD_SET_LOCALITY: u32 = 0x05;
pub const CMD_HASH_START: u32 = 0x06;
pub const CMD_HASH_DATA: u32 = 0x07;
pub const CMD_HASH_END: u32 = 0x08;
pub const CMD_CANCEL_TPM_CMD: u32 = 0x09;
pub const CMD_STORE_VOLATILE: u32 = 0x0a;
pub const CMD_RESET_TPMESTABLISHED: u32 = 0x0b;
pub const CMD_GET_STATEBLOB: u32 = 0x0c;
pub const CMD_SET_STATEBLOB: u32 = 0x0d;
pub const CMD_STOP: u32 = 0x0e;
pub const CMD_GET_CONFIG: u32 = 0x0f;
pub const CMD_SET_DATAFD: u32 = 0x10;
pub const CMD_SET_BUFFERSIZE: u32 = 0x11;
pub const CMD_GET_INFO: u32 = 0x12;
pub const CMD_LOCK_STORAGE: u32 = 0x13;

/// Bytes QEMU sends after the command word, per command.
pub fn ctrl_req_len(cmd: u32) -> usize {
    match cmd {
        CMD_SET_LOCALITY => 1,
        CMD_HASH_DATA => 4 + 4096,
        CMD_GET_STATEBLOB => 12,
        CMD_SET_STATEBLOB => 12 + 3072,
        CMD_SET_BUFFERSIZE => 4,
        _ => 0,
    }
}

/// Bytes swtpm returns, per command. Used to relay responses unchanged.
pub fn ctrl_resp_len(cmd: u32) -> usize {
    match cmd {
        CMD_GET_CAPABILITY => 8,
        CMD_HASH_START | CMD_HASH_END => 4,
        CMD_SET_LOCALITY => 4,
        CMD_GET_TPMESTABLISHED => 5,
        CMD_RESET_TPMESTABLISHED => 4,
        CMD_GET_STATEBLOB => 4 + 4 + 4 + 4 + 3072,
        CMD_GET_CONFIG => 4 + 4 + 4 + 4 + 64,
        CMD_GET_INFO => 4 + 3072,
        CMD_SET_DATAFD | CMD_SET_BUFFERSIZE | CMD_LOCK_STORAGE => 4,
        _ => 4,
    }
}

// ---- TPM 2.0 command vocabulary ------------------------------------------

pub const CC_NV_READPUBLIC: u32 = 0x0000_0169;
pub const CC_NV_READ: u32 = 0x0000_014E;
pub const CC_NV_WRITE: u32 = 0x0000_0137;
pub const CC_NV_DEFINESPACE: u32 = 0x0000_012A;
pub const CC_GETCAPABILITY: u32 = 0x0000_017A;
pub const CC_CREATEPRIMARY: u32 = 0x0000_0131;
pub const CC_ACTIVATECREDENTIAL: u32 = 0x0000_0147;
pub const CC_MAKECREDENTIAL: u32 = 0x0000_0163;
pub const CC_QUOTE: u32 = 0x0000_0158;
pub const CC_SIGN: u32 = 0x0000_015D;
pub const CC_PCR_EXTEND: u32 = 0x0000_0182;
pub const CC_PCR_READ: u32 = 0x0000_017E;
pub const CC_PCR_RESET: u32 = 0x0000_013D;
pub const CC_PCR_EVENT: u32 = 0x0000_0185;

pub struct Header {
    pub tag: u16,
    pub size: usize,
    pub code: u32,
}

pub fn parse_header(cmd: &[u8]) -> Option<Header> {
    if cmd.len() < 10 {
        return None;
    }
    let tag = u16::from_be_bytes([cmd[0], cmd[1]]);
    let size = u32::from_be_bytes([cmd[2], cmd[3], cmd[4], cmd[5]]) as usize;
    let code = u32::from_be_bytes([cmd[6], cmd[7], cmd[8], cmd[9]]);
    if size < 10 || size > 4096 {
        return None;
    }
    Some(Header { tag, size, code })
}

/// NV index named by an NV_Read or NV_ReadPublic command, if any.
pub fn nv_index(cmd: &[u8], code: u32) -> Option<u32> {
    match code {
        CC_NV_READPUBLIC => {
            if cmd.len() >= 14 {
                Some(u32::from_be_bytes([cmd[10], cmd[11], cmd[12], cmd[13]]))
            } else {
                None
            }
        }
        CC_NV_READ => {
            // authHandle(4) nvIndex(4) ...
            if cmd.len() >= 18 {
                Some(u32::from_be_bytes([cmd[14], cmd[15], cmd[16], cmd[17]]))
            } else {
                None
            }
        }
        _ => None,
    }
}

pub fn is_ek_cert_index(idx: u32) -> bool {
    matches!(idx, 0x01C0_0002 | 0x01C0_000A | 0x01C0_0016)
}

pub fn is_pcr_command(code: u32) -> bool {
    matches!(code, CC_PCR_EXTEND | CC_PCR_READ | CC_PCR_RESET | CC_PCR_EVENT)
}

pub fn is_host_forwarded(code: u32) -> bool {
    matches!(
        code,
        CC_CREATEPRIMARY | CC_ACTIVATECREDENTIAL | CC_MAKECREDENTIAL
    )
}
