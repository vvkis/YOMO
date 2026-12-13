import Foundation
import AppKit
import Darwin
import SystemConfiguration

final class SystemMonitor: @unchecked Sendable {
    private let stateLock = NSLock()
    private let hostPort: mach_port_t
    private let cachedPageSize: vm_size_t
    private var cpuTimestamp = Date.distantPast
    private var prevCPUTicks: host_cpu_load_info?
    private var prevNetBytes: (iface: String, rx: UInt64, tx: UInt64, time: TimeInterval)?
    private var lastNetSpeed: (iface: String, down: Double, up: Double)?
    private var cachedRouteInfo: (ip: String, iface: String, connected: Bool, time: TimeInterval)?
    private var cpuHistory: [Double] = Array(repeating: 0, count: 24)
    private let dynamicStore: SCDynamicStore?

    private let processLock = NSLock()
    private var prevProcCPUNs: [pid_t: UInt64] = [:]
    private var prevProcSampleTime: TimeInterval?
    private var processSamplerGeneration: UInt64 = 0
    private let machTimebaseNumer: UInt64
    private let machTimebaseDenom: UInt64

    init() {
        let port = mach_host_self()
        self.hostPort = port
        var ps: vm_size_t = 0
        if host_page_size(port, &ps) != KERN_SUCCESS || ps == 0 {
            ps = vm_kernel_page_size
        }
        self.cachedPageSize = ps

        var info = mach_timebase_info_data_t(numer: 1, denom: 1)
        mach_timebase_info(&info)
        self.machTimebaseNumer = UInt64(max(1, info.numer))
        self.machTimebaseDenom = UInt64(max(1, info.denom))
        self.dynamicStore = SCDynamicStoreCreate(nil, "YOMO.Network" as CFString, nil, nil)
    }

    deinit {
        if hostPort != MACH_PORT_NULL {
            mach_port_deallocate(mach_task_self_, hostPort)
        }
    }

    func sampleCPU() -> CPUStats {
        var size = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        var info = host_cpu_load_info()
        let result = withUnsafeMutablePointer(to: &info) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { intPtr in
                host_statistics(hostPort, HOST_CPU_LOAD_INFO, intPtr, &size)
            }
        }

        var userPct = 0.0
        var sysPct = 0.0
        var totalPct = 0.0

        stateLock.lock()
        let date = Date()
        if date.timeIntervalSince(cpuTimestamp) > 12 || result != KERN_SUCCESS {
            prevCPUTicks = nil
            cpuHistory.removeAll()
        }
        cpuTimestamp = date
        if result == KERN_SUCCESS {
            if let prev = prevCPUTicks {
                let dUser = Double(info.cpu_ticks.0 &- prev.cpu_ticks.0)
                let dSys  = Double(info.cpu_ticks.1 &- prev.cpu_ticks.1)
                let dIdle = Double(info.cpu_ticks.2 &- prev.cpu_ticks.2)
                let dNice = Double(info.cpu_ticks.3 &- prev.cpu_ticks.3)
                let total = dUser + dSys + dIdle + dNice
                if total > 0 {
                    userPct = ((dUser + dNice) / total) * 100.0
                    sysPct  = (dSys / total) * 100.0
                    totalPct = min(100.0, max(0.0, userPct + sysPct))
                }
            }
            prevCPUTicks = info
        }

        cpuHistory.append(totalPct)
        if cpuHistory.count > 24 {
            cpuHistory.removeFirst(cpuHistory.count - 24)
        }
        let historySnapshot = cpuHistory
        stateLock.unlock()

        var loadAvg = [Double](repeating: 0, count: 3)
        getloadavg(&loadAvg, 3)

        return CPUStats(
            totalUsage: totalPct,
            userUsage: userPct,
            systemUsage: sysPct,
            loadAverage: String(format: "%.2f", loadAvg[0]),
            history: historySnapshot
        )
    }

    func sampleMemory() -> MemoryStats {
        let totalBytes = Double(ProcessInfo.processInfo.physicalMemory)
        let totalGB = totalBytes / 1_073_741_824.0

        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(hostPort, HOST_VM_INFO64, intPtr, &count)
            }
        }

        guard kr == KERN_SUCCESS else {
            return MemoryStats(totalGB: totalGB)
        }

        let ps = Double(cachedPageSize)

        let appPages = max(0.0, Double(vmStats.internal_page_count) - Double(vmStats.purgeable_count))
        let wiredPages = Double(vmStats.wire_count)
        let compressedPages = Double(vmStats.compressor_page_count)

        let activeGB = (appPages * ps) / 1_073_741_824.0
        let wiredGB = (wiredPages * ps) / 1_073_741_824.0
        let compressedGB = (compressedPages * ps) / 1_073_741_824.0
        let usedGB = min(totalGB, activeGB + wiredGB + compressedGB)
        let usagePct = totalGB > 0 ? min(100.0, max(0.0, (usedGB / totalGB) * 100.0)) : 0.0

        let pressure = readKernelMemoryPressure()

        return MemoryStats(
            usagePercent: usagePct,
            usedGB: usedGB,
            totalGB: totalGB,
            activeGB: activeGB,
            wiredGB: wiredGB,
            compressedGB: compressedGB,
            pressureLevel: pressure
        )
    }

    private func readKernelMemoryPressure() -> MemoryStats.Pressure {
        var level: Int32 = 1
        var size = MemoryLayout<Int32>.size
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 {
            if level >= 4 { return .critical }
            if level >= 2 { return .warning }
        }
        return .normal
    }

    func sampleDisk() -> DiskStats {
        let rootURL = URL(fileURLWithPath: "/")
        guard let values = try? rootURL.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]) else {
            return DiskStats()
        }

        let total = Double(values.volumeTotalCapacity ?? 0)
        let avail: Double
        if let important = values.volumeAvailableCapacityForImportantUsage {
            avail = Double(important)
        } else {
            avail = Double(values.volumeAvailableCapacity ?? 0)
        }

        guard total > 0 else { return DiskStats() }
        let used = max(0, total - avail)
        let gbDivisor = 1_000_000_000.0
        let totalGB = total / gbDivisor
        let usedGB = used / gbDivisor
        let availGB = avail / gbDivisor
        let pct = min(100.0, max(0.0, (used / total) * 100.0))

        return DiskStats(
            usagePercent: pct,
            usedGB: usedGB,
            totalGB: totalGB,
            availableGB: availGB
        )
    }

    /// Reads 64-bit interface byte counters via `sysctl(NET_RT_IFLIST2)` on every tick,
    /// while caching the primary interface & IPv4 lookup (`SCDynamicStore` + `getifaddrs`)
    /// so background ticks don't repeatedly walk `getifaddrs`.
    func sampleNetwork(forceRouteRefresh: Bool = false) -> NetworkStats {
        let now = ProcessInfo.processInfo.systemUptime

        stateLock.lock()
        let cached = cachedRouteInfo
        stateLock.unlock()

        let detectedIP: String
        let targetIface: String
        let connected: Bool

        if !forceRouteRefresh, let cached, (now - cached.time) < 15.0 {
            detectedIP = cached.ip
            targetIface = cached.iface
            connected = cached.connected
        } else {
            let primaryIface = readSystemPrimaryInterface()
            let (ip, activeIface, isConn) = readActiveIPv4(preferredInterface: primaryIface)
            let resolvedIface = !activeIface.isEmpty ? activeIface : primaryIface
            detectedIP = ip
            targetIface = resolvedIface
            connected = isConn

            stateLock.lock()
            cachedRouteInfo = (ip: detectedIP, iface: targetIface, connected: connected, time: now)
            stateLock.unlock()
        }

        let counters = read64BitInterfaceBytes(targetInterface: targetIface)

        var downSpeed = 0.0
        var upSpeed = 0.0

        stateLock.lock()
        if let (totalRx, totalTx) = counters {
            if let prev = prevNetBytes, prev.iface == targetIface, now - prev.time < 12 {
                let dt = now - prev.time
                if dt > 0.1 {
                    let dRx = totalRx >= prev.rx ? Double(totalRx - prev.rx) : 0
                    let dTx = totalTx >= prev.tx ? Double(totalTx - prev.tx) : 0
                    downSpeed = dRx / dt
                    upSpeed = dTx / dt
                    prevNetBytes = (targetIface, totalRx, totalTx, now)
                    lastNetSpeed = (targetIface, downSpeed, upSpeed)
                } else if let last = lastNetSpeed, last.iface == targetIface {
                    downSpeed = last.down
                    upSpeed = last.up
                }
            } else {
                prevNetBytes = (targetIface, totalRx, totalTx, now)
                lastNetSpeed = (targetIface, 0.0, 0.0)
            }
        } else {
            prevNetBytes = nil
            lastNetSpeed = nil
        }
        stateLock.unlock()

        return NetworkStats(
            uploadBytesPerSec: upSpeed,
            downloadBytesPerSec: downSpeed,
            localIP: detectedIP,
            isConnected: connected,
            activeInterface: targetIface
        )
    }

    private func readSystemPrimaryInterface() -> String {
        guard let store = dynamicStore else {
            return ""
        }
        if let ipv4State = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
           let primary = ipv4State["PrimaryInterface"] as? String,
           !primary.isEmpty {
            return primary
        }
        if let ipv6State = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv6" as CFString) as? [String: Any],
           let primary = ipv6State["PrimaryInterface"] as? String,
           !primary.isEmpty {
            return primary
        }
        return ""
    }

    private func read64BitInterfaceBytes(targetInterface: String) -> (rx: UInt64, tx: UInt64)? {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var len: Int = 0
        guard sysctl(&mib, UInt32(mib.count), nil, &len, nil, 0) == 0, len > 0 else {
            return nil
        }

        var actualLen = len + 4096
        var buffer = [UInt8](repeating: 0, count: actualLen)
        guard sysctl(&mib, UInt32(mib.count), &buffer, &actualLen, nil, 0) == 0, actualLen > 0 else {
            return nil
        }

        var totalRx: UInt64 = 0
        var totalTx: UInt64 = 0
        var matchedAny = false
        var nameBuf = [CChar](repeating: 0, count: Int(IFNAMSIZ))

        buffer.withUnsafeBytes { rawBuf in
            var offset = 0
            while offset + MemoryLayout<if_msghdr>.size <= actualLen {
                let hdr = rawBuf.loadUnaligned(fromByteOffset: offset, as: if_msghdr.self)
                let msgLen = Int(hdr.ifm_msglen)
                guard msgLen > 0, offset + msgLen <= actualLen else { break }

                if Int32(hdr.ifm_type) == RTM_IFINFO2,
                   msgLen >= MemoryLayout<if_msghdr2>.size,
                   offset + MemoryLayout<if_msghdr2>.size <= actualLen {
                    let hdr2 = rawBuf.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                    let flags = hdr2.ifm_flags
                    let isUp = (flags & IFF_UP) != 0
                    let isRunning = (flags & IFF_RUNNING) != 0
                    let isLoopback = (flags & IFF_LOOPBACK) != 0

                    if isUp && isRunning && !isLoopback,
                       if_indextoname(UInt32(hdr2.ifm_index), &nameBuf) != nil {
                        let name = String(cString: nameBuf)
                        if !targetInterface.isEmpty {
                            if name == targetInterface {
                                totalRx &+= hdr2.ifm_data.ifi_ibytes
                                totalTx &+= hdr2.ifm_data.ifi_obytes
                                matchedAny = true
                            }
                        } else if !name.hasPrefix("utun") && !name.hasPrefix("llw") && !name.hasPrefix("awdl") && !name.hasPrefix("bridge") {
                            totalRx &+= hdr2.ifm_data.ifi_ibytes
                            totalTx &+= hdr2.ifm_data.ifi_obytes
                            matchedAny = true
                        }
                    }
                }
                offset += msgLen
            }
        }

        if !targetInterface.isEmpty && !matchedAny {
            return nil
        }
        return (totalRx, totalTx)
    }

    private func readActiveIPv4(preferredInterface: String) -> (ip: String, iface: String, connected: Bool) {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let first = ifaddrPtr else {
            return ("--", preferredInterface, false)
        }
        defer { freeifaddrs(ifaddrPtr) }

        var detectedIP = "--"
        var activeIface = preferredInterface
        var connected = false

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let current = ptr {
            let iface = current.pointee
            let name = String(cString: iface.ifa_name)
            let flags = Int32(iface.ifa_flags)
            let isUp = (flags & IFF_UP) != 0
            let isRunning = (flags & IFF_RUNNING) != 0
            let isLoopback = (flags & IFF_LOOPBACK) != 0

            if isUp && isRunning && !isLoopback,
               let addr = iface.ifa_addr,
               addr.pointee.sa_family == UInt8(AF_INET) {
                var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: hostname)
                    if !ip.hasPrefix("169.254.") && !ip.hasPrefix("127.") {
                        connected = true
                        if !preferredInterface.isEmpty && name == preferredInterface {
                            return (ip, name, true)
                        }
                        if detectedIP == "--" {
                            detectedIP = ip
                            activeIface = name
                        }
                    }
                }
            }
            ptr = iface.ifa_next
        }
        return (detectedIP, activeIface, connected)
    }

    // MARK: - On-Demand Top Process Sampling (100% kernel proc_pid_rusage, zero /bin/ps subprocess)

    func resetProcessSampler() {
        processLock.lock()
        processSamplerGeneration &+= 1
        prevProcCPUNs.removeAll()
        prevProcSampleTime = nil
        processLock.unlock()
    }

    func sampleTopProcesses(limit: Int = 6) -> (topCPU: [ProcessStatItem], topMemory: [ProcessStatItem]) {
        let pids = listAllPIDs()
        guard !pids.isEmpty else { return ([], []) }

        processLock.lock()
        let startGen = processSamplerGeneration
        var prevTimes = prevProcCPUNs
        var prevTime = prevProcSampleTime
        processLock.unlock()

        var now = ProcessInfo.processInfo.systemUptime
        var dt = prevTime.map { now - $0 } ?? 0

        if dt <= 0.20 || dt > 10.0 || prevTimes.isEmpty {
            prevTimes = captureCPUNanoseconds(for: pids)
            prevTime = ProcessInfo.processInfo.systemUptime
            Thread.sleep(forTimeInterval: 0.35)
            now = ProcessInfo.processInfo.systemUptime
            dt = now - (prevTime ?? now)
        }

        var nextTimes: [pid_t: UInt64] = [:]
        nextTimes.reserveCapacity(pids.count)

        var rawItems: [(pid: pid_t, cpu: Double, mem: UInt64)] = []
        rawItems.reserveCapacity(pids.count)

        for pid in pids {
            var rinfo = rusage_info_v4()
            let rc = withUnsafeMutablePointer(to: &rinfo) { ptr in
                ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            }
            guard rc == 0 else { continue }

            let memBytes = rinfo.ri_phys_footprint
            let totalMach = rinfo.ri_user_time &+ rinfo.ri_system_time
            let totalNs = (totalMach / machTimebaseDenom) &* machTimebaseNumer
            nextTimes[pid] = totalNs

            let cpuPct: Double
            if dt > 0.1, let prevNs = prevTimes[pid], totalNs >= prevNs {
                let deltaNs = Double(totalNs - prevNs)
                cpuPct = (deltaNs / (dt * 1_000_000_000.0)) * 100.0
            } else {
                cpuPct = 0.0
            }

            if memBytes < 5_000_000 && cpuPct < 0.1 { continue }
            rawItems.append((pid: pid, cpu: cpuPct, mem: memBytes))
        }

        processLock.lock()
        if processSamplerGeneration == startGen {
            prevProcCPUNs = nextTimes
            prevProcSampleTime = now
        }
        processLock.unlock()

        let topCPURaw = rawItems.sorted { $0.cpu > $1.cpu }.prefix(limit)
        let topMemRaw = rawItems.sorted { $0.mem > $1.mem }.prefix(limit)

        // Resolve localized app name & icon ONLY for the few winning PIDs (at most 2 * limit)
        var resolvedMeta: [pid_t: (name: String, icon: NSImage?)] = [:]
        for entry in topCPURaw + topMemRaw where resolvedMeta[entry.pid] == nil {
            let pid = entry.pid
            if let app = NSRunningApplication(processIdentifier: pid) {
                let appName = app.localizedName ?? app.bundleIdentifier ?? Self.readProcessName(pid: pid) ?? "PID \(pid)"
                resolvedMeta[pid] = (appName, app.icon)
            } else {
                let procName = Self.readProcessName(pid: pid) ?? "PID \(pid)"
                resolvedMeta[pid] = (procName, nil)
            }
        }

        let topCPU = topCPURaw.map { item -> ProcessStatItem in
            let meta = resolvedMeta[item.pid]
            return ProcessStatItem(
                pid: item.pid,
                name: meta?.name ?? "PID \(item.pid)",
                cpuPercent: item.cpu,
                memoryBytes: item.mem,
                icon: meta?.icon
            )
        }

        let topMem = topMemRaw.map { item -> ProcessStatItem in
            let meta = resolvedMeta[item.pid]
            return ProcessStatItem(
                pid: item.pid,
                name: meta?.name ?? "PID \(item.pid)",
                cpuPercent: item.cpu,
                memoryBytes: item.mem,
                icon: meta?.icon
            )
        }

        return (Array(topCPU), Array(topMem))
    }

    enum TerminatePortResult: Sendable {
        case success
        case permissionDenied
        case alreadyExited
        case protectedProcess
        case failed(String)
    }

    /// Pure native TCP LISTEN port scanner (zero subprocesses, < 3ms):
    /// 1) `libproc` resolves full PID + process name + icon for all current-user listeners.
    /// 2) `sysctl("net.inet.tcp.pcblist64")` catches privileged/root listeners (uid 0, etc.) so
    ///    YOMO can flag them with a copyable `sudo` command instead of falsely showing "free".
    func sampleListeningPorts() -> [ListeningPortItem] {
        let myUID = getuid()
        let pids = listAllPIDs()

        struct UserBindingKey: Hashable {
            let port: Int
            let pid: pid_t
        }
        struct BindingAccum {
            var addresses: [String]
            var isLoopbackOnly: Bool
        }

        var userBindings: [UserBindingKey: BindingAccum] = [:]
        var coveredPortsByUser = Set<Int>()

        for pid in pids {
            let fdBufSize = proc_pidinfo(pid, PROC_PIDLISTFDS, 0, nil, 0)
            guard fdBufSize > 0 else { continue }
            let fdCapacity = Int(fdBufSize) / MemoryLayout<proc_fdinfo>.stride + 8
            var fds = [proc_fdinfo](repeating: proc_fdinfo(), count: fdCapacity)
            let actualBytes = proc_pidinfo(
                pid,
                PROC_PIDLISTFDS,
                0,
                &fds,
                Int32(fds.count * MemoryLayout<proc_fdinfo>.stride)
            )
            guard actualBytes > 0 else { continue }
            let fdCount = min(Int(actualBytes) / MemoryLayout<proc_fdinfo>.stride, fds.count)

            for i in 0..<fdCount {
                guard fds[i].proc_fdtype == PROX_FDTYPE_SOCKET else { continue }
                var si = socket_fdinfo()
                let siSize = proc_pidfdinfo(
                    pid,
                    fds[i].proc_fd,
                    PROC_PIDFDSOCKETINFO,
                    &si,
                    Int32(MemoryLayout<socket_fdinfo>.size)
                )
                guard siSize == Int32(MemoryLayout<socket_fdinfo>.size) else { continue }
                guard si.psi.soi_kind == SOCKINFO_TCP else { continue }

                let tcp = si.psi.soi_proto.pri_tcp
                guard tcp.tcpsi_state == TSI_S_LISTEN else { continue }

                let port = Int(UInt16(bigEndian: UInt16(truncatingIfNeeded: tcp.tcpsi_ini.insi_lport)))
                guard port > 0 else { continue }

                let addrStr = Self.extractIPAddress(
                    vflag: tcp.tcpsi_ini.insi_vflag,
                    v4: tcp.tcpsi_ini.insi_laddr.ina_46.i46a_addr4,
                    v6: tcp.tcpsi_ini.insi_laddr.ina_6
                )
                let loopback = Self.isLoopbackAddress(addrStr)
                let key = UserBindingKey(port: port, pid: pid)
                coveredPortsByUser.insert(port)

                if var existing = userBindings[key] {
                    if !existing.addresses.contains(addrStr) {
                        existing.addresses.append(addrStr)
                    }
                    existing.isLoopbackOnly = existing.isLoopbackOnly && loopback
                    userBindings[key] = existing
                } else {
                    userBindings[key] = BindingAccum(addresses: [addrStr], isLoopbackOnly: loopback)
                }
            }
        }

        // Lazy-resolve app name & icon only for the few listening PIDs
        var metaByPID: [pid_t: (name: String, icon: NSImage?)] = [:]
        for key in userBindings.keys where metaByPID[key.pid] == nil {
            let pid = key.pid
            if let app = NSRunningApplication(processIdentifier: pid) {
                let name = app.localizedName ?? app.bundleIdentifier ?? Self.readProcessName(pid: pid) ?? "PID \(pid)"
                metaByPID[pid] = (name, app.icon)
            } else {
                let name = Self.readProcessName(pid: pid) ?? "PID \(pid)"
                metaByPID[pid] = (name, nil)
            }
        }

        var items: [ListeningPortItem] = []
        items.reserveCapacity(userBindings.count + 8)

        for (key, acc) in userBindings {
            let meta = metaByPID[key.pid]
            let displayAddr = Self.formatBindAddress(acc.addresses, isLoopbackOnly: acc.isLoopbackOnly)
            items.append(
                ListeningPortItem(
                    port: key.port,
                    pid: key.pid,
                    uid: myUID,
                    processName: meta?.name ?? "PID \(key.pid)",
                    bindAddress: displayAddr,
                    isLoopbackOnly: acc.isLoopbackOnly,
                    requiresSudo: false,
                    icon: meta?.icon,
                    processStart: Self.processStart(key.pid)
                )
            )
        }

        // Pass 2: Kernel TCP PCB list via public Darwin `net.inet.tcp.pcblist64` to surface root/other-user listeners
        struct KernelPortKey: Hashable {
            let port: Int
            let uid: uid_t
        }
        var kernelBindings: [KernelPortKey: BindingAccum] = [:]

        var len: size_t = 0
        if sysctlbyname("net.inet.tcp.pcblist64", nil, &len, nil, 0) == 0, len > 0 {
            var buf = [UInt8](repeating: 0, count: len + 8192)
            var actual = buf.count
            if sysctlbyname("net.inet.tcp.pcblist64", &buf, &actual, nil, 0) == 0,
               actual >= MemoryLayout<xinpgen>.size {
                buf.withUnsafeBytes { raw in
                    guard let base = raw.baseAddress else { return }
                    let head = base.loadUnaligned(as: xinpgen.self)
                    var offset = Int(head.xig_len)
                    let minSize = MemoryLayout<xtcpcb64>.size
                    let headerSize = MemoryLayout<xinpgen>.size

                    while offset + headerSize < actual {
                        let xtLen = Int(base.advanced(by: offset).loadUnaligned(as: UInt32.self))
                        if xtLen <= headerSize || offset + xtLen > actual { break }
                        if xtLen >= minSize {
                            let xt = base.advanced(by: offset).loadUnaligned(as: xtcpcb64.self)
                            if xt.t_state == TCPS_LISTEN {
                                let inp = xt.xt_inpcb
                                let port = Int(UInt16(bigEndian: inp.inp_lport))
                                let uid = inp.xi_socket.so_uid
                                if port > 0 && (uid != myUID || !coveredPortsByUser.contains(port)) {
                                    let addrStr = Self.extractIPAddress(
                                        vflag: inp.inp_vflag,
                                        v4: inp.inp_dependladdr.inp46_local.ia46_addr4,
                                        v6: inp.inp_dependladdr.inp6_local
                                    )
                                    let loopback = Self.isLoopbackAddress(addrStr)
                                    let kKey = KernelPortKey(port: port, uid: uid)
                                    if var existing = kernelBindings[kKey] {
                                        if !existing.addresses.contains(addrStr) {
                                            existing.addresses.append(addrStr)
                                        }
                                        existing.isLoopbackOnly = existing.isLoopbackOnly && loopback
                                        kernelBindings[kKey] = existing
                                    } else {
                                        kernelBindings[kKey] = BindingAccum(addresses: [addrStr], isLoopbackOnly: loopback)
                                    }
                                }
                            }
                        }
                        offset += xtLen
                    }
                }
            }
        }

        for (kKey, acc) in kernelBindings {
            let displayAddr = Self.formatBindAddress(acc.addresses, isLoopbackOnly: acc.isLoopbackOnly)
            let ownerLabel: String
            if kKey.uid == 0 {
                ownerLabel = "root 系统进程"
            } else {
                ownerLabel = "系统服务 (UID \(kKey.uid))"
            }
            items.append(
                ListeningPortItem(
                    port: kKey.port,
                    pid: nil,
                    uid: kKey.uid,
                    processName: ownerLabel,
                    bindAddress: displayAddr,
                    isLoopbackOnly: acc.isLoopbackOnly,
                    requiresSudo: true,
                    icon: nil
                )
            )
        }

        return items.sorted { a, b in
            if a.port != b.port { return a.port < b.port }
            return a.processName.localizedCaseInsensitiveCompare(b.processName) == .orderedAscending
        }
    }

    private static func processStart(_ pid: Int32) -> UInt64? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.stride)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return info.pbi_start_tvsec * 1_000_000 + info.pbi_start_tvusec
    }

    func terminateProcess(_ item: ListeningPortItem, force: Bool) -> TerminatePortResult {
        guard let pid = item.pid, let start = item.processStart, item.uid == getuid(),
              Self.processStart(pid) == start else { return .failed("进程身份已变化") }
        if pid <= 1 || pid == ProcessInfo.processInfo.processIdentifier {
            return .protectedProcess
        }
        let sig = force ? SIGKILL : SIGTERM
        if kill(pid, sig) == 0 {
            return .success
        }
        switch errno {
        case EPERM:
            return .permissionDenied
        case ESRCH:
            return .alreadyExited
        default:
            return .failed(String(cString: strerror(errno)))
        }
    }

    private static func extractIPAddress(vflag: UInt8, v4: in_addr, v6: in6_addr) -> String {
        if (vflag & UInt8(INI_IPV6)) != 0 {
            var addr = v6
            var buf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
            if inet_ntop(AF_INET6, &addr, &buf, socklen_t(INET6_ADDRSTRLEN)) != nil {
                let raw = String(cString: buf)
                if raw.lowercased().hasPrefix("::ffff:") {
                    return String(raw.dropFirst(7))
                }
                return raw
            }
        }
        if (vflag & UInt8(INI_IPV4)) != 0 {
            var addr = v4
            var buf = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            if inet_ntop(AF_INET, &addr, &buf, socklen_t(INET_ADDRSTRLEN)) != nil {
                return String(cString: buf)
            }
        }
        return "*"
    }

    private static func isLoopbackAddress(_ addr: String) -> Bool {
        let lower = addr.lowercased()
        return lower == "127.0.0.1"
            || lower == "::1"
            || lower.hasPrefix("127.")
            || lower.hasPrefix("::ffff:127.")
            || lower == "fe80::1"
    }

    private static func formatBindAddress(_ addresses: [String], isLoopbackOnly: Bool) -> String {
        if isLoopbackOnly {
            return addresses.contains("127.0.0.1") ? "127.0.0.1" : (addresses.first ?? "127.0.0.1")
        }
        if addresses.contains("0.0.0.0") && addresses.contains("::") {
            return "* (IPv4/6)"
        }
        if addresses.first == "::" {
            return "* (IPv6)"
        }
        return addresses.first ?? "*"
    }

    private func listAllPIDs() -> [pid_t] {
        let estimatedCount = proc_listallpids(nil, 0)
        guard estimatedCount > 0 else { return [] }

        var pids = [pid_t](repeating: 0, count: Int(estimatedCount) + 128)
        let countReturned = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        guard countReturned > 0 else { return [] }
        let actualCount = min(Int(countReturned), pids.count)

        var seen = Set<pid_t>()
        seen.reserveCapacity(actualCount)
        var result: [pid_t] = []
        result.reserveCapacity(actualCount)
        for i in 0..<actualCount {
            let pid = pids[i]
            if pid > 0 && seen.insert(pid).inserted {
                result.append(pid)
            }
        }
        return result
    }

    private func captureCPUNanoseconds(for pids: [pid_t]) -> [pid_t: UInt64] {
        var map: [pid_t: UInt64] = [:]
        map.reserveCapacity(pids.count)
        for pid in pids {
            var rinfo = rusage_info_v4()
            let rc = withUnsafeMutablePointer(to: &rinfo) { ptr in
                ptr.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
                }
            }
            if rc == 0 {
                let totalMach = rinfo.ri_user_time &+ rinfo.ri_system_time
                map[pid] = (totalMach / machTimebaseDenom) &* machTimebaseNumer
            }
        }
        return map
    }

    private static func readProcessName(pid: pid_t) -> String? {
        var nameBuf = [CChar](repeating: 0, count: 256)
        let len = proc_name(pid, &nameBuf, UInt32(nameBuf.count))
        if len > 0 {
            let s = String(cString: nameBuf)
            if !s.isEmpty { return s }
        }
        var pathBuf = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        let pLen = proc_pidpath(pid, &pathBuf, UInt32(pathBuf.count))
        if pLen > 0 {
            let full = String(cString: pathBuf)
            return URL(fileURLWithPath: full).lastPathComponent
        }
        return nil
    }
}
