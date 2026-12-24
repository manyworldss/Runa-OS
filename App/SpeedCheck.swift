#if DEBUG && os(iOS) && targetEnvironment(simulator)
import Darwin
import UIKit

/// `-RunaSpeed YES`: times the launch, then scrolls Today and Week, switches between them
/// and types a to-do, counting frames that came late. Prints `SPEED …` lines and quits.
/// Simulator only. Build it with `-configuration Release
/// SWIFT_ACTIVE_COMPILATION_CONDITIONS=DEBUG`: a plain debug build is several times slower
/// than what people get.
///
/// It reads the main thread, where Runa's own work happens. How fast a phone draws the
/// pixels still has to be felt on the phone.
@MainActor
enum SpeedCheck {
    static let asked = UserDefaults.standard.bool(forKey: "RunaSpeed")

    /// When Runa's own code started. Before it, the system is loading frameworks, which
    /// takes the simulator seconds and a phone very little.
    static var began: Double?
    static var started = false

    static func run(week: @escaping (Bool) -> Void, type: @escaping (Bool) -> Void,
                    settings: @escaping (Bool) -> Void) async {
        let shown = sinceLaunch(), loading = began ?? 0
        say("launch to first screen: \(Int(shown * 1000)) ms, \(Int((shown - loading) * 1000)) of it Runa")
        if let part = UserDefaults.standard.string(forKey: "RunaSpeedPart") {
            try? await Task.sleep(for: .seconds(3))
            for round in 1...8 {
                let frames = Frames.start()
                switch part {
                case "switch": week(round % 2 == 1)
                case "settings": settings(true)
                default: type(true)
                }
                try? await Task.sleep(for: .seconds(1.2))
                frames.report("\(part) \(round)")
                if part != "switch" { type(false); settings(false); try? await Task.sleep(for: .milliseconds(700)) }
            }
            say("done")
            exit(0)
        }
        let settle = Frames.start()
        try? await Task.sleep(for: .seconds(5))
        settle.report("first 5 s, settling")

        await scroll("scroll Today")
        week(true)
        try? await Task.sleep(for: .seconds(1.5))
        await scroll("scroll Week")

        let switching = Frames.start()
        for index in 0..<8 {
            week(index % 2 == 1)
            try? await Task.sleep(for: .milliseconds(600))
        }
        switching.report("switch pages 8 times")

        week(false)
        let opening = Frames.start()
        type(true)
        try? await Task.sleep(for: .seconds(1.5))
        opening.report("open quick add")
        let typing = Frames.start()
        for letter in "essay due friday big" {
            (UIResponder.current as? UIKeyInput)?.insertText(String(letter))
            try? await Task.sleep(for: .milliseconds(90))
        }
        try? await Task.sleep(for: .milliseconds(700))
        typing.report(UIResponder.current is UIKeyInput ? "type 21 letters" : "type: NO KEYBOARD")
        type(false)
        say("done")
        exit(0)
    }

    private static func scroll(_ name: String) async {
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              let page = pages(in: window).filter({ $0.window != nil && !$0.isHidden && $0.convert($0.bounds, to: window).minX == 0 })
                .max(by: { $0.contentSize.height < $1.contentSize.height }) else { return say("\(name): no page found") }
        let bottom = page.contentSize.height - page.bounds.height
        guard bottom > 40 else { return say("\(name): fits on one screen") }
        let frames = Frames.start()
        // About as fast as a flick, down and back up for four seconds.
        var y = 0.0, step = 22.0
        frames.each = {
            y += step
            if y > bottom || y < 0 { step = -step; y = min(max(y, 0), bottom) }
            page.contentOffset.y = y
        }
        try? await Task.sleep(for: .seconds(4))
        frames.each = nil
        page.contentOffset.y = 0
        frames.report(name + " (\(Int(page.contentSize.height)) pt)")
    }

    private static func pages(in view: UIView) -> [UIScrollView] {
        (view as? UIScrollView).map { [$0] } ?? [] + view.subviews.flatMap(pages)
    }

    static func sinceLaunch() -> Double {
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride
        var name: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        sysctl(&name, 4, &info, &size, nil, 0)
        let start = info.kp_proc.p_starttime
        return Date().timeIntervalSince1970 - Double(start.tv_sec) - Double(start.tv_usec) / 1_000_000
    }

    /// How long after launch a step of opening was reached: "RunaOpen database 412 ms". Read it with
    /// `xcrun simctl spawn <phone> log show --predicate 'eventMessage CONTAINS "RunaOpen"'`.
    static func mark(_ step: String) {
        NSLog("RunaOpen %@ %d ms", step, Int(sinceLaunch() * 1000))
    }

    nonisolated static func say(_ line: String) {
        print("SPEED \(line)")
        fflush(stdout)
    }

    /// Every frame's gap since the last one.
    @MainActor final class Frames: NSObject {
        private var link: CADisplayLink?
        private var last: CFTimeInterval?
        private var gaps: [Double] = []
        private var due = 1.0 / 60
        var each: (() -> Void)?

        static func start() -> Frames {
            let frames = Frames()
            let link = CADisplayLink(target: frames, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            frames.link = link
            return frames
        }

        @objc private func tick(_ link: CADisplayLink) {
            due = link.duration
            if let last { gaps.append(link.timestamp - last) }
            last = link.timestamp
            each?()
        }

        func report(_ name: String) {
            link?.invalidate()
            let late = gaps.filter { $0 > due * 1.5 }
            let stalled = late.reduce(0) { $0 + $1 - due }
            SpeedCheck.say("\(name): \(gaps.count) frames, \(late.count) late, worst \(Int((gaps.max() ?? 0) * 1000)) ms, \(Int(stalled * 1000)) ms lost")
        }
    }
}

private extension UIResponder {
    private static weak var found: UIResponder?
    static var current: UIResponder? {
        found = nil
        UIApplication.shared.sendAction(#selector(runaNoteFirst), to: nil, from: nil, for: nil)
        return found
    }
    @objc func runaNoteFirst() { UIResponder.found = self }
}
#endif
