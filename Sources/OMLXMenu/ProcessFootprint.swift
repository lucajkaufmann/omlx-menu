import Foundation

enum ProcessFootprint {
    /// Physical footprint as Activity Monitor reports it. Unlike the resident size it includes GPU buffers,
    /// which is where a loaded model lives. nil for processes of other users.
    static func bytes(of pid: pid_t) -> UInt64? {
        var usage = rusage_info_v4()
        let status = withUnsafeMutablePointer(to: &usage) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) }
        }
        return status == 0 ? usage.ri_phys_footprint : nil
    }
}
