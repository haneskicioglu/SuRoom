import ActivityKit
import SwiftUI
import WidgetKit

private let sharedDefault = UserDefaults(suiteName: "group.com.youcantdrop.suroom")

struct LiveActivitiesAppAttributes: ActivityAttributes, Identifiable {
    public typealias LiveDeliveryData = ContentState

    public struct ContentState: Codable, Hashable {
        var title: String?
        var body: String?
        var endsAt: Double?
        var icon: String?
        var color: String?
    }

    var id = UUID()
}

extension LiveActivitiesAppAttributes {
    func prefixedKey(_ key: String) -> String {
        "\(id)_\(key)"
    }
}

private struct ActivityData {
    let title: String
    let body: String
    let icon: String
    let accent: Color
    let endDate: Date?

    init(context: ActivityViewContext<LiveActivitiesAppAttributes>) {
        let key = { context.attributes.prefixedKey($0) }

        self.title = context.state.title
            ?? sharedDefault?.string(forKey: key("title"))
            ?? "SuRoom"
        self.body = context.state.body
            ?? sharedDefault?.string(forKey: key("body"))
            ?? ""

        let rawIcon = (context.state.icon
            ?? sharedDefault?.string(forKey: key("icon"))
            ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        self.icon = rawIcon.isEmpty ? "door.left.hand.open" : rawIcon

        let rawColor = context.state.color ?? sharedDefault?.string(forKey: key("color"))
        self.accent = Color(hex: rawColor) ?? .green

        let seconds = context.state.endsAt
            ?? {
                let saved = sharedDefault?.double(forKey: key("endsAt")) ?? 0
                return saved > 0 ? saved : nil
            }()
        self.endDate = seconds.map { Date(timeIntervalSince1970: $0) }
    }

    var countdown: ClosedRange<Date>? {
        let now = Date()
        guard let endDate, endDate > now else { return nil }
        return now...endDate
    }
}

struct liveLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: LiveActivitiesAppAttributes.self) { context in
            let data = ActivityData(context: context)

            HStack(spacing: 12) {
                Image(systemName: data.icon)
                    .font(.title3)
                    .foregroundStyle(data.accent)
                    .frame(width: 36, height: 36)
                    .background(data.accent.opacity(0.2), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(data.title)
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if !data.body.isEmpty {
                        Text(data.body)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(2)
                    }
                }
                .layoutPriority(1)

                Spacer(minLength: 8)

                if let range = data.countdown {
                    Text(timerInterval: range, countsDown: true)
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 72, alignment: .trailing)
                }
            }
            .padding(16)
            .activityBackgroundTint(Color.black.opacity(0.85))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let data = ActivityData(context: context)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: data.icon)
                        .font(.title3)
                        .foregroundStyle(data.accent)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let range = data.countdown {
                        Text(timerInterval: range, countsDown: true)
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(data.accent)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 72, alignment: .trailing)
                            .padding(.trailing, 4)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(data.title)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if !data.body.isEmpty {
                            Text(data.body)
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.85))
                                .lineLimit(2)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: data.icon)
                    .font(.caption)
                    .foregroundStyle(data.accent)
            } compactTrailing: {
                if let range = data.countdown {
                    Text(timerInterval: range, countsDown: true)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(data.accent)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(width: 50, alignment: .trailing)
                } else {
                    Text("Live")
                        .font(.caption2)
                        .foregroundStyle(data.accent)
                }
            } minimal: {
                Image(systemName: data.icon)
                    .font(.caption2)
                    .foregroundStyle(data.accent)
            }
            .keylineTint(data.accent)
        }
    }
}

private extension Color {
    init?(hex: String?) {
        let clean = (hex ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        let argb = clean.count == 6 ? "FF\(clean)" : clean
        guard argb.count == 8, let value = UInt32(argb, radix: 16) else { return nil }
        self.init(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: Double((value >> 24) & 0xFF) / 255
        )
    }
}