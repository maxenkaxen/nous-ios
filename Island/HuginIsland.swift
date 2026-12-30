import ActivityKit
import SwiftUI
import WidgetKit

/// Samma färger och typsnitt som sidorna i `web/`.
private enum Look {
    static let card = Color(hex: "#000000"), text = Color(hex: "#F4F4F4"), body = Color(hex: "#ECECEC"), muted = Color(hex: "#A6A6A6")
    static func font(_ size: Double, _ weight: Font.Weight = .regular) -> Font { .custom("Schibsted Grotesk", fixedSize: size).weight(weight) }
}

@main
struct HuginIsland: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: HuginActivity.self) { context in
            LockCard(work: context.attributes, state: context.state)
                .padding(16)
                .widgetURL(context.attributes.link)
                .activityBackgroundTint(Look.card)
                .activitySystemActionForegroundColor(Look.text)
        } dynamicIsland: { context in
            let state = context.state, work = context.attributes, busy = state.answer == nil
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Perched(work: work, busy: busy).frame(width: 42, height: 42).padding(.leading, 6) }
                DynamicIslandExpandedRegion(.trailing) { if busy { Elapsed(since: work.since).padding(.trailing, 6) } }
                DynamicIslandExpandedRegion(.center) { Text(work.title).font(Look.font(18, .semibold)).foregroundStyle(Look.text).lineLimit(1) }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(state.answer ?? state.doing)
                        .font(Look.font(16)).foregroundStyle(busy ? Look.muted : Look.body)
                        .lineLimit(3).minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentTransition(.opacity)
                        .padding(.horizontal, 10)
                }
            } compactLeading: {
                Perched(work: work, busy: busy).frame(width: 25, height: 25)
            } compactTrailing: {
                Text(busy ? Self.short(state.doing) : state.needs ? "Väntar" : "Klar").font(Look.font(14, .medium)).foregroundStyle(Look.text).lineLimit(1).frame(maxWidth: 76)
            } minimal: {
                Perched(work: work, busy: busy).frame(width: 23, height: 23)
            }
            .widgetURL(work.link)
        }
    }

    /// Ön har plats för ett ord: "Öppnar butikens sida" blir "Öppnar".
    static func short(_ doing: String) -> String { doing.split(whereSeparator: { " :".contains($0) }).first.map(String.init) ?? "Tänker" }
}

private struct LockCard: View {
    let work: HuginActivity
    let state: HuginActivity.ContentState

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Perched(work: work, busy: state.answer == nil).frame(width: 50, height: 50)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(work.title).font(Look.font(18, .semibold)).foregroundStyle(Look.text).lineLimit(1)
                    Spacer()
                    if state.answer == nil { Elapsed(since: work.since) }
                }
                Text(state.answer ?? state.doing).font(Look.font(16)).foregroundStyle(state.answer == nil ? Look.muted : Look.body).lineLimit(4).contentTransition(.opacity)
            }
        }
    }
}

private struct Elapsed: View {
    let since: Date

    var body: some View {
        Text(timerInterval: since...since.addingTimeInterval(7200), countsDown: false)
            .font(Look.font(14)).foregroundStyle(Look.muted)
            .multilineTextAlignment(.trailing)
            .frame(width: 60, alignment: .trailing)
    }
}

/// Den som jobbar. En bot är sin fågel, som nickar medan den håller på och står stilla när den är klar.
/// En vanlig chatt har ingen bot, så där är det samma svärm av prickar som i chatten.
private struct Perched: View {
    @Environment(\.isLuminanceReduced) private var dimmed
    @Environment(\.accessibilityReduceMotion) private var calm
    let work: HuginActivity
    let busy: Bool

    var body: some View {
        GeometryReader { area in
            let size = min(area.size.width, area.size.height)
            Group {
                if busy, !dimmed, !calm, Blink.works { Flipbook(count: 16, since: work.since, size: size) { bird(sin(Double($0) / 16 * 2 * .pi), Double($0) / 16) } } else { bird(0) }
            }
            .frame(width: size, height: size)
            .frame(width: area.size.width, height: area.size.height)
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder private func bird(_ nod: Double, _ turn: Double = 0) -> some View {
        if work.figure == Swarm.name { Swarm(turn: turn).fill(Color(hex: work.color)) } else { figure(nod) }
    }

    private func figure(_ nod: Double) -> some View {
        Bird(name: work.figure).fill(Color(hex: work.color))
            .overlay { Bird(name: work.figure, part: .marks).fill(Look.card) }
            .overlay { Bird(name: work.figure, part: .beak).fill(Color(hex: Bird.beak(work.figure, work.color))) }
            .rotationEffect(.degrees(nod * 5), anchor: .bottom)
    }
}

/// Bilderna i tur och ordning, ett varv på två sekunder. Ön får inte rita fritt, så varje steg är en egen bild.
private struct Flipbook<Page: View>: View {
    let count: Int
    let since: Date
    let size: Double
    @ViewBuilder let page: (Int) -> Page

    var body: some View {
        let step = 2 / Double(count)
        ForEach(0..<count, id: \.self) { n in
            // Bilderna går omlott en aning, så att fågeln aldrig blinkar till. En bild får synas högst en sekund.
            page(n)
                .mask { Blink(start: since.addingTimeInterval(Double(n) * step - 4), size: size * 1.3) }
                .mask { Blink(start: since.addingTimeInterval(Double(n + 1) * step - 4.97), size: size * 1.3) }
        }
    }
}

/// En ruta som syns varannan sekund, räknat från `start`. Det är en tidräknare i ett typsnitt där jämna siffror är fyllda
/// och udda är tomma. Tidräknare är det enda som går av sig självt här. Två rutor på varandra ger ett kort fönster.
private struct Blink: View {
    static let works = UIFont(name: "NousBlink", size: 12) != nil
    let start: Date
    let size: Double

    var body: some View {
        // Bara den sista siffran får plats, resten hamnar utanför till vänster.
        Text(timerInterval: start...start.addingTimeInterval(8 * 3600), countsDown: false)
            .font(.custom("NousBlink", fixedSize: size))
            .lineLimit(1)
            .multilineTextAlignment(.trailing)
            .contentTransition(.identity)
            .frame(width: size * 7, height: size, alignment: .trailing)
            .frame(width: size, height: size, alignment: .trailing)
            .clipped()
    }
}
