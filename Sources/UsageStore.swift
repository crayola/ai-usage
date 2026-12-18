import Foundation

struct UsageSnapshot: Decodable {
    let generatedAt: Double
    let tools: [Tool]
}

struct Tool: Decodable, Identifiable {
    let name: String
    let error: String?
    let rows: [Row]
    let notes: [Note]
    var id: String { name }
}

struct Row: Decodable, Identifiable {
    let label: String
    let fiveHour: QuotaWindow?
    let weekly: QuotaWindow?
    var id: String { label }
}

struct Note: Decodable, Hashable {
    let label: String
    let text: String
}

/// Points of a weekly quota used over the last `minutes`; nil where the history does not reach back that far.
struct Burn: Decodable, Hashable {
    let minutes: Int
    let points: Double?
    /// The history starts inside this span, so `points` is a minimum.
    let atLeast: Bool?

    var label: String {
        guard let points else { return "no history" }
        if points < 1 { return "<1" }
        return (atLeast == true ? "≥ +" : "+") + "\(Int(points.rounded()))"
    }

    var span: String { minutes < 60 ? "\(minutes)m" : minutes < 1_440 ? "\(minutes / 60)h" : "\(minutes / 1_440)d" }
}

/// One stretch of a fill, by how long ago it was used: tint 0 is the plain quota colour, higher is brighter.
struct AgeBand {
    let tint: Double
    let points: Double
}

/// Shade per burn span, newest first: above 0 towards white, below 0 towards the background; 0 is the plain
/// quota colour, about a day old. Big steps among the recent spans, where the contrast matters most.
let ageTints = [0.62, 0.42, 0.2, 0, -0.14, -0.26, -0.36, -0.44, -0.5]
/// Use older than every span, or of unknown age.
let olderTint = -0.55

struct QuotaWindow: Decodable {
    let used: Double
    let resetsAt: Double?
    let lengthSeconds: Double
    let idle: Bool
    let burn: [Burn]?

    /// The fill split by age, oldest first. A span without history merges into the older use.
    var ageBands: [AgeBand] {
        let used = min(self.used, 100)
        guard let burn else { return [AgeBand(tint: 0, points: used)] }  // no ages known (5-hour): plain colour
        var total = 0.0
        let cumulative = burn.map { entry -> Double in
            total = min(max(total, entry.points ?? total), used)
            return total
        }
        var bands = [AgeBand(tint: olderTint, points: used - (cumulative.last ?? 0))]
        for k in cumulative.indices.reversed() {
            bands.append(AgeBand(tint: ageTints[min(k, ageTints.count - 1)],
                                 points: cumulative[k] - (k > 0 ? cumulative[k - 1] : 0)))
        }
        return bands
    }

    var resetDate: Date? { resetsAt.map(Date.init(timeIntervalSince1970:)) }
    var isWeekly: Bool { lengthSeconds > 86_400 }

    func timeLeft(at now: Date) -> TimeInterval { max(resetDate.map { $0.timeIntervalSince(now) } ?? 0, 0) }
    func elapsedFraction(at now: Date) -> Double { min(max(1 - timeLeft(at: now) / lengthSeconds, 0), 1) }
    func resetIsClose(at now: Date) -> Bool { timeLeft(at: now) < (isWeekly ? 86_400 : 3_600) }
}

/// One quota window together with where it comes from, for the summary and the menu-bar title.
struct RankedWindow {
    let tool: String
    let row: String
    let title: String
    let window: QuotaWindow
}

extension UsageSnapshot {
    var activeWindows: [RankedWindow] {
        tools.flatMap { tool in
            tool.rows.flatMap { row -> [RankedWindow] in
                let label = row.label == tool.name ? tool.name : "\(tool.name) · \(row.label.replacingOccurrences(of: "\(tool.name) ", with: ""))"
                return [("5-hour", row.fiveHour), ("weekly", row.weekly)].compactMap { title, window in
                    guard let window, !window.idle else { return nil }
                    return RankedWindow(tool: tool.name, row: label, title: title, window: window)
                }
            }
        }
    }

    var tightest: RankedWindow? { activeWindows.max { $0.window.used < $1.window.used } }
}

@MainActor
final class UsageStore: ObservableObject {
    @Published var snapshot: UsageSnapshot?
    @Published var errorMessage: String?
    @Published var isRefreshing = false
    @Published var now = Date()
    var didChange: (() -> Void)?

    private var lastRefresh: Date?
    private var timers: [Timer] = []

    init(previewSnapshot: UsageSnapshot? = nil, previewDate: Date? = nil) {
        snapshot = previewSnapshot
        if let previewDate { now = previewDate }
    }

    func start() {
        refresh()
        timers = [
            // The Claude usage endpoint rate-limits quickly, so poll gently.
            Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { _ in Task { @MainActor in self.refresh() } },
            Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { _ in Task { @MainActor in self.now = Date() } }
        ]
    }

    func refreshIfStale() {
        now = Date()
        if lastRefresh.map({ now.timeIntervalSince($0) > 60 }) ?? true { refresh() }
    }

    func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        Task.detached {
            let result = Self.runScript()
            await MainActor.run {
                switch result {
                case .success(let snapshot):
                    self.snapshot = snapshot
                    self.errorMessage = nil
                case .failure(let error):
                    self.errorMessage = error.localizedDescription
                }
                self.lastRefresh = Date()
                self.now = Date()
                self.isRefreshing = false
                self.didChange?()
            }
        }
    }

    private struct ScriptError: LocalizedError {
        let errorDescription: String?
    }

    nonisolated private static func runScript() -> Result<UsageSnapshot, Error> {
        guard let script = Bundle.main.url(forResource: "ai-usage", withExtension: nil),
              let python = Bundle.main.object(forInfoDictionaryKey: "AIUsagePython") as? String else {
            return .failure(ScriptError(errorDescription: "The app bundle is missing its script; rebuild it."))
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: python)
        process.arguments = [script.path, "--json"]
        // Apps start with a bare PATH; codex and agy live in Homebrew.
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        process.environment = environment
        let output = Pipe()
        let errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        do { try process.run() } catch { return .failure(error) }
        // A hung app-server must not freeze the widget forever.
        DispatchQueue.global().asyncAfter(deadline: .now() + 90) { if process.isRunning { process.terminate() } }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let errorText = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let reason = errorText.split(separator: "\n").last.map(String.init) ?? "exit \(process.terminationStatus)"
            return .failure(ScriptError(errorDescription: "ai-usage failed: \(reason)"))
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return Result { try decoder.decode(UsageSnapshot.self, from: data) }
    }
}
