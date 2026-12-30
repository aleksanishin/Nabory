import ApplicationServices
import Foundation

// Main-queue state for the current focus. The background check only looks at
// editor capabilities. It never requests the text, waits for input or posts keys.
final class FieldAccess {
    enum Mode { case unknown, checking, editable, layoutOnly }
    private(set) var mode: Mode = .unknown
    // Opening the menu itself is a mouse click and invalidates the probe.
    // Keep its last result for the status label only.
    private(set) var lastDecision: Mode = .unknown
    private let queue = DispatchQueue(label: "Nabory.field-access", qos: .userInitiated)
    private var generation = 0
    private var probe: DispatchWorkItem?
    private var deadline: DispatchWorkItem?
    private var onReady: (() -> Void)?
    private let inspect: (pid_t) -> Bool

    init(inspect: @escaping (pid_t) -> Bool = { Editor.focused(pid: $0)?.range != nil }) {
        self.inspect = inspect
    }

    func reset(clearStatus: Bool = false) {
        finish(.unknown)
        if clearStatus { lastDecision = .unknown }
    }
    func unavailable() { finish(.layoutOnly) }

    // A newer key invalidates any queued edit, but doesn't start a second probe.
    func cancelEdit() { onReady = nil }

    func whenEditable(pid: pid_t, perform: @escaping () -> Void) {
        switch mode {
        case .layoutOnly: return
        case .editable: perform(); return
        case .checking: onReady = perform; return
        case .unknown: break
        }
        mode = .checking
        onReady = perform
        let request = generation
        let timeout = DispatchWorkItem { [weak self] in
            guard let self, self.generation == request else { return }
            self.unavailable()
        }
        deadline = timeout
        let work = DispatchWorkItem { [weak self, inspect] in
            let editable = inspect(pid)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.generation == request else { return }
                self.finish(editable ? .editable : .layoutOnly)
            }
        }
        probe = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(150), execute: timeout)
        queue.async(execute: work)
    }

    private func finish(_ newMode: Mode) {
        generation &+= 1
        probe?.cancel()
        deadline?.cancel()
        probe = nil
        deadline = nil
        mode = newMode
        if newMode != .unknown { lastDecision = newMode }
        let action = onReady
        onReady = nil
        if newMode == .editable { action?() }
    }
}
