import GTAVIRadioCore
import SwiftUI

struct TrackLineText: View {
    let track: TrackEntry
    let titleFont: Font
    let titleColor: Color
    let artistFont: Font
    let artistColor: Color

    var body: some View {
        Text(attributedLine)
            .lineLimit(1)
    }

    private var attributedLine: AttributedString {
        var titlePart = AttributedString(track.title)
        titlePart.font = titleFont
        titlePart.foregroundColor = titleColor

        guard let artist = track.artist, !artist.isEmpty else {
            return titlePart
        }

        var artistPart = AttributedString(" - \(artist)")
        artistPart.font = artistFont
        artistPart.foregroundColor = artistColor
        return titlePart + artistPart
    }
}
