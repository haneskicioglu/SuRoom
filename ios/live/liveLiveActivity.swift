import ActivityKit
import Foundation
import SwiftUI
import WidgetKit

// WidgetKit registers the unqualified ActivityAttributes name used by the existing push payload.
private enum ActivityPayload {
    struct LiveActivitiesAppAttributes: ActivityAttributes {
        struct ContentState: Codable, Hashable {
            var title: String
            var body: String
            var endsAt: Double?
            var icon: String?
            var color: String?
            var startedAt: Double?
            var updatedAt: Double?
            var locationStatus: String?
        }

        var id: String
        var notificationId: String?
    }
}

private typealias ClaimState = ActivityPayload.LiveActivitiesAppAttributes.ContentState

struct liveLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ActivityPayload.LiveActivitiesAppAttributes.self) { context in
            LockScreenActivity(activity: IslandActivity(state: context.state, isStale: context.isStale))
        } dynamicIsland: { context in
            let activity = IslandActivity(state: context.state, isStale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    ExpandedClaim(activity: activity)
                        .padding(.horizontal, 16)
                        .padding(.top, 5)
                        .padding(.bottom, 12)
                }
            } compactLeading: {
                CompactRoom(activity: activity)
            } compactTrailing: {
                if let interval = activity.countdown {
                    countdownText(interval)
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(activity.tint)
                        .frame(width: activity.includesHours ? 69 : 56, alignment: .trailing)
                        .accessibilityLabel("Time left")
                        .accessibilityValue(Text(timerInterval: interval))
                } else {
                    Text(activity.shortStatus)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(activity.tint)
                        .contentTransition(.opacity)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            } minimal: {
                if activity.room != nil {
                    Image(systemName: "door.left.hand.open")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(activity.tint)
                        .accessibilityLabel(activity.accessibilitySummary)
                } else {
                    ActivityIcon(state: context.state)
                }
            }
            .widgetURL(activity.room?.url)
        }
    }
}

private struct ExpandedClaim: View {
    let activity: IslandActivity

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let building = activity.room?.building {
                Text(building)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.78))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(activity.room?.code ?? activity.state.title)
                    .font(.system(activity.room == nil ? .headline : .largeTitle,
                                  design: .rounded, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .layoutPriority(1)

                Spacer(minLength: 0)

                if let interval = activity.countdown {
                    VStack(alignment: .trailing, spacing: 3) {
                        countdownText(interval)
                            .font(.system(.largeTitle, design: .rounded, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.white)
                            .accessibilityLabel("Time left")
                            .accessibilityValue(Text(timerInterval: interval))
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Image(systemName: "clock")
                                .accessibilityHidden(true)
                            Text("Until \(interval.upperBound, style: .time)")
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.72))
                    }
                    .frame(width: activity.includesHours ? 132 : 103, alignment: .trailing)
                }
            }

            if !activity.status.isEmpty {
                Text(activity.status)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(activity.room == nil ? .white.opacity(0.72) : activity.tint)
                    .contentTransition(.opacity)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let interval = activity.progress {
                ProgressView(timerInterval: interval, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.linear)
                .tint(activity.tint)
                .accessibilityLabel("Claim time remaining")
            }

            if let lastCheck = activity.lastCheck {
                CheckTime(date: lastCheck, now: activity.now)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.70))
                    .multilineTextAlignment(.trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct CompactRoom: View {
    let activity: IslandActivity

    var body: some View {
        if let code = activity.room?.code {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 5) {
                    StatusSymbol(activity: activity)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(activity.tint)
                        .frame(width: 15)
                    roomCode(code)
                }
                .padding(.leading, 5)
                .fixedSize(horizontal: true, vertical: false)

                roomCode(code)
                    .padding(.leading, 3)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(activity.accessibilitySummary)
        } else {
            ActivityIcon(state: activity.state)
        }
    }

    private func roomCode(_ code: String) -> some View {
        Text(code)
            .font(.subheadline.monospacedDigit().weight(.semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }
}

private struct StatusSymbol: View {
    let activity: IslandActivity

    var body: some View {
        let symbol = Image(systemName: activity.statusSymbol)
        if #available(iOS 17.0, *) {
            symbol.contentTransition(.symbolEffect(.replace))
        } else {
            symbol.contentTransition(.opacity)
        }
    }
}

private struct CheckTime: View {
    let date: Date
    let now: Date

    var body: some View {
        if #available(iOS 18.0, *), date <= now {
            let age = Text(.currentDate, format: .reference(
                to: date, allowedFields: [.day, .hour, .minute], maxFieldCount: 1
            ))
            Text("Checked \(age)")
                .accessibilityLabel("Last location check at \(date, style: .time)")
        } else {
            Text("Checked at \(date, style: .time)")
        }
    }
}

private struct LockScreenActivity: View {
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .title) private var timerWidth: CGFloat = 112

    let activity: IslandActivity

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header

            if !activity.status.isEmpty {
                Divider()
                    .accessibilityHidden(true)
            }

            if let lastCheck = activity.lastCheck {
                let check = CheckTime(date: lastCheck, now: activity.now)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        statusText.fixedSize()
                        Spacer(minLength: 0)
                        check.fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        statusText
                        check
                    }
                }
            } else if !activity.status.isEmpty {
                statusText
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
    }

    @ViewBuilder private var header: some View {
        if let interval = activity.countdown {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    roomHeading.fixedSize()
                    Spacer(minLength: 0)
                    timeHeading(interval)
                }
                VStack(alignment: .leading, spacing: 8) {
                    roomHeading
                    timeHeading(interval)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        } else {
            roomHeading
        }
    }

    private var roomHeading: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let building = activity.room?.building {
                Text(building)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(activity.room?.code ?? activity.state.title)
                .font(.system(activity.room == nil ? .headline : .title,
                              design: .rounded, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(.primary)
    }

    private func timeHeading(_ interval: ClosedRange<Date>) -> some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text("Until \(interval.upperBound, style: .time)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            countdownText(interval)
                .font(.system(.title, design: .rounded, weight: .semibold).monospacedDigit())
                .accessibilityLabel("Time left")
                .accessibilityValue(Text(timerInterval: interval))
        }
        .foregroundStyle(.primary)
        .frame(width: timerWidth * (activity.includesHours ? 1.25 : 1), alignment: .trailing)
    }

    @ViewBuilder private var statusText: some View {
        let tint = activity.room == nil ? Color.secondary : activity.tint(for: colorScheme)
        let label = Text(activity.status)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(tint)
            .contentTransition(.opacity)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
        if activity.room != nil {
            label
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(tint.opacity(colorScheme == .dark ? 0.16 : 0.10),
                            in: RoundedRectangle(cornerRadius: 8))
        } else {
            label
        }
    }
}

private struct ActivityIcon: View {
    let state: ClaimState

    var body: some View {
        Image(systemName: state.resolvedIcon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(state.payloadTint)
            .accessibilityLabel(state.title)
    }
}

private struct IslandActivity {
    let state: ClaimState
    let isStale: Bool
    let now: Date
    let room: ClaimedRoom?

    init(state: ClaimState, isStale: Bool = false, now: Date = .now) {
        self.state = state
        self.isStale = isStale
        self.now = now
        self.room = ClaimedRoom(state: state)
    }

    var countdown: ClosedRange<Date>? {
        guard let end = state.endDate, end > now else { return nil }
        return now...end
    }

    var includesHours: Bool {
        countdown.map { $0.upperBound.timeIntervalSince($0.lowerBound) >= 3600 } ?? false
    }

    var progress: ClosedRange<Date>? {
        guard let end = countdown?.upperBound,
              let start = state.startedAt.flatMap(activityDate), start < end else {
            return nil
        }
        return start...end
    }

    var lastCheck: Date? {
        guard room != nil, location != .checking else { return nil }
        if let time = state.updatedAt.flatMap(activityDate) { return time }
        let prefix = "Updated: "
        guard let line = state.body.split(whereSeparator: \.isNewline)
            .first(where: { $0.hasPrefix(prefix) }) else { return nil }
        let time = line.dropFirst(prefix.count).prefix { $0 != "(" }
        return Self.legacyFormatter.date(from: time.trimmingCharacters(in: .whitespaces))
    }

    private static let legacyFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE MMM dd yyyy HH:mm:ss 'GMT'Z"
        return formatter
    }()

    private var ended: Bool {
        state.endDate.map { $0 <= now } ?? false
    }

    private var location: ClaimLocation {
        if let status = state.locationStatus.flatMap(ClaimLocation.init(rawValue:)) { return status }
        switch state.body.split(whereSeparator: \.isNewline).first?.lowercased() {
        case "you are inside the claimed room": return .insideRoom
        case "you are not inside the claimed room": return .outsideRoom
        case "you are outside the building of the claimed room": return .outsideBuilding
        case "you are outside the campus boundary": return .offCampus
        default: return .checking
        }
    }

    var status: String {
        if room == nil { return state.body }
        if ended { return "Claim ended" }
        if isStale { return "Location out of date" }
        switch location {
        case .checking: return "Checking location"
        case .insideRoom: return "Inside room"
        case .outsideRoom: return "Outside room"
        case .outsideBuilding: return "Outside building"
        case .offCampus: return "Off campus"
        }
    }

    var shortStatus: String {
        if ended { return "Ended" }
        if room == nil { return "Live" }
        if isStale { return "Out of date" }
        switch location {
        case .checking: return "Checking"
        case .insideRoom: return "In room"
        case .outsideRoom, .outsideBuilding: return "Away"
        case .offCampus: return "Off campus"
        }
    }

    var statusSymbol: String {
        if ended { return "clock" }
        if isStale { return "clock.arrow.circlepath" }
        switch location {
        case .checking: return "location"
        case .insideRoom: return "door.left.hand.open"
        case .outsideRoom, .outsideBuilding: return "figure.walk"
        case .offCampus: return "map"
        }
    }

    var tint: Color { tint(for: .dark) }

    func tint(for colorScheme: ColorScheme) -> Color {
        guard room != nil else { return state.payloadTint }
        if ended || isStale || location == .checking {
            return colorScheme == .dark ? .white.opacity(0.72) : .secondary
        }
        if colorScheme == .light {
            return location == .insideRoom
                ? Color(red: 0.06, green: 0.37, blue: 0.21)
                : Color(red: 0.53, green: 0.28, blue: 0.05)
        }
        return location == .insideRoom
            ? Color(red: 0.68, green: 0.96, blue: 0.79)
            : Color(red: 1, green: 0.77, blue: 0.51)
    }

    var accessibilitySummary: String {
        guard let room else { return state.title }
        return "\(room.building) \(room.code), \(status)"
    }
}

private enum ClaimLocation: String {
    case checking, insideRoom, outsideRoom, outsideBuilding, offCampus
}

private struct ClaimedRoom {
    let building: String
    let code: String

    init?(state: ClaimState) {
        let title = state.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffix = " claimed"
        guard title.hasSuffix(suffix),
              state.resolvedIcon == "antenna.radiowaves.left.and.right"
                || state.locationStatus.flatMap(ClaimLocation.init(rawValue:)) != nil else {
            return nil
        }
        let parts = title.dropLast(suffix.count).split(maxSplits: 1, whereSeparator: \.isWhitespace)
        guard parts.count == 2 else { return nil }
        building = String(parts[0])
        code = String(parts[1])
    }

    var url: URL? {
        let allowed = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/%"))
        guard let building = building.addingPercentEncoding(withAllowedCharacters: allowed),
              let code = code.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
        return URL(string: "https://suroom.youcantdrop.com/room/\(building)/\(code)")
    }
}

private extension ClaimState {
    var resolvedIcon: String {
        let name = icon?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "door.left.hand.open" : name
    }

    var endDate: Date? { endsAt.flatMap(activityDate) }

    var payloadTint: Color {
        let hex = color?.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "") ?? ""
        let argb = hex.count == 6 ? "FF\(hex)" : hex
        guard argb.count == 8, let value = UInt32(argb, radix: 16) else { return .green }
        return Color(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: Double(value >> 24) / 255
        )
    }
}

private func activityDate(_ seconds: Double) -> Date? {
    guard seconds.isFinite, seconds > 0 else { return nil }
    return Date(timeIntervalSince1970: seconds)
}

private func countdownText(_ interval: ClosedRange<Date>) -> some View {
    Text(timerInterval: interval, countsDown: true)
        .multilineTextAlignment(.trailing)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
}