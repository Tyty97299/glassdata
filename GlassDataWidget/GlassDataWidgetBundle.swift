import WidgetKit
import SwiftUI

@main
struct GlassDataWidgetBundle: WidgetBundle {
    var body: some Widget {
        RemainingWidget()
        TodayWidget()
        LockScreenWidget()
    }
}
