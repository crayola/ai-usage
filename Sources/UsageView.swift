import AppKit
import SwiftUI

let cardWidth: CGFloat = 404

// Palette shared with Bin Day.
private let jade = Color(red: 0.55, green: 0.88, blue: 0.73)
private let warm = Color(red: 1, green: 0.80, blue: 0.45)
private let coral = Color(red: 1, green: 0.47, blue: 0.43)
private let sky = Color(red: 0.49, green: 0.73, blue: 0.97)
private let muted = Color(red: 0.58, green: 0.67, blue: 0.66)
private let panel = Color(red: 0.035, green: 0.082, blue: 0.079)

/// Colour says how much quota is left, never pace: a busy weekday must not look like an alarm.
func levelColor(_ used: Double) -> Color { used >= 90 ? coral : used >= 75 ? warm : sky }

/// Recent use: the same hue, lighter, so it never reads as a pace warning.
func recentColor(_ used: Double) -> Color {
    let base = NSColor(levelColor(used))
    return Color(nsColor: base.blended(withFraction: 0.5, of: .white) ?? base)
}

private func countdown(_ seconds: TimeInterval) -> String {
    let total = max(Int(seconds), 0)
    let days = total / 86_400, hours = total % 86_400 / 3_600, minutes = total % 3_600 / 60
    if days > 0 { return "\(days)d \(hours)h" }
    if hours > 0 { return "\(hours)h \(String(format: "%02d", minutes))m" }
    return "\(minutes)m"
}

private func clock(_ date: Date, weekly: Bool) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_GB")
    formatter.dateFormat = weekly ? "EEE HH:mm" : "HH:mm"
    return formatter.string(from: date)
}

private func toolSymbol(_ name: String) -> String {
    switch name {
    case "Claude Code": return "sparkle"
    case "Codex": return "chevron.left.forwardslash.chevron.right"
    default: return "atom"
    }
}

struct UsageView: View {
    @ObservedObject var store: UsageStore
    var onRefresh: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            if let snapshot = store.snapshot {
                hero(snapshot)
                ForEach(snapshot.tools) { tool in toolSection(tool) }
            } else {
                emptyHero
            }
            footer
        }
        .padding(.horizontal, 24).padding(.top, 22).padding(.bottom, 20)
        .frame(width: cardWidth, alignment: .topLeading)
        .background {
            ZStack(alignment: .topTrailing) {
                panel
                RadialGradient(colors: [jade.opacity(0.13), .clear], center: .topTrailing, startRadius: 0, endRadius: 360)
                RadialGradient(colors: [sky.opacity(0.05), .clear], center: .bottomLeading, startRadius: 0, endRadius: 290)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 29, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 29, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.035)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .foregroundStyle(.white)
        .font(.system(size: 12))
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "gauge.with.dots.needle.67percent").font(.system(size: 19)).foregroundStyle(jade)
                .frame(width: 32, height: 32).background(Circle().fill(jade.opacity(0.14)))
            VStack(alignment: .leading, spacing: 3) {
                Text("AI USAGE").font(.system(size: 11, weight: .bold, design: .rounded)).tracking(2.8)
                Text("Claude Code · Codex · agy").font(.system(size: 10)).foregroundStyle(muted)
            }
            Spacer()
            Button(action: onRefresh) {
                Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(muted)
                    .rotationEffect(.degrees(store.isRefreshing ? 180 : 0))
                    .animation(.easeInOut(duration: 0.6), value: store.isRefreshing)
                    .frame(width: 34, height: 34).background(Circle().fill(.white.opacity(0.06)))
            }
            .buttonStyle(.plain).help("Refresh now")
        }
    }

    // MARK: Hero: the tightest quota, answered in one sentence.

    private func hero(_ snapshot: UsageSnapshot) -> some View {
        let tightest = snapshot.tightest
        let used = tightest?.window.used ?? 0
        let (eyebrow, eyebrowColor) = used >= 90 ? ("NEARLY OUT", coral) : used >= 75 ? ("RUNNING LOW", warm) : ("PLENTY OF ROOM", jade)
        return HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 7) {
                    Circle().fill(eyebrowColor).frame(width: 6, height: 6)
                    Text(eyebrow).font(.system(size: 10, weight: .bold, design: .rounded)).tracking(2.2).foregroundStyle(eyebrowColor)
                }
                if let tightest {
                    Text("\(Int(max(100 - used, 0).rounded()))% left")
                        .font(.system(size: 34, weight: .semibold, design: .rounded))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(tightest.row) · \(tightest.title)").font(.system(size: 12, weight: .medium))
                        if let reset = tightest.window.resetDate {
                            Text("Resets \(clock(reset, weekly: tightest.window.isWeekly)) · in \(countdown(tightest.window.timeLeft(at: store.now)))")
                                .foregroundStyle(muted)
                        }
                    }
                } else {
                    Text("All idle").font(.system(size: 34, weight: .semibold, design: .rounded))
                    Text("No quota window has started.").foregroundStyle(muted)
                }
            }
            Spacer(minLength: 0)
            if let tightest {
                Ring(used: used, elapsed: tightest.window.elapsedFraction(at: store.now)).frame(width: 92, height: 92)
            }
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white.opacity(0.035)))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.08)))
    }

    private var emptyHero: some View {
        HStack(spacing: 10) {
            if let message = store.errorMessage {
                Image(systemName: "exclamationmark.circle").foregroundStyle(warm)
                Text(message).foregroundStyle(warm)
            } else {
                ProgressView().controlSize(.small)
                Text("Checking your quotas…").foregroundStyle(muted)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 120)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.white.opacity(0.035)))
    }

    // MARK: One section per tool, the 5-hour and weekly gauges side by side.

    private func toolSection(_ tool: Tool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: toolSymbol(tool.name)).font(.system(size: 11, weight: .semibold)).foregroundStyle(muted)
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.white.opacity(0.06)))
                Text(tool.name).font(.system(size: 13, weight: .semibold))
                Spacer()
            }
            if let error = tool.error {
                Label(error, systemImage: "exclamationmark.circle").foregroundStyle(warm).font(.system(size: 11))
            }
            ForEach(tool.rows) { row in
                let name = row.label.replacingOccurrences(of: "\(tool.name) ", with: "")
                if [row.fiveHour, row.weekly].allSatisfy({ $0?.idle ?? true }) {
                    HStack(spacing: 6) {
                        Text(row.label == tool.name ? "Both windows" : name).font(.system(size: 11, weight: .medium))
                        Text("idle · full quota").font(.system(size: 11))
                    }
                    .foregroundStyle(muted)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        if row.label != tool.name {
                            Text(name).font(.system(size: 11, weight: .medium)).foregroundStyle(muted)
                        }
                        HStack(alignment: .top, spacing: 18) {
                            Gauge(title: "5-HOUR", window: row.fiveHour, now: store.now)
                            Gauge(title: "WEEKLY", window: row.weekly, now: store.now)
                        }
                    }
                }
            }
            ForEach(tool.notes, id: \.self) { note in
                Label(note.text, systemImage: "creditcard").font(.system(size: 11)).foregroundStyle(muted)
            }
        }
        .padding(.top, 2)
        .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.07)).frame(height: 1).offset(y: -10) }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 1).fill(.white).frame(width: 2.5, height: 11)
                Text("marks now · fill past it = ahead of an even pace")
                Spacer()
                if store.snapshot != nil, let message = store.errorMessage {
                    Image(systemName: "exclamationmark.circle").foregroundStyle(warm).help(message)
                }
                if let generated = store.snapshot?.generatedAt {
                    Text("Updated \(clock(Date(timeIntervalSince1970: generated), weekly: false))")
                }
            }
            HStack(spacing: 6) {
                Capsule().fill(recentColor(0)).frame(width: 11, height: 5)
                Text("used in the last 6h · weekly points used in the last 30m, 1h, 6h")
            }
        }
        .font(.system(size: 10)).foregroundStyle(muted)
        .padding(.top, 4)
    }
}

/// A bar spanning the whole window: fill = usage, white tick = now, lighter track = time already gone.
private struct Gauge: View {
    let title: String
    let window: QuotaWindow?
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title).font(.system(size: 9.5, weight: .bold, design: .rounded)).tracking(1.6).foregroundStyle(muted)
                Spacer()
                if let window, !window.idle {
                    let close = window.resetIsClose(at: now)
                    Text(countdown(window.timeLeft(at: now)))
                        .font(.system(size: 11, weight: close ? .bold : .regular, design: .rounded).monospacedDigit())
                        .foregroundStyle(close ? .white : muted)
                }
            }
            bar
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if let window, !window.idle {
                    Text("\(Int(window.used.rounded()))%")
                        .font(.system(size: 19, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(window.used >= 75 ? levelColor(window.used) : .white)
                    Text("used").font(.system(size: 10)).foregroundStyle(muted)
                    Spacer()
                    if let reset = window.resetDate {
                        Text(clock(reset, weekly: window.isWeekly)).font(.system(size: 10).monospacedDigit()).foregroundStyle(muted)
                    }
                } else if window != nil {
                    Text("Idle").font(.system(size: 13, weight: .medium)).foregroundStyle(muted)
                    Text("· full quota").font(.system(size: 10)).foregroundStyle(muted.opacity(0.7))
                } else {
                    Text("—").foregroundStyle(muted)
                }
            }
            if let window, !window.idle, let burn = window.burn {
                burnLine(burn)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// "30m +2 · 1h +5 · 6h +14": muted, never coloured by pace.
    private func burnLine(_ burn: [Burn]) -> some View {
        burn.enumerated().reduce(Text("")) { line, item in
            let (index, entry) = item
            let value = entry.points.map { $0 < 1 ? "<1" : "+\(Int($0.rounded()))" } ?? "—"
            let strong = (entry.points ?? 0) >= 1
            return line + Text(index > 0 ? "  ·  " : "").foregroundColor(muted.opacity(0.5))
                + Text("\(entry.span) ").foregroundColor(muted)
                + Text(value).foregroundColor(strong ? .white.opacity(0.85) : muted)
        }
        .font(.system(size: 10).monospacedDigit())
        .help("Points of this weekly quota used in the last 30 minutes, hour and 6 hours")
    }

    private var bar: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.07)).frame(height: 8)
                if let window, !window.idle {
                    let elapsed = window.elapsedFraction(at: now)
                    Capsule().fill(.white.opacity(0.09)).frame(width: max(width * elapsed, 8), height: 8)
                    if window.used > 0 {
                        // The last 6 h of use is a lighter tip on the fill; older use keeps the quota colour.
                        let used = min(window.used, 100)
                        let priorWidth = width * (used - min(window.recentPoints, used)) / 100
                        let hasTip = width * min(window.recentPoints, used) / 100 >= 2
                        Capsule().fill(hasTip ? recentColor(window.used) : levelColor(window.used))
                            .frame(width: max(width * used / 100, 8), height: 8)
                        if hasTip && priorWidth >= 8 {
                            Capsule().fill(levelColor(window.used)).frame(width: priorWidth, height: 8)
                        }
                    }
                    RoundedRectangle(cornerRadius: 1)
                        .fill(.white)
                        .frame(width: 2.5, height: 16)
                        .shadow(color: .black.opacity(0.6), radius: 1.5)
                        .offset(x: min(max(width * elapsed - 1.25, 0), width - 2.5))
                }
            }
            .frame(height: 16)
        }
        .frame(height: 16)
    }
}

/// The hero ring: usage arc plus a dot where now sits in the window.
struct Ring: View {
    let used: Double
    let elapsed: Double

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.08), lineWidth: 9)
            Circle().trim(from: 0, to: elapsed).stroke(.white.opacity(0.07), style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle().trim(from: 0, to: min(used, 100) / 100)
                .stroke(levelColor(used), style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle().fill(.white).frame(width: 7, height: 7)
                .shadow(color: .black.opacity(0.6), radius: 1.5)
                .offset(y: -46 + 4.5)
                .rotationEffect(.degrees(360 * elapsed))
            VStack(spacing: 0) {
                Text("\(Int(used.rounded()))%").font(.system(size: 20, weight: .semibold, design: .rounded))
                Text("used").font(.system(size: 9)).foregroundStyle(muted)
            }
        }
        .padding(4.5)
    }
}

/// App icon: the ring on Bin Day's dark green.
struct UsageAppIcon: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 230, style: .continuous).fill(panel)
            RadialGradient(colors: [jade.opacity(0.25), .clear], center: .topTrailing, startRadius: 0, endRadius: 900)
            ZStack {
                Circle().stroke(.white.opacity(0.1), lineWidth: 90)
                Circle().trim(from: 0, to: 0.63).stroke(sky, style: StrokeStyle(lineWidth: 90, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Circle().fill(.white).frame(width: 70, height: 70).offset(y: -300).rotationEffect(.degrees(360 * 0.74))
            }
            .padding(212)
        }
        .frame(width: 1024, height: 1024)
    }
}
