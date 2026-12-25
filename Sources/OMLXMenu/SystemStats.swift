import Foundation
import IOKit

enum SystemStats {
    // Every mach_host_self() call adds a port reference, so one is kept for the lifetime of the app.
    private static let host = mach_host_self()

    struct GPU {
        let utilizationPercent: Int
        let inUseMemoryBytes: UInt64
    }

    /// GPU counters from the IOAccelerator registry entry (no elevated rights needed).
    static func gpu() -> GPU? {
        guard let service = firstAccelerator() else { return nil }
        defer { IOObjectRelease(service) }
        guard let statistics = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? [String: Any]
        else { return nil }

        func number(_ key: String) -> Int { (statistics[key] as? NSNumber)?.intValue ?? 0 }
        return GPU(
            utilizationPercent: number("Device Utilization %"),
            inUseMemoryBytes: UInt64(max(number("In use system memory"), 0))
        )
    }

    /// "Apple M5 Pro"
    static func chipName() -> String {
        var size = 0
        guard sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0) == 0, size > 0 else { return "–" }
        var name = [CChar](repeating: 0, count: size)
        guard sysctlbyname("machdep.cpu.brand_string", &name, &size, nil, 0) == 0 else { return "–" }
        return String(cString: name)
    }

    private static func firstAccelerator() -> io_object_t? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }
        let service = IOIteratorNext(iterator)
        return service == 0 ? nil : service
    }

    struct Memory {
        let appBytes: UInt64
        let wiredBytes: UInt64
        let compressedBytes: UInt64
        let cachedFileBytes: UInt64
        let totalBytes: UInt64
        let swapUsedBytes: UInt64

        var usedBytes: UInt64 { appBytes + wiredBytes + compressedBytes }
        var usedPercent: Int { Int((Double(usedBytes) / Double(totalBytes) * 100).rounded()) }
    }

    /// "Memory Used" as Activity Monitor reports it: app memory + wired + compressed.
    static func memory() -> Memory? {
        var statistics = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let status = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard status == KERN_SUCCESS else { return nil }

        let pageSize = UInt64(vm_kernel_page_size)
        let internalPages = UInt64(statistics.internal_page_count)
        let purgeablePages = UInt64(statistics.purgeable_count)
        let appPages = internalPages > purgeablePages ? internalPages - purgeablePages : 0
        return Memory(
            appBytes: appPages * pageSize,
            wiredBytes: UInt64(statistics.wire_count) * pageSize,
            compressedBytes: UInt64(statistics.compressor_page_count) * pageSize,
            cachedFileBytes: (UInt64(statistics.external_page_count) + UInt64(statistics.purgeable_count)) * pageSize,
            totalBytes: ProcessInfo.processInfo.physicalMemory,
            swapUsedBytes: swapUsedBytes()
        )
    }

    private static func swapUsedBytes() -> UInt64 {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.size
        guard sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 else { return 0 }
        return usage.xsu_used
    }

    // MARK: CPU

    struct CPU {
        let totalPercent: Int
        let userPercent: Int
        let systemPercent: Int
        let corePercents: [Int]
    }

    struct CPUTicks {
        let user: UInt32
        let system: UInt32
        let idle: UInt32
        let nice: UInt32
    }

    /// Per-core tick counters since boot; two samples are needed to derive a load.
    static func cpuTicks() -> [CPUTicks]? {
        var coreCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &coreCount, &info, &infoCount) == KERN_SUCCESS,
              let info
        else { return nil }
        defer { vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride)) }

        let stride = Int(CPU_STATE_MAX)
        return (0..<Int(coreCount)).map { core in
            CPUTicks(
                user: UInt32(bitPattern: info[core * stride + Int(CPU_STATE_USER)]),
                system: UInt32(bitPattern: info[core * stride + Int(CPU_STATE_SYSTEM)]),
                idle: UInt32(bitPattern: info[core * stride + Int(CPU_STATE_IDLE)]),
                nice: UInt32(bitPattern: info[core * stride + Int(CPU_STATE_NICE)])
            )
        }
    }

    static func cpu(from previous: [CPUTicks], to current: [CPUTicks]) -> CPU? {
        guard previous.count == current.count, !current.isEmpty else { return nil }
        var user = 0.0, system = 0.0, idle = 0.0
        var corePercents: [Int] = []
        for (before, after) in zip(previous, current) {
            let userDelta = Double(after.user &- before.user) + Double(after.nice &- before.nice)
            let systemDelta = Double(after.system &- before.system)
            let idleDelta = Double(after.idle &- before.idle)
            let total = userDelta + systemDelta + idleDelta
            user += userDelta
            system += systemDelta
            idle += idleDelta
            corePercents.append(total > 0 ? Int(((userDelta + systemDelta) / total * 100).rounded()) : 0)
        }
        let total = user + system + idle
        guard total > 0 else { return nil }

        return CPU(
            totalPercent: Int(((user + system) / total * 100).rounded()),
            userPercent: Int((user / total * 100).rounded()),
            systemPercent: Int((system / total * 100).rounded()),
            corePercents: corePercents
        )
    }

    // MARK: Network

    struct InterfaceCounters {
        let receivedBytes: UInt32
        let sentBytes: UInt32
    }

    /// Byte counters per active physical interface (Wi-Fi, Ethernet, Thunderbolt bridge; no loopback or tunnels).
    /// The kernel counters are 32 bit and wrap, so rates must be derived per interface with wrapping subtraction.
    static func networkCounters() -> [String: InterfaceCounters]? {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let first = list else { return nil }
        defer { freeifaddrs(list) }

        var counters: [String: InterfaceCounters] = [:]
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let entry = pointer.pointee
            guard let address = entry.ifa_addr, address.pointee.sa_family == UInt8(AF_LINK),
                  let data = entry.ifa_data?.assumingMemoryBound(to: if_data.self)
            else { continue }
            let name = String(cString: entry.ifa_name)
            let flags = Int32(entry.ifa_flags)
            guard name.hasPrefix("en"), flags & IFF_UP != 0, flags & IFF_RUNNING != 0, data.pointee.ifi_ibytes > 0 || data.pointee.ifi_obytes > 0 else { continue }
            counters[name] = InterfaceCounters(receivedBytes: data.pointee.ifi_ibytes, sentBytes: data.pointee.ifi_obytes)
        }
        return counters
    }
}
