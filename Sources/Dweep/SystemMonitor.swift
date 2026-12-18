// Dweep · Copyright (c) 2026 Idievo Inc. · Built by Foyzul I.
// Released under the MIT License. See LICENSE in the project root.

import Foundation
import SwiftUI
import IOKit.ps
import CoreAudio
import CoreMediaIO

/// CPU, RAM, battery, plus camera / microphone in-use detection.
final class SystemMonitor: ObservableObject {
    @Published private(set) var cpu: Double = 0       // 0…1
    @Published private(set) var ram: Double = 0       // 0…1
    @Published private(set) var ramUsedGB: Double = 0
    @Published private(set) var battery: Int?        // percent, nil on desktops
    @Published private(set) var charging = false
    @Published private(set) var cameraOn = false
    @Published private(set) var micOn = false

    var onAlert: ((Peek) -> Void)?
    private var timer: Timer?
    private var prevTicks: (UInt32, UInt32, UInt32, UInt32)?
    private var warnedLow = false
    private var first = true

    func start() {
        update()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.update() }
    }

    private func update() {
        cpu = cpuUsage()
        let (used, total) = memory()
        ramUsedGB = used / 1_073_741_824
        ram = total > 0 ? used / total : 0

        if let (pct, ac) = batteryInfo() {
            if battery != nil, ac != charging, !first {
                onAlert?(Peek(icon: ac ? "bolt.fill" : "battery.75percent", title: ac ? "Charging" : "On battery", detail: "\(pct)%", color: ac ? .green : .white))
            }
            battery = pct
            charging = ac
            if !ac, pct <= 20, !warnedLow { warnedLow = true; onAlert?(Peek(icon: "battery.25percent", title: "Low battery", detail: "\(pct)%", color: .red)) }
            if ac || pct > 25 { warnedLow = false }
        }

        let cam = Self.cameraInUse(), mic = Self.micInUse()
        if cam && !cameraOn && !first { onAlert?(Peek(icon: "video.fill", title: "Camera", detail: "On", color: .green)) }
        if mic && !micOn && !first { onAlert?(Peek(icon: "mic.fill", title: "Microphone", detail: "On", color: .orange)) }
        cameraOn = cam
        micOn = mic
        first = false
    }

    private func cpuUsage() -> Double {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride)
        let r = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard r == KERN_SUCCESS else { return cpu }
        let t = info.cpu_ticks
        defer { prevTicks = t }
        guard let p = prevTicks else { return 0 }
        let user = Double(t.0 &- p.0), sys = Double(t.1 &- p.1), idle = Double(t.2 &- p.2), nice = Double(t.3 &- p.3)
        let total = user + sys + idle + nice
        return total > 0 ? (user + sys + nice) / total : 0
    }

    private func memory() -> (Double, Double) {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let r = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        let total = Double(ProcessInfo.processInfo.physicalMemory)
        guard r == KERN_SUCCESS else { return (0, total) }
        let page = Double(vm_kernel_page_size)
        let appMemory = Double(stats.internal_page_count) - Double(stats.purgeable_count)
        let used = (appMemory + Double(stats.wire_count) + Double(stats.compressor_page_count)) * page
        return (min(used, total), total)
    }

    private func batteryInfo() -> (Int, Bool)? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any],
                  let cur = d["Current Capacity"] as? Int, let max = d["Max Capacity"] as? Int, max > 0 else { continue }
            let ac = (d["Power Source State"] as? String) == "AC Power"
            return (cur * 100 / max, ac)
        }
        return nil
    }

    static func micInUse() -> Bool {
        var device = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultInputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device) == noErr,
              device != 0 else { return false }
        var running: UInt32 = 0
        size = UInt32(MemoryLayout<UInt32>.size)
        addr.mSelector = kAudioDevicePropertyDeviceIsRunningSomewhere
        guard AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &running) == noErr else { return false }
        return running != 0
    }

    static func cameraInUse() -> Bool {
        var addr = CMIOObjectPropertyAddress(
            mSelector: CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices),
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain))
        var size: UInt32 = 0
        let system = CMIOObjectID(kCMIOObjectSystemObject)
        guard CMIOObjectGetPropertyDataSize(system, &addr, 0, nil, &size) == 0, size > 0 else { return false }
        var ids = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        var used: UInt32 = 0
        guard CMIOObjectGetPropertyData(system, &addr, 0, nil, size, &used, &ids) == 0 else { return false }
        for id in ids {
            var a = CMIOObjectPropertyAddress(
                mSelector: CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere),
                mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeWildcard),
                mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementWildcard))
            var on: UInt32 = 0
            var got: UInt32 = 0
            if CMIOObjectGetPropertyData(id, &a, 0, nil, UInt32(MemoryLayout<UInt32>.size), &got, &on) == 0, on != 0 {
                return true
            }
        }
        return false
    }
}
