import WidgetKit
import SwiftUI

@main
struct Droword_WidgetBundle: WidgetBundle {
    var body: some Widget {
        AddWordQuickWidget()
        RecentWordsWidget()
        ReviewCardWidget()
        Droword_Widget()
    }
}
