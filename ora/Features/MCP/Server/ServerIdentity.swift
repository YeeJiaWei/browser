import Darwin
import Foundation

enum ServerIdentity {
    // Tells whether the server in server.json is this Ora: live pid, same executable, listening on the port.
    static func verify(_ info: ServerInfo) -> Bool {
        guard info.pid > 0, isAlive(pid: info.pid),
              let serverPath = executablePath(pid: info.pid),
              let ownPath = executablePath(pid: getpid()),
              isSamePath(serverPath, ownPath)
        else {
            return false
        }
        return listens(ports: listeningPorts(pid: info.pid), on: info.port)
    }

    // Tells whether a process with this pid exists.
    static func isAlive(pid: Int32) -> Bool {
        kill(pid, 0) == 0 || errno == EPERM
    }

    // Tells whether two paths name the same file once symbolic links are resolved.
    static func isSamePath(_ lhs: String, _ rhs: String) -> Bool {
        resolved(lhs) == resolved(rhs)
    }

    // Tells whether a port is in a list of listening ports.
    static func listens(ports: [UInt16], on port: UInt16) -> Bool {
        ports.contains(port)
    }

    // Converts the local port of a socket (network byte order in the low 16 bits) to host order.
    static func hostPort(fromNetworkOrder value: Int32) -> UInt16 {
        UInt16(truncatingIfNeeded: value).byteSwapped
    }

    // Returns the executable path of a process, or nil when it cannot be read.
    static func executablePath(pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        return String(cString: buffer)
    }

    // Returns the local ports of the TCP sockets a process holds in the listen state.
    static func listeningPorts(pid: Int32) -> [UInt16] {
        let listSize = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
        guard listSize > 0 else { return [] }
        let count = Int(listSize) / MemoryLayout<proc_fdinfo>.stride
        var descriptors = [proc_fdinfo](repeating: proc_fdinfo(), count: count)
        let written = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, &descriptors, listSize)
        guard written > 0 else { return [] }
        var ports: [UInt16] = []
        for descriptor in descriptors.prefix(Int(written) / MemoryLayout<proc_fdinfo>.stride)
            where descriptor.proc_fdtype == UInt32(PROX_FDTYPE_SOCKET) {
            var socket = socket_fdinfo()
            let size = proc_pidfdinfo(
                pid,
                descriptor.proc_fd,
                PROC_PIDFDSOCKETINFO,
                &socket,
                Int32(MemoryLayout<socket_fdinfo>.size)
            )
            guard size == Int32(MemoryLayout<socket_fdinfo>.size),
                  socket.psi.soi_kind == Int32(SOCKINFO_TCP),
                  socket.psi.soi_proto.pri_tcp.tcpsi_state == TSI_S_LISTEN
            else {
                continue
            }
            ports.append(hostPort(fromNetworkOrder: socket.psi.soi_proto.pri_tcp.tcpsi_ini.insi_lport))
        }
        return ports
    }

    private static func resolved(_ path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
    }
}
