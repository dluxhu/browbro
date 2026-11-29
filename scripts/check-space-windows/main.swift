// Self-check for Sources/SpaceWindows.swift and Sources/BrowserScript.swift. Run: scripts/check-space-windows.sh
import AppKit

func window(_ id: CGWindowID, pid: pid_t, layer: Int = 0, x: CGFloat = 0,
            size: CGSize = CGSize(width: 1200, height: 800)) -> [String: Any] {
    [kCGWindowNumber as String: NSNumber(value: id),
     kCGWindowOwnerPID as String: NSNumber(value: pid),
     kCGWindowLayer as String: NSNumber(value: layer),
     kCGWindowBounds as String: CGRect(origin: CGPoint(x: x, y: 0), size: size).dictionaryRepresentation]
}

var failures = 0
func check(_ name: String, _ all: [[String: Any]], onScreen: [[String: Any]],
           pids: Set<pid_t> = [10], display: CGRect? = nil, expect: SpaceWindows.Plan) {
    let got = SpaceWindows.plan(all: all, onScreen: onScreen, pids: pids, display: display)
    print(got == expect ? "ok  " : "FAIL", name, got == expect ? "" : "(got \(got))")
    if got != expect { failures += 1 }
}
func rect(_ w: [String: Any]) -> CGRect { SpaceWindows.bounds(w)! }

// Display A spans x 0..<1920, display B x 1920..<3840.
let displayA = CGRect(x: 0, y: 0, width: 1920, height: 1080)
let here = window(1, pid: 10), away = window(2, pid: 10)
let onB = window(7, pid: 10, x: 2000)

check("no browser window, any display", [window(9, pid: 99)], onScreen: [], expect: .asIs)
check("no browser window, this display", [window(9, pid: 99)], onScreen: [], display: displayA, expect: .newWindow)
check("front window visible", [here, away], onScreen: [here], expect: .asIs)
check("front window hidden, one visible", [away, here], onScreen: [here], expect: .raise(rect(here)))
check("only hidden windows", [away], onScreen: [], expect: .newWindow)
let strip = window(3, pid: 10, size: CGSize(width: 1920, height: 30))
check("helper strip in front is skipped", [strip, away], onScreen: [strip], expect: .newWindow)
let pip = window(4, pid: 10, layer: 3)
check("picture-in-picture in front is skipped", [pip, away], onScreen: [pip], expect: .newWindow)
check("other app's window in front is skipped", [window(5, pid: 99), here], onScreen: [here], expect: .asIs)
let second = window(6, pid: 11)
check("second instance's front window counts", [second, here], onScreen: [here],
      pids: [10, 11], expect: .raise(rect(here)))
check("visible on display B, any display", [onB, away], onScreen: [onB], expect: .asIs)
check("visible on display B only, this display", [onB, away], onScreen: [onB], display: displayA, expect: .newWindow)
check("visible on both, front on B, this display", [onB, here], onScreen: [onB, here], display: displayA,
      expect: .raise(rect(here)))
check("front visible on this display", [here, onB], onScreen: [here, onB], display: displayA, expect: .asIs)

// Preferred browser: frontmost window on the visible Space of display A.
func checkFront(_ name: String, _ onScreen: [[String: Any]], expect: String?) {
    let got = SpaceWindows.frontmost(onScreen: onScreen, pids: ["brave": [10, 11], "safari": [20]],
                                     display: displayA)
    print(got == expect ? "ok  " : "FAIL", name, got == expect ? "" : "(got \(got ?? "nil"))")
    if got != expect { failures += 1 }
}
let safariHere = window(21, pid: 20)
checkFront("no browser window", [window(9, pid: 99)], expect: nil)
checkFront("browser visible on display B only", [onB], expect: nil)
checkFront("Brave in front of Safari", [here, safariHere], expect: "brave")
checkFront("Safari in front of Brave", [safariHere, here], expect: "safari")
checkFront("Brave on B is in front, Safari on A", [onB, safariHere], expect: "safari")
checkFront("other app's window in front is skipped", [window(5, pid: 99), safariHere], expect: "safari")
checkFront("Chrome App shim (own PID) is skipped", [window(8, pid: 30), safariHere], expect: "safari")
checkFront("helper strip is skipped", [strip, safariHere], expect: "safari")
checkFront("second instance counts", [window(12, pid: 11), safariHere], expect: "brave")

// AppleScript source.
func expectSource(_ name: String, _ ok: Bool) {
    print(ok ? "ok  " : "FAIL", name)
    if !ok { failures += 1 }
}
let evil = URL(string: "https://example.com/a%22b")!
// URL never holds a raw quote or backslash; check the literal stays one string.
let quoted = BrowserScript.source(url: evil, bundleID: "com.brave.Browser",
                                  family: .chromium, match: nil, display: displayA)
expectSource("link is one string literal", quoted.contains("{URL:\"https://example.com/a%22b\"}"))
let matched = BrowserScript.source(url: evil, bundleID: "com.apple.Safari", family: .safari,
                                   match: rect(here), display: displayA)
expectSource("match bounds as {left, top, right, bottom}", matched.contains("is {0, 0, 1200, 800}"))
expectSource("new window fills the display", matched.contains("set bounds of w to {0, 0, 1920, 1080}"))
expectSource("no match, no matching loop", !quoted.contains("repeat with w"))
expectSource("Safari makes a document", matched.contains("make new document"))

// Real window list: print, do not assert (the windows on this Mac vary).
print("live active display frame =", SpaceWindows.activeDisplayFrame().map { "\($0)" } ?? "nil")
for id in ["com.google.Chrome", "com.brave.Browser", "com.apple.Safari", "org.mozilla.firefox"] {
    print("live", id, "plan =", SpaceWindows.plan(bundleID: id, display: nil))
}
exit(failures == 0 ? 0 : 1)
