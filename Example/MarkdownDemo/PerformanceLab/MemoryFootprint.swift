@preconcurrency import Darwin

/// Returns the memory the system charges to this app in megabytes, the same value Xcode shows.
func memoryFootprint() -> Double {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { values in
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), values, &count)
        }
    }
    return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_000_000 : 0
}
