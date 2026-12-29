import SwiftUI
import WidgetKit

@main
struct LyriBarWidgetsBundle: WidgetBundle {
    var body: some Widget {
        LyricsLiveActivity()
        CarPlayLyricsWidget()
    }
}
