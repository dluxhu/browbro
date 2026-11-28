import AppKit

// Native messaging host for the "BrowBro App Links" browser extension.
// The browser starts it per message: stdin and stdout carry one message each,
// a 4-byte length in native byte order, then UTF-8 JSON.
// Request: {"url": "https://…"}. Reply: {"ok": true|false}.
// It opens http and https URLs with the BrowBro.app that contains it, so the
// link goes through BrowBro's normal link handling.

func reply(_ ok: Bool) -> Never {
    let body = Data(#"{"ok":\#(ok)}"#.utf8)
    var length = UInt32(body.count)
    FileHandle.standardOutput.write(Data(bytes: &length, count: 4) + body)
    exit(ok ? 0 : 1)
}

let header = FileHandle.standardInput.readData(ofLength: 4)
guard header.count == 4 else { reply(false) }
let length = header.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }
guard length <= 64 * 1024 else { reply(false) }
let body = FileHandle.standardInput.readData(ofLength: Int(length))
guard
    body.count == Int(length),
    let message = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
    let string = message["url"] as? String,
    let url = URL(string: string),
    let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https"
else { reply(false) }

// This file is BrowBro.app/Contents/MacOS/browbro-link-host.
let app = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
guard app.pathExtension == "app" else { reply(false) }

NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration()) { _, error in
    reply(error == nil)
}
dispatchMain()
