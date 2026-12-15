import Foundation

/// Saves the MRU window ids so the order survives relaunching CmdTabby. CGWindowIDs are handed out
/// again after a reboot, so a list saved in an earlier boot is thrown away.
public struct MRUStore {
    private let defaults: UserDefaults
    private let bootTime: TimeInterval

    public init(defaults: UserDefaults = .standard, bootTime: TimeInterval = MRUStore.currentBootTime()) {
        self.defaults = defaults
        self.bootTime = bootTime
    }

    public func load() -> [UInt32] {
        guard defaults.object(forKey: Keys.boot) as? Double == bootTime,
              let saved = defaults.array(forKey: Keys.ids) as? [Int] else { return [] }
        return saved.compactMap(UInt32.init(exactly:))
    }

    public func save(_ ids: [UInt32]) {
        defaults.set(ids.map(Int.init), forKey: Keys.ids)
        defaults.set(bootTime, forKey: Keys.boot)
    }

    public static func currentBootTime() -> TimeInterval {
        var tv = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &tv, &size, nil, 0) == 0 else { return 0 }
        return TimeInterval(tv.tv_sec)
    }

    private enum Keys {
        static let ids = "mruWindowIDs"
        static let boot = "mruBootTime"
    }
}
