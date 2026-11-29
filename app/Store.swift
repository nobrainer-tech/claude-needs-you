// Part of the needs-you window; see main.swift.
import AppKit

// --- Brand -------------------------------------------------------------------

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
  NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
          blue: CGFloat(v & 0xFF) / 255, alpha: a)
}
enum C {
  static let canvas = hex(0xF4F3EE), surface = hex(0xFFFCF7), ink = hex(0x202124)
  static let muted = hex(0x485162), border = hex(0xABB7CC), blue = hex(0x3B65F0)
  static let orange = hex(0xF04A14), rule = hex(0xD94724), label = hex(0xF7E8E1), labelText = hex(0x923018)
}
func registerFonts() {
  for name in ["Regular", "Medium", "SemiBold", "Bold", "ExtraBold"] {
    let url = URL(fileURLWithPath: assetsDir).appendingPathComponent("fonts/NoBrainerSans-\(name).ttf")
    CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
  }
}
func font(_ size: CGFloat, _ weight: String = "Regular") -> NSFont {
  NSFont(name: "NoBrainerSans-\(weight)", size: size) ?? .systemFont(ofSize: size)
}
func logo(_ name: String) -> NSImage? {
  NSImage(contentsOfFile: (assetsDir as NSString).appendingPathComponent("img/\(name)"))
}

func label(_ s: String, _ f: NSFont, _ color: NSColor, lines: Int = 1) -> NSTextField {
  let l = NSTextField(wrappingLabelWithString: s)
  l.font = f
  l.textColor = color
  l.maximumNumberOfLines = lines
  l.lineBreakMode = lines == 1 ? .byTruncatingTail : .byWordWrapping
  l.cell?.truncatesLastVisibleLine = true
  l.isSelectable = false
  return l
}

// --- Data --------------------------------------------------------------------

struct Entry {
  let file, session, title, section, project, msg, link: String
  var resume = ""   // a terminal session: the command that returns to it
  let ts, doneTs: TimeInterval
  let done: Bool
}

func readJSON(_ path: String) -> [String: Any]? {
  guard let d = FileManager.default.contents(atPath: path) else { return nil }
  return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
}
func writeJSON(_ obj: [String: Any], _ path: String) {
  guard let d = try? JSONSerialization.data(withJSONObject: obj) else { return }
  let tmp = path + ".tmp.\(getpid())"
  if FileManager.default.createFile(atPath: tmp, contents: d) { _ = rename(tmp, path) }
}
func num(_ v: Any?) -> TimeInterval { (v as? NSNumber)?.doubleValue ?? 0 }
func str(_ v: Any?) -> String { (v as? String) ?? "" }

// Waiting entries newest first, then handled ones, most recently handled first.
// Entries older than a day are removed.
func loadEntries() -> [Entry] {
  let fm = FileManager.default
  let now = Date().timeIntervalSince1970
  var out: [Entry] = []
  for name in (try? fm.contentsOfDirectory(atPath: inboxDir)) ?? [] where name.hasSuffix(".json") {
    let path = (inboxDir as NSString).appendingPathComponent(name)
    guard let j = readJSON(path) else { continue }
    let ts = num(j["ts"])
    if now - ts > dayAgo {
      withEntryLock(path) { if num(readJSON(path)?["ts"]) == ts { try? fm.removeItem(atPath: path) } }
      continue
    }
    out.append(Entry(file: path, session: str(j["session"]), title: str(j["title"]),
                     section: str(j["section"]), project: str(j["project"]), msg: str(j["msg"]),
                     link: str(j["link"]), resume: str(j["resume"]), ts: ts, doneTs: num(j["done_ts"]),
                     done: (j["done"] as? Bool) ?? false))
  }
  return out.sorted {
    if $0.done != $1.done { return !$0.done }
    return $0.done ? $0.doneTs > $1.doneTs : $0.ts > $1.ts
  }
}

// sessions: the sessions with their own autopilot on, id -> title and the end
// of its time limit (0: none, so up to a day).
struct SessionAutopilot { let title: String; let ends: TimeInterval }
struct Autopilot { var until: String?; var sessions: [String: SessionAutopilot] }
func loadAutopilot() -> Autopilot {
  guard let j = readJSON(autopilotFile) else { return Autopilot(until: nil, sessions: [:]) }
  let now = Date().timeIntervalSince1970
  let u = num(j["until_epoch"])
  // A session is on while its last period has no end, before its time limit,
  // for a day at most.
  let all = (j["sessions"] as? [String: [String: Any]]) ?? [:]
  let sessions = all.filter {
    guard let last = ($0.value["periods"] as? [[Any]])?.last, last.count == 2, last[1] is NSNull else { return false }
    let ends = num($0.value["ends"])
    return now - num(last[0]) < dayAgo && (ends == 0 || ends > now)
  }
    .mapValues { SessionAutopilot(title: str($0["title"]), ends: num($0["ends"])) }
  return Autopilot(until: u > now && u - now <= dayAgo ? str(j["until"]) : nil, sessions: sessions)
}

// What autopilot decided per session in the last day, from decisions.jsonl
// (its last 256 KB, so a long log stays cheap to read every second).
struct Decided { var count = 0; var last: TimeInterval = 0; var text = "", title = "" }
let decisionsFile = (dataDir as NSString).appendingPathComponent("decisions.jsonl")
func decisionsStamp() -> String {
  let a = try? FileManager.default.attributesOfItem(atPath: decisionsFile)
  return "\((a?[.size] as? NSNumber)?.intValue ?? 0)|\((a?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)"
}
func loadDecisions() -> [String: Decided] {
  guard let h = FileHandle(forReadingAtPath: decisionsFile) else { return [:] }
  defer { try? h.close() }
  let size = (try? h.seekToEnd()) ?? 0
  try? h.seek(toOffset: size > 262_144 ? size - 262_144 : 0)
  guard let d = try? h.readToEnd() else { return [:] }
  let now = Date().timeIntervalSince1970
  var out: [String: Decided] = [:]
  for line in String(decoding: d, as: UTF8.self).split(separator: "\n") {
    guard let j = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any] else { continue }
    let ts = num(j["ts"]), id = str(j["session"])
    guard !id.isEmpty, now - ts < dayAgo else { continue }
    var x = out[id] ?? Decided()
    x.count += 1
    if ts >= x.last { x.last = ts; x.text = str(j["decision"]); x.title = str(j["title"]) }
    out[id] = x
  }
  return out
}

// "1:23": hours and minutes left, rounded up to the minute.
func timeLeft(_ ends: TimeInterval) -> String {
  let m = max(0, Int((ends - Date().timeIntervalSince1970 + 59) / 60))
  return String(format: "%d:%02d", m / 60, m % 60)
}

// Every writer of an entry (the hook and this window) holds its lock, so
// a check and the write that follows it see the same request. A lock older than
// a minute belongs to a writer that crashed; it is removed only by the writer
// that holds LOCK.break and finds it still stale, as ny_break_stale does.
func isStale(_ path: String) -> Bool {
  guard let m = (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date else { return false }
  return Date().timeIntervalSince(m) > 60
}
func breakStale(_ lock: String) {
  let brk = lock + ".break", fd = open(brk, O_CREAT | O_EXCL | O_WRONLY, 0o600)
  guard fd >= 0 else { if isStale(brk) { unlink(brk) }; return }
  close(fd)
  if isStale(lock) { rmdir(lock); unlink(lock) }
  unlink(brk)
}
func withEntryLock(_ file: String, _ body: () -> Void) {
  let lock = file + ".lock"
  for _ in 0..<40 {
    if mkdir(lock, 0o700) == 0 { body(); rmdir(lock); return }
    if isStale(lock) { breakStale(lock) }
    usleep(50_000)
  }
}

// Remove a handled entry, unless the session has asked again since. The time of
// the request stays in ../cleared/<session>, so needs-you-scan does not bring a
// question you cleared back.
func removeHandled(_ e: Entry) {
  withEntryLock(e.file) {
    guard let j = readJSON(e.file), (j["done"] as? Bool) == true, num(j["ts"]) == e.ts else { return }
    let cleared = ((inboxDir as NSString).deletingLastPathComponent as NSString).appendingPathComponent("cleared")
    try? FileManager.default.createDirectory(atPath: cleared, withIntermediateDirectories: true)
    try? String(Int(e.ts)).write(toFile: (cleared as NSString).appendingPathComponent(e.session),
                                 atomically: true, encoding: .utf8)
    try? FileManager.default.removeItem(atPath: e.file)
  }
}

// Mark the request that was on screen handled; a newer one from the session stays.
func markDone(_ e: Entry) {
  withEntryLock(e.file) {
    guard var j = readJSON(e.file), (j["done"] as? Bool) != true, num(j["ts"]) == e.ts else { return }
    j["done"] = true
    j["done_ts"] = Int(Date().timeIntervalSince1970)
    writeJSON(j, e.file)
  }
}

// A terminal session has no link: its command goes to the clipboard instead.
func copyResume(_ e: Entry) -> Bool {
  guard e.link.isEmpty, !e.resume.isEmpty else { return false }
  NSPasteboard.general.clearContents()
  return NSPasteboard.general.setString(e.resume, forType: .string)
}

func runAutopilot(_ arguments: [String]) {
  guard !autopilotCmd.isEmpty else { return }
  let p = Process()
  p.executableURL = URL(fileURLWithPath: autopilotCmd)
  p.arguments = arguments
  try? p.run()
  p.waitUntilExit()
}

// Sessions that already wait (asked before the app was closed, or in a session
// that has not run since) come in through bin/needs-you-scan, next to
// nb-autopilot. It runs in the background; refresh() shows what it wrote.
func runScan() {
  guard !autopilotCmd.isEmpty else { return }
  let scan = ((autopilotCmd as NSString).deletingLastPathComponent as NSString).appendingPathComponent("needs-you-scan")
  guard FileManager.default.isExecutableFile(atPath: scan) else { return }
  let p = Process()
  p.executableURL = URL(fileURLWithPath: scan)
  p.arguments = ["--no-open"]
  p.standardOutput = FileHandle.nullDevice
  p.standardError = FileHandle.nullDevice
  try? p.run()
}

// The search field: every word must appear in the session's title, section,
// project, message or id, ignoring case and accents (ł too).
func fold(_ s: String) -> String {
  s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    .replacingOccurrences(of: "ł", with: "l")
}
func matches(_ e: Entry, _ query: String) -> Bool {
  let hay = fold([e.title, e.section, e.project, e.msg, e.session].joined(separator: " "))
  return fold(query).split(whereSeparator: { $0.isWhitespace }).allSatisfy { hay.contains($0) }
}

func timeLabel(_ ts: TimeInterval) -> String {
  let d = Date(timeIntervalSince1970: ts)
  let f = DateFormatter()
  f.dateFormat = Calendar.current.isDateInToday(d) ? "HH:mm" : "dd.MM HH:mm"
  return f.string(from: d)
}
