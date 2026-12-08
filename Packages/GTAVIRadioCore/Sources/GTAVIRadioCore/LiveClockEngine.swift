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
