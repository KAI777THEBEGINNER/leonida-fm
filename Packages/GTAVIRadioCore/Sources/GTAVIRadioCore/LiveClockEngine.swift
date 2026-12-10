import Foundation

public enum LiveClockEngine {
    public static func normalizedSkips(_ skips: [SkipRange], duration: Double) -> [SkipRange] {
        guard duration > 0 else { return [] }
        let sorted = skips.sorted { $0.start < $1.start }
        var out: [SkipRange] = []
        for range in sorted {
            let start = max(0, range.start)
            let end = min(duration, range.end)
            guard end > start else { continue }
            if let last = out.last, start <= last.end {
                out[out.count - 1] = SkipRange(start: last.start, end: max(last.end, end))
            } else {
                out.append(SkipRange(start: start, end: end))
            }
        }
        return out
    }

    public static func playableDuration(duration: Double, skips: [SkipRange]) -> Double {
        guard duration > 0 else { return 0 }
        let ranges = normalizedSkips(skips, duration: duration)
        let skipped = ranges.reduce(0.0) { $0 + ($1.end - $1.start) }
        return max(0, duration - skipped)
    }

    public static func liveTime(
        at timestamp: TimeInterval,
        duration: Double,
        skips: [SkipRange],
        epoch: TimeInterval = 0
    ) -> Double {
        guard duration.isFinite, duration > 0 else { return 0 }
        let ranges = normalizedSkips(skips, duration: duration)
        let playable = duration - ranges.reduce(0.0) { $0 + ($1.end - $1.start) }
        guard playable > 0 else { return 0 }

        let elapsed = timestamp - epoch
        var remainder = elapsed.truncatingRemainder(dividingBy: playable)
        if remainder < 0 {
            remainder += playable
        }
        var t = floor(remainder)
        if t >= playable {
            t = 0
        }

        for range in ranges {
            if t < range.start { break }
            t += (range.end - range.start)
        }

        let upper = duration >= 1 ? duration - 1 : max(0, duration - 0.001)
        return min(t, upper)
    }

    public static func playableOffset(
        for rawPosition: Double,
        duration: Double,
        skips: [SkipRange]
    ) -> Double {
        guard duration.isFinite, duration > 0, rawPosition.isFinite else { return 0 }
        let clamped = min(duration, max(0, rawPosition))
        let ranges = normalizedSkips(skips, duration: duration)
        var skippedBefore = 0.0
        for range in ranges {
            if clamped <= range.start { break }
            skippedBefore += min(clamped, range.end) - range.start
        }
        return max(0, clamped - skippedBefore)
    }

    public static func broadcastDate(
        for rawPosition: Double,
        at referenceDate: Date,
        duration: Double,
        skips: [SkipRange],
        epoch: TimeInterval = 0,
        cycleOffset: Int = 0
    ) -> Date? {
        guard duration.isFinite, duration > 0 else { return nil }
        let playable = playableDuration(duration: duration, skips: skips)
        guard playable > 0 else { return nil }
        let elapsed = referenceDate.timeIntervalSince1970 - epoch
        let cycleStart = epoch + (floor(elapsed / playable) + Double(cycleOffset)) * playable
        let offset = playableOffset(for: rawPosition, duration: duration, skips: skips)
        return Date(timeIntervalSince1970: cycleStart + offset)
    }

    public static func stitchedSchedule(
        for tracks: [TrackEntry],
        padCount: Int = 3
    ) -> [BroadcastScheduleItem] {
        guard !tracks.isEmpty else { return [] }
        let pad = min(max(0, padCount), tracks.count)
        var items: [BroadcastScheduleItem] = []
        items.reserveCapacity(tracks.count + pad * 2)
        if pad > 0 {
            for track in tracks.suffix(pad) {
                items.append(BroadcastScheduleItem(cycleOffset: -1, track: track))
            }
        }
        for track in tracks {
            items.append(BroadcastScheduleItem(cycleOffset: 0, track: track))
        }
        if pad > 0 {
            for track in tracks.prefix(pad) {
                items.append(BroadcastScheduleItem(cycleOffset: 1, track: track))
            }
        }
        return items
    }

    public static func formatWallClockTime(
        _ date: Date,
        format: ClockTimeFormat = .twentyFourHour,
        isFuture: Bool = false,
        calendar: Calendar = .current
    ) -> String {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        let hour24 = components.hour ?? 0
        let minute = components.minute ?? 0

        let formatted: String
        switch format {
        case .twentyFourHour:
            formatted = String(format: "%02d:%02d", hour24, minute)
        case .twelveHour:
            let isPM = hour24 >= 12
            let hour12 = (hour24 % 12 == 0) ? 12 : (hour24 % 12)
            formatted = String(format: "%d:%02d %@", hour12, minute, isPM ? "PM" : "AM")
        }

        return isFuture ? "~\(formatted)" : formatted
    }

    public static func catchUp(
        start: Double,
        elapsedSeconds: TimeInterval,
        duration: Double,
        loop: Bool = true
    ) -> Double {
        let t = max(0, start + max(0, elapsedSeconds))
        guard duration.isFinite, duration > 0 else { return t }
        return loop ? t.truncatingRemainder(dividingBy: duration) : min(t, duration)
    }

    public static func skipTarget(
        for position: Double,
        duration: Double,
        skips: [SkipRange]
    ) -> Double? {
        guard !skips.isEmpty, duration > 0 else { return nil }
        let ranges = normalizedSkips(skips, duration: duration)
        guard !ranges.isEmpty else { return nil }
        for range in ranges {
            if position >= range.start && position < range.end {
                if range.end >= duration {
                    return ranges[0].start <= 0 ? ranges[0].end : 0
                }
                return range.end
            }
        }
        return nil
    }

    public static func currentTrack(at position: Double, in tracks: [TrackEntry]) -> TrackEntry? {
        guard !tracks.isEmpty, position >= 0 else { return nil }
        var lo = 0
        var hi = tracks.count - 1
        var found: TrackEntry?
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if tracks[mid].start <= position {
                found = tracks[mid]
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        guard let track = found else { return nil }
        if let end = track.end, position >= end {
            return nil
        }
        return track
    }

    public static func filterStations(
        _ stations: [Station],
        tab: StationTab,
        starredIDs: Set<String>,
        searchQuery: String
    ) -> [Station] {
        stations.filter { station in
            let matchesTab: Bool
            switch tab {
            case .all:
                matchesTab = true
            case .starred:
                matchesTab = starredIDs.contains(station.id)
            }
            guard matchesTab else { return false }
            return station.matches(searchQuery: searchQuery)
        }
    }

    public static func sortStations(
        _ stations: [Station],
        order: StationSortOrder,
        language: ResolvedLanguage
    ) -> [Station] {
        switch order {
        case .featured:
            return stations
        case .alphabetical:
            let strings = RadioStrings(language: language)
            return stations.sorted { lhs, rhs in
                let lhsKey = sortKey(for: strings.stationName(for: lhs), language: language)
                let rhsKey = sortKey(for: strings.stationName(for: rhs), language: language)
                let comparison = lhsKey.localizedStandardCompare(rhsKey)
                if comparison != .orderedSame {
                    return comparison == .orderedAscending
                }
                return lhs.id < rhs.id
            }
        }
    }

    public static func sortKey(for displayName: String, language: ResolvedLanguage) -> String {
        switch language {
        case .en:
            return displayName.lowercased()
        case .zhHans:
            let latin = displayName.applyingTransform(.toLatin, reverse: false) ?? displayName
            let stripped = latin.applyingTransform(.stripDiacritics, reverse: false) ?? latin
            return stripped
                .lowercased()
                .split(whereSeparator: \.isWhitespace)
                .joined(separator: " ")
        }
    }

    public static func stepStation(ids: [String], currentID: String?, delta: Int) -> Int? {
        let count = ids.count
        guard count > 0 else { return nil }
        guard let currentID, let idx = ids.firstIndex(of: currentID) else {
            return delta >= 0 ? 0 : count - 1
        }
        return (((idx + delta) % count) + count) % count
    }
}
