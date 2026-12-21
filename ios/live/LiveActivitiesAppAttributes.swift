import ActivityKit
import Foundation

enum RoomClaimLocationStatus: String {
    case checking
    case insideRoom
    case outsideRoom
    case outsideBuilding
    case offCampus
}

@available(iOS 16.1, *)
struct LiveActivitiesAppAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var title: String
        var body: String
        var endsAt: Double?
        var startedAt: Double?
        var updatedAt: Double?
        var locationStatus: String?
        var icon: String?
        var color: String?
    }

    var id: String
    var notificationId: String?

    var claimID: String { notificationId ?? id }

    @available(iOS 16.2, *)
    @MainActor
    static func relayLocation(
        claimID: String,
        status: RoomClaimLocationStatus,
        body: String,
        updatedAt: Double
    ) async -> [String: String] {
        guard !claimID.isEmpty, updatedAt.isFinite, updatedAt > 0 else { return [:] }
        let reportDate = Date(timeIntervalSince1970: updatedAt)
        let activities = Activity<Self>.activities.filter {
            $0.attributes.claimID == claimID && $0.activityState == .active
        }
        var updateTokens: [String: String] = [:]
        for activity in activities {
            if let pushToken = activity.pushToken, !pushToken.isEmpty {
                updateTokens[activity.id] = pushToken.map { String(format: "%02x", $0) }.joined()
            }
            let content = activity.content
            var state = content.state
            guard updatedAt > (state.updatedAt ?? 0) else { continue }
            state.locationStatus = status.rawValue
            state.body = body
            state.updatedAt = updatedAt

            let next = ActivityContent(
                state: state,
                staleDate: content.staleDate,
                relevanceScore: content.relevanceScore
            )
            if #available(iOS 17.2, *) {
                await activity.update(next, timestamp: reportDate)
            } else {
                await activity.update(next)
            }
        }
        return updateTokens
    }
}