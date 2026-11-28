//
//  Leftover_WidgetLiveActivity.swift
//  Leftover Widget
//
//  Created by Michael Vallen Suryajaya on 28/11/2026.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct Leftover_WidgetAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        // Dynamic stateful properties about your activity go here!
        var emoji: String
    }

    // Fixed non-changing properties about your activity go here!
    var name: String
}

struct Leftover_WidgetLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: Leftover_WidgetAttributes.self) { context in
            // Lock screen/banner UI goes here
            VStack {
                Text("Hello \(context.state.emoji)")
            }
            .activityBackgroundTint(Color.cyan)
            .activitySystemActionForegroundColor(Color.black)

        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded UI goes here.  Compose the expanded UI through
                // various regions, like leading/trailing/center/bottom
                DynamicIslandExpandedRegion(.leading) {
                    Text("Leading")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Trailing")
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Bottom \(context.state.emoji)")
                    // more content
                }
            } compactLeading: {
                Text("L")
            } compactTrailing: {
                Text("T \(context.state.emoji)")
            } minimal: {
                Text(context.state.emoji)
            }
            .widgetURL(URL(string: "http://www.apple.com"))
            .keylineTint(Color.red)
        }
    }
}

extension Leftover_WidgetAttributes {
    fileprivate static var preview: Leftover_WidgetAttributes {
        Leftover_WidgetAttributes(name: "World")
    }
}

extension Leftover_WidgetAttributes.ContentState {
    fileprivate static var smiley: Leftover_WidgetAttributes.ContentState {
        Leftover_WidgetAttributes.ContentState(emoji: "😀")
     }
     
     fileprivate static var starEyes: Leftover_WidgetAttributes.ContentState {
         Leftover_WidgetAttributes.ContentState(emoji: "🤩")
     }
}

#Preview("Notification", as: .content, using: Leftover_WidgetAttributes.preview) {
   Leftover_WidgetLiveActivity()
} contentStates: {
    Leftover_WidgetAttributes.ContentState.smiley
    Leftover_WidgetAttributes.ContentState.starEyes
}
