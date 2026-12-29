import Foundation

struct LyricLine: Identifiable, Codable, Equatable, Hashable {
    let id: Int
    let time: TimeInterval
    let text: String
}

enum LRCParser {
    private static let timestampRegex: NSRegularExpression = {
        // Matches [mm:ss], [mm:ss.xx], [mm:ss.xxx], or [mm:ss:xx]
        let pattern = #"\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]"#
        return try! NSRegularExpression(pattern: pattern, options: [])
    }()

    /// Parses standard and multi-timestamp LRC text into sorted `LyricLine` items.
    static func parse(_ lrc: String) -> [LyricLine] {
        var rawEntries: [(time: TimeInterval, text: String)] = []
        let lines = lrc.components(separatedBy: .newlines)

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            let nsLine = trimmed as NSString
            let fullRange = NSRange(location: 0, length: nsLine.length)
            let matches = timestampRegex.matches(in: trimmed, options: [], range: fullRange)
            guard !matches.isEmpty else { continue }

            var timestamps: [TimeInterval] = []
            for match in matches {
                guard match.numberOfRanges >= 3 else { continue }
                let minStr = nsLine.substring(with: match.range(at: 1))
                let secStr = nsLine.substring(with: match.range(at: 2))
                guard let minutes = Double(minStr), let seconds = Double(secStr) else { continue }

                var fraction: Double = 0
                if match.numberOfRanges >= 4, match.range(at: 3).location != NSNotFound {
                    let fracStr = nsLine.substring(with: match.range(at: 3))
                    if let fracVal = Double(fracStr) {
                        switch fracStr.count {
                        case 1: fraction = fracVal / 10.0
                        case 2: fraction = fracVal / 100.0
                        default: fraction = fracVal / 1000.0
                        }
                    }
                }

                timestamps.append(minutes * 60.0 + seconds + fraction)
            }

            let textOnly = timestampRegex
                .stringByReplacingMatches(in: trimmed, options: [], range: fullRange, withTemplate: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)

            let displayText = textOnly.isEmpty ? "♪" : textOnly
            for ts in timestamps {
                rawEntries.append((time: ts, text: displayText))
            }
        }

        rawEntries.sort { $0.time < $1.time }

        return rawEntries.enumerated().map { index, entry in
            LyricLine(id: index, time: entry.time, text: entry.text)
        }
    }

    /// Returns the index of the active lyric line at `time`, or `nil` if before the first line.
    static func activeIndex(in lines: [LyricLine], at time: TimeInterval) -> Int? {
        guard !lines.isEmpty else { return nil }
        if time < lines[0].time {
            return nil
        }

        var low = 0
        var high = lines.count - 1
        var result = 0

        while low <= high {
            let mid = (low + high) / 2
            if lines[mid].time <= time {
                result = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }

        return result
    }

    /// Returns previous, current, and next lyric strings for a given playback time.
    static func surroundingLines(
        in lines: [LyricLine],
        at time: TimeInterval
    ) -> (previous: String, current: String, next: String) {
        guard !lines.isEmpty else {
            return ("", "No synced lyrics", "")
        }

        guard let active = activeIndex(in: lines, at: time) else {
            return ("", "♪", lines.first?.text ?? "")
        }

        let prev = active > 0 ? lines[active - 1].text : ""
        let curr = lines[active].text
        let next = active + 1 < lines.count ? lines[active + 1].text : ""
        return (prev, curr, next)
    }
}
