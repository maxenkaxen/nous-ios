import SwiftUI
import WidgetKit

@main
struct HuginWidgets: WidgetBundle {
    var body: some Widget {
        HuginIsland()
        AskWidget()
        TalkWidget()
        AskControl()
        TalkControl()
    }
}

/// Widgetarna ser alltid likadana ut, så det finns bara en bild att visa.
private struct Still: TimelineProvider {
    struct Entry: TimelineEntry { let date: Date }

    func placeholder(in context: Context) -> Entry { Entry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) { completion(Timeline(entries: [Entry(date: .now)], policy: .never)) }
}

private struct AskFace: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular: RingFace(door: .ny)
        case .systemMedium: WideFace()
        default: SmallFace()
        }
    }
}

/// En ny fråga med tangentbordet uppe.
private struct AskWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "se.nous.fraga", provider: Still()) { _ in
            AskFace().widgetURL(Door.ny.link).containerBackground(Look.card, for: .widget)
        }
        .configurationDisplayName("Fråga Hugin")
        .description("Börjar en ny fråga direkt.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

/// Samtalet, direkt från låsskärmen.
private struct TalkWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "se.nous.prata", provider: Still()) { _ in
            RingFace(door: .prata).widgetURL(Door.prata.link).containerBackground(Look.card, for: .widget)
        }
        .configurationDisplayName("Prata med Hugin")
        .description("Öppnar samtalet, så att du kan prata direkt.")
        .supportedFamilies([.accessoryCircular])
    }
}

// Knapparna i kontrollcentret. De går också att lägga på låsskärmen i stället för ficklampan, och på åtgärdsknappen.

private struct AskControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "se.nous.kontroll.fraga") {
            ControlWidgetButton(action: OpenDoor(.ny)) { Label("Ny fråga", systemImage: "square.and.pencil") }
        }
        .displayName("Ny fråga till Hugin")
        .description("Öppnar en ny fråga med tangentbordet uppe.")
    }
}

private struct TalkControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "se.nous.kontroll.prata") {
            ControlWidgetButton(action: OpenDoor(.prata)) { Label("Prata", systemImage: "waveform") }
        }
        .displayName("Prata med Hugin")
        .description("Öppnar samtalet, så att du kan prata direkt.")
    }
}
