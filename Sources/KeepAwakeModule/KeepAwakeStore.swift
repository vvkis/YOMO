import Foundation
import IOKit.pwr_mgt

public enum KeepAwakeDuration: Int, CaseIterable, Identifiable {
    case minutes15 = 15
    case minutes30 = 30
    case hour1 = 60
    case hours2 = 120
    case indefinite = 0

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .minutes15: return "15 分钟"
        case .minutes30: return "30 分钟"
        case .hour1: return "1 小时"
        case .hours2: return "2 小时"
        case .indefinite: return "持续常亮"
        }
    }
}

@MainActor
public final class KeepAwakeStore: ObservableObject {
    @Published public var isActive: Bool = false
    @Published public var selectedDuration: KeepAwakeDuration = .indefinite
    @Published public var remainingSeconds: Int? = nil

    private var assertionID: IOPMAssertionID = 0
    private var hasAssertion = false
    private var expirationDate: Date?
    private var countdownTimer: Timer?
    private var isUIActive: Bool = false

    private let create: (CFDictionary, UnsafeMutablePointer<IOPMAssertionID>) -> IOReturn
    private let release: (IOPMAssertionID) -> IOReturn

    public convenience init() {
        self.init(create: IOPMAssertionCreateWithProperties, release: IOPMAssertionRelease)
    }

    init(create: @escaping (CFDictionary, UnsafeMutablePointer<IOPMAssertionID>) -> IOReturn,
         release: @escaping (IOPMAssertionID) -> IOReturn) {
        self.create = create
        self.release = release
    }

    deinit {
        countdownTimer?.invalidate()
        if hasAssertion {
            _ = release(assertionID)
        }
    }

    public func setUIActive(_ active: Bool) {
        guard isUIActive != active else { return }
        isUIActive = active
        if active {
            updateRemainingTime()
        }
        rescheduleTimerIfNeeded()
    }

    public func toggle() {
        if isActive {
            deactivate()
        } else {
            activate(duration: selectedDuration)
        }
    }

    @Published public private(set) var errorMessage: String?

    public func activate(duration: KeepAwakeDuration) {
        let timeoutSeconds = duration.rawValue * 60
        var props: [String: Any] = [
            kIOPMAssertionTypeKey: kIOPMAssertionTypePreventUserIdleDisplaySleep,
            kIOPMAssertionNameKey: "YOMO KeepAwake",
            kIOPMAssertionLevelKey: NSNumber(value: kIOPMAssertionLevelOn)
        ]
        if timeoutSeconds > 0 {
            props[kIOPMAssertionTimeoutKey] = NSNumber(value: timeoutSeconds)
            props[kIOPMAssertionTimeoutActionKey] = kIOPMAssertionTimeoutActionTurnOff
        }

        var newID: IOPMAssertionID = 0
        let rc = create(props as CFDictionary, &newID)
        guard rc == kIOReturnSuccess else {
            errorMessage = "无法创建防休眠会话，原设置不变"
            return
        }
        if hasAssertion, release(assertionID) != kIOReturnSuccess {
            let released = release(newID) == kIOReturnSuccess
            errorMessage = released ? "无法替换原会话" : "释放断言失败，请退出 YOMO"
            return
        }
        assertionID = newID
        hasAssertion = true
        errorMessage = nil
        selectedDuration = duration
        isActive = true
        countdownTimer?.invalidate()
        countdownTimer = nil

        if duration == .indefinite {
            expirationDate = nil
            remainingSeconds = nil
        } else {
            let end = Date().addingTimeInterval(TimeInterval(timeoutSeconds))
            expirationDate = end
            remainingSeconds = timeoutSeconds
            rescheduleTimerIfNeeded()
        }
    }

    private func rescheduleTimerIfNeeded() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        guard isActive, let end = expirationDate else { return }

        if isUIActive {
            // 1Hz UI countdown ONLY while popover or console is actually visible
            let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.updateRemainingTime()
                }
            }
            timer.tolerance = 0.2
            RunLoop.main.add(timer, forMode: .common)
            countdownTimer = timer
        } else {
            // While hidden, zero 1Hz wakeups: schedule a single one-shot cleanup timer at expiry
            // (the kernel already enforces kIOPMAssertionTimeoutKey independently).
            let delay = max(1.0, end.timeIntervalSinceNow)
            let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.updateRemainingTime()
                }
            }
            timer.tolerance = 1.0
            RunLoop.main.add(timer, forMode: .common)
            countdownTimer = timer
        }
    }

    private func updateRemainingTime() {
        guard let end = expirationDate else { return }
        let rem = Int(ceil(end.timeIntervalSinceNow))
        if rem <= 0 {
            deactivate()
        } else if remainingSeconds != rem {
            remainingSeconds = rem
        }
    }

    public func deactivate() {
        if hasAssertion, release(assertionID) != kIOReturnSuccess {
            errorMessage = "未能结束防休眠会话，请重试"
            return
        }
        errorMessage = nil
        assertionID = 0
        hasAssertion = false
        countdownTimer?.invalidate()
        countdownTimer = nil
        expirationDate = nil
        isActive = false
        remainingSeconds = nil
    }

    public var statusSubtitle: String {
        guard isActive else { return "已关闭" }
        if let rem = remainingSeconds {
            let h = rem / 3600
            let m = (rem % 3600) / 60
            let s = rem % 60
            if h > 0 {
                return String(format: "剩余 %d:%02d:%02d", h, m, s)
            }
            return String(format: "剩余 %02d:%02d", m, s)
        }
        return "持续防息屏"
    }
}
