import AppKit
import ApplicationServices
import Observation

/// NX_SYSDEFINED data1 contains a media-key code and a down/up state.
struct BrightnessKeyPress: Equatable {
    let code: Int
    let direction: Double
    let isDown: Bool
    let isRepeat: Bool

    init?(subtype: Int, data: Int) {
        guard subtype == 8 else { return nil }
        let code = (data >> 16) & 0xffff
        let state = (data >> 8) & 0xff
        guard (code == 2 || code == 3), state == 0x0a || state == 0x0b else { return nil }
        self.code = code
        direction = code == 2 ? 1 : -1
        isDown = state == 0x0a
        isRepeat = (data & 1) != 0
    }

    func delta(fine: Bool) -> Double { direction * (fine ? 100.0 / 64 : 100.0 / 16) }
}

struct PointerBrightnessTarget: Equatable {
    let id: CGDirectDisplayID
    let key: String
    let builtin: Bool

    static func index(at point: NSPoint, frames: [NSRect]) -> Int? {
        frames.firstIndex { $0.contains(point) }
    }
}

struct BrightnessKeyRouting {
    enum Route: Equatable {
        case system
        case suppress
        case adjust(PointerBrightnessTarget)
    }

    private var interceptedKeys: Set<Int> = []

    mutating func route(_ key: BrightnessKeyPress, target: () -> PointerBrightnessTarget?) -> Route {
        // Control Center may already be repeating. Always let it see the release.
        guard key.isDown else {
            interceptedKeys.remove(key.code)
            return .system
        }

        // A repeat can arrive after the pointer or display layout has changed.
        // Only the initial press decides whether the app intercepts the hold.
        if key.isRepeat {
            guard interceptedKeys.contains(key.code) else { return .system }
            guard let target = target() else { return .suppress }
            return .adjust(target)
        }

        guard let target = target() else {
            interceptedKeys.remove(key.code)
            return .system
        }
        interceptedKeys.insert(key.code)
        return .adjust(target)
    }
}

/// Blocking backend, called only inside StepAwayDimController's hardware gate.
/// Calibration baselines are stored separately from Dim targets and recovery.
final class PointerBrightnessBackend {
    struct SoftwareLevel: Codable {
        let baseline: DisplayGammaTable
        var factor: Float

        init(baseline: DisplayGammaTable, factor: Float) {
            let calibration = baseline.brightnessCalibration
            self.baseline = calibration
            // The stored factor is the user's brightness intent; attenuation
            // accidentally captured in the reference must not become a new ceiling.
            self.factor = min(1, max(0.15, factor))
        }

        private enum CodingKeys: String, CodingKey { case baseline, factor }
        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.init(baseline: try container.decode(DisplayGammaTable.self, forKey: .baseline),
                      factor: try container.decode(Float.self, forKey: .factor))
        }
    }
    static let levelsKey = "pointerBrightnessSoftwareLevels"
    private let builtin: DisplayBrightnessControlling
    private let external: ExternalDisplayBrightnessControlling
    private let gamma: DisplayGammaControlling
    private let defaults: UserDefaults
    private var software: [String: SoftwareLevel]
    private let targetLock = NSLock()
    private var cachedTargets: [ExternalDDCDisplay] = []
    private var hardware: [String: (state: ExternalDisplayState, displayID: CGDirectDisplayID, date: Date)] = [:]

    init(builtin: DisplayBrightnessControlling = DisplayServicesBrightnessController(),
         external: ExternalDisplayBrightnessControlling = DDCBrightnessController(),
         gamma: DisplayGammaControlling = DisplayGammaController(), defaults: UserDefaults = .standard) {
        self.builtin = builtin
        self.external = external
        self.gamma = gamma
        self.defaults = defaults
        software = defaults.data(forKey: Self.levelsKey)
            .flatMap { try? JSONDecoder().decode([String: SoftwareLevel].self, from: $0) } ?? [:]
    }

    var calibrationBaselines: [String: DisplayGammaTable] {
        software.mapValues(\.baseline)
    }

    /// Read-only discovery runs outside the Dim/control gate.
    func targets() -> [PointerBrightnessTarget] {
        let discovered = external.enumerateTargets()
        targetLock.lock()
        cachedTargets = discovered
        targetLock.unlock()
        return discovered.map { .init(id: $0.displayID, key: $0.persistenceKey, builtin: false) }
    }

    private func targetSnapshot() -> [ExternalDDCDisplay] {
        targetLock.lock(); defer { targetLock.unlock() }
        return cachedTargets
    }

    /// Called under the shared hardware gate before Dim changes any levels.
    func invalidateHardwareReadings() { hardware.removeAll() }

    private func state(of target: ExternalDDCDisplay) -> ExternalDisplayState? {
        if let entry = hardware[target.persistenceKey], entry.displayID == target.displayID,
           Date().timeIntervalSince(entry.date) < 0.6 { return entry.state }
        return external.readState(of: target)
    }

    @discardableResult
    func adjust(_ selection: PointerBrightnessTarget, delta: Double) -> Double? {
        guard delta.isFinite else { return nil }
        if selection.builtin {
            guard let current = builtin.currentBrightness(), current.isFinite else { return nil }
            let desired = min(100, max(0, Double(current) * 100 + delta))
            builtin.setBrightness(Float(desired / 100))
            return desired
        }
        // Rebind by stable identity; a reconnect can change the display ID.
        if targetSnapshot().isEmpty { _ = targets() }
        guard let target = targetSnapshot().first(where: { $0.persistenceKey == selection.key }),
              let state = state(of: target),
              let table = gamma.read(displayID: target.displayID), table.isValid else { return nil }
        let maximum = max(1, state.maximumLuminance ?? 100)
        guard state.luminance >= 0, state.luminance <= maximum else { return nil }
        var level = software[selection.key] ?? SoftwareLevel(baseline: table, factor: 1)
        // At normal output, adopt calibration changes made outside this app.
        if level.factor == 1 {
            if table.peak >= level.baseline.peak * 0.99 {
                level = SoftwareLevel(baseline: table, factor: 1)
            } else {
                // A leftover Dim/GPU table must never replace the reference.
                level.factor = max(0.15, min(1, table.peak / level.baseline.peak))
            }
        }
        let current = Self.combinedPercent(hardware: Double(state.luminance) / Double(maximum) * 100,
                                           factor: level.factor)
        let desired = min(100, max(0, current + delta))
        let plan = DisplayDimPlan(targetPercent: desired, builtin: false)
        let updated = ExternalDisplayState(luminance: Int((plan.hardwarePercent * Double(maximum) / 100).rounded()),
                                           maximumLuminance: maximum)
        if updated.luminance != state.luminance,
           !external.setLuminance(updated, of: target) {
            hardware.removeValue(forKey: selection.key)
            return nil
        }
        hardware[selection.key] = (updated, target.displayID, Date())
        // Persist the original calibration before changing gamma, including crash recovery.
        level.factor = plan.gammaFactor
        software[selection.key] = level
        persist()
        let expected = level.baseline.scaled(by: plan.gammaFactor)
        if !table.approximatelyMatches(expected), !gamma.apply(expected, displayID: target.displayID) { return nil }
        return Self.combinedPercent(hardware: Double(updated.luminance) / Double(maximum) * 100,
                                    factor: level.factor)
    }

    static func combinedPercent(hardware: Double, factor: Float) -> Double {
        if hardware > 0 { return min(100, 50 + hardware / 2) }
        return min(50, max(0, (Double(factor) - 0.15) / 0.85 * 50))
    }

    /// Retain normal software brightness through a GPU reset (including UU).
    func maintain() {
        guard software.values.contains(where: { $0.factor < 1 }) else { return }
        for target in targetSnapshot() {
            guard let level = software[target.persistenceKey], level.factor < 1 else { continue }
            let expected = level.baseline.scaled(by: level.factor)
            if let actual = gamma.read(displayID: target.displayID), !actual.approximatelyMatches(expected) {
                gamma.apply(expected, displayID: target.displayID)
            }
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(software) { defaults.set(data, forKey: Self.levelsKey) }
    }
}

/// Topology/wake events trigger immediate rebinding; quiet displays need no
/// repeated IOKit enumeration. Empty discovery still retries every timer tick.
struct BrightnessTargetDiscoverySchedule {
    private var invalidated = true
    private var nextReconciliation = Date.distantPast

    mutating func invalidate() { invalidated = true }

    mutating func beginIfNeeded(now: Date, hasTargets: Bool) -> Bool {
        guard invalidated || !hasTargets || now >= nextReconciliation else { return false }
        invalidated = false
        nextReconciliation = now + 60
        return true
    }
}

@MainActor @Observable
final class PointerBrightnessController {
    static let shared = PointerBrightnessController(magicKeyboard: MagicKeyboardBrightness())
    static let enabledKey = "pointerBrightnessKeysEnabled"
    var enabled: Bool {
        didSet {
            defaults.set(enabled, forKey: Self.enabledKey)
            if enabled {
                start()
            } else {
                removeTap()
                magicKeyboard?.reconcile(removing: true)
            }
        }
    }
    private(set) var listening = false
    private(set) var lastAdjustment: String?
    private let defaults: UserDefaults
    private let magicKeyboard: MagicKeyboardBrightness?
    private let backend: PointerBrightnessBackend
    private let dim: StepAwayDimController
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    @ObservationIgnored private var timer: Timer?
    private var targets: [PointerBrightnessTarget] = []
    private var pending: [(PointerBrightnessTarget, Double)] = []
    private var worker: Task<Void, Never>?
    private var servicing = false
    private var discoverySchedule = BrightnessTargetDiscoverySchedule()
    @ObservationIgnored private var displayObservers: [(NotificationCenter, NSObjectProtocol)] = []
    @ObservationIgnored private var keyRouting = BrightnessKeyRouting()

    init(defaults: UserDefaults = .standard, backend: PointerBrightnessBackend = PointerBrightnessBackend(),
         dim: StepAwayDimController? = nil, magicKeyboard: MagicKeyboardBrightness? = nil) {
        self.magicKeyboard = magicKeyboard
        self.defaults = defaults
        self.backend = backend
        self.dim = dim ?? .shared
        self.dim.normalGammaBaselines = { [backend] in backend.calibrationBaselines }
        self.dim.normalBrightnessWillDim = { [backend] in backend.invalidateHardwareReadings() }
        enabled = defaults.object(forKey: Self.enabledKey) == nil || defaults.bool(forKey: Self.enabledKey)
    }

    func start() {
        if timer == nil {
            timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.service() }
            }
            RunLoop.main.add(timer!, forMode: .common)
        }
        guard enabled else { return }
        if displayObservers.isEmpty {
            for (center, name) in [
                (NotificationCenter.default, NSApplication.didChangeScreenParametersNotification),
                (NSWorkspace.shared.notificationCenter, NSWorkspace.didWakeNotification),
                (NSWorkspace.shared.notificationCenter, NSWorkspace.screensDidWakeNotification),
            ] {
                let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        self?.discoverySchedule.invalidate()
                        self?.service()
                    }
                }
                displayObservers.append((center, token))
            }
        }
        installTap()
        service()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        magicKeyboard?.reconcile(removing: true)
        pending.removeAll()
        removeTap()
        for (center, token) in displayObservers { center.removeObserver(token) }
        displayObservers.removeAll()
    }

    deinit {
        for (center, token) in displayObservers { center.removeObserver(token) }
        timer?.invalidate()
    }

    func requestPermission() {
        dim.requestAccessibilityPermission()
    }

    private func installTap() {
        guard tap == nil, AXIsProcessTrusted() else { return }
        let callback: CGEventTapCallBack = { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            return MainActor.assumeIsolated {
                let owner = Unmanaged<PointerBrightnessController>.fromOpaque(context).takeUnretainedValue()
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    owner.keyRouting = BrightnessKeyRouting()
                    if let tap = owner.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                    return Unmanaged.passUnretained(event)
                }
                guard let ns = NSEvent(cgEvent: event),
                      owner.handle(ns) else { return Unmanaged.passUnretained(event) }
                return nil
            }
        }
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: CGEventMask(1 << 14), callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()),
              let source = CFMachPortCreateRunLoopSource(nil, tap, 0) else { return }
        self.tap = tap
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        listening = true
    }

    private func removeTap() {
        if let tap { CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        tap = nil
        source = nil
        listening = false
        keyRouting = BrightnessKeyRouting()
    }

    /// Runs on the main run loop; never performs DDC I/O inside the event tap.
    private func handle(_ event: NSEvent) -> Bool {
        guard enabled, event.type == .systemDefined,
              let key = BrightnessKeyPress(subtype: Int(event.subtype.rawValue), data: event.data1) else { return false }
        switch keyRouting.route(key, target: targetUnderPointer) {
        case .system: return false
        case .suppress: return true
        case let .adjust(selection):
            enqueueAdjustment(for: selection, key: key, modifiers: event.modifierFlags)
            return true
        }
    }

    private func targetUnderPointer() -> PointerBrightnessTarget? {
        let screens = NSScreen.screens
        guard let index = PointerBrightnessTarget.index(at: NSEvent.mouseLocation, frames: screens.map(\.frame)),
              let id = (screens[index].deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else { return nil }
        if CGDisplayIsBuiltin(id) != 0 { return .init(id: id, key: StepAwayPreferences.builtinKey, builtin: true) }
        guard let target = targets.first(where: {
            $0.id == id || $0.key == "ddc-\(CGDisplayVendorNumber(id))-\(CGDisplayModelNumber(id))-\(CGDisplaySerialNumber(id))"
        }) else { return nil }
        return .init(id: id, key: target.key, builtin: false)
    }

    private func enqueueAdjustment(for selection: PointerBrightnessTarget, key: BrightnessKeyPress,
                                   modifiers: NSEvent.ModifierFlags) {
        let fine = modifiers.contains([.option, .shift])
        let delta = key.delta(fine: fine)
        if let last = pending.last, last.0 == selection, last.1.sign == delta.sign { pending[pending.count - 1].1 += delta }
        else { pending.append((selection, delta)) }
        drain()
    }

    private func drain() {
        guard worker == nil else { return }
        worker = Task { [weak self] in
            guard let self else { return }
            while !pending.isEmpty, enabled {
                let (target, delta) = pending.removeFirst()
                let result = await dim.performManualBrightness { [backend] in backend.adjust(target, delta: delta) }
                lastAdjustment = result.map { "\(target.builtin ? "Built-in" : target.key): \(Int($0.rounded()))%" }
                    ?? "Brightness adjustment failed"
            }
            worker = nil
        }
    }

    private func service() {
        dim.refreshAccessibilityPermission()
        guard enabled else { return }
        if !AXIsProcessTrusted() { removeTap() } else { installTap() }
        if listening { magicKeyboard?.reconcile() }
        guard !servicing else { return }
        servicing = true
        let refresh = discoverySchedule.beginIfNeeded(now: Date(), hasTargets: !targets.isEmpty)
        Task { [weak self] in
            guard let self else { return }
            if refresh {
                // Opening a display service must never own the global brightness gate.
                targets = await Task.detached(priority: .utility) { [backend] in backend.targets() }.value
            }
            _ = await dim.performIdleBrightnessMaintenance { [backend] in
                backend.maintain()
                return true
            }
            servicing = false
        }
    }
}
