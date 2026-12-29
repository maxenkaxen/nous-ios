import SwiftUI

/// Ett svar direkt mot bakgrunden i full bredd. Bara kod och tabeller får en ruta.
struct AnswerView: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(Block.parse(text).enumerated()), id: \.offset) { _, block in
                BlockView(block: block).equatable()
            }
        }
        .font(.ink(.body))
        .lineSpacing(1)
        .foregroundStyle(Look.text)
        .tint(Look.accent)
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    static func inline(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace, failurePolicy: .returnPartiallyParsedIfPossible)
        var out = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        // Kod mitt i en mening: samma typsnitt som i kodrutorna, inte systemets.
        for run in out.runs where run.inlinePresentationIntent?.contains(.code) == true {
            out[run.range].inlinePresentationIntent = nil
            out[run.range].font = .inkCode
        }
        return out
    }
}

/// Bara stycket som skrivs just nu ritas om.
private struct BlockView: View, Equatable {
    let block: Block

    var body: some View {
        switch block {
        case .text(let text): Text(AnswerView.inline(text))
        case .heading(let text): Text(AnswerView.inline(text)).font(.ink(.title)).accessibilityAddTraits(.isHeader)
        case .list(let items):
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(item.mark).foregroundStyle(Look.muted).monospacedDigit()
                        Text(AnswerView.inline(item.text))
                    }
                    .padding(.leading, Double(item.depth) * 18)
                    .accessibilityElement(children: .combine)
                }
            }
        case .quote(let text):
            Text(AnswerView.inline(text))
                .foregroundStyle(Look.muted)
                .padding(.leading, 14)
                .overlay(alignment: .leading) { PenLine(weight: 2).fill(Look.pen).frame(width: 3) }
        case .code(let language, let code): CodeView(language: language, code: code)
        case .table(let head, let rows): TableView(head: head, rows: rows)
        case .line: PenLine().fill(Look.pen.opacity(0.7)).frame(height: 3)
        }
    }
}

private struct CodeView: View {
    let language: String
    let code: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "kod" : language).font(.ink(.small)).foregroundStyle(Look.muted)
                Spacer()
                CopyButton(label: "Kopiera koden", text: code)
            }
            .padding(.leading, 14)
            ScrollView(.horizontal) {
                Text(code)
                    .font(.inkCode)
                    .lineSpacing(3)
                    .fixedSize()
                    .padding([.horizontal, .bottom], 14)
            }
            .scrollIndicators(.hidden)
        }
        .clipShape(.rect(cornerRadius: 18))
        .pen(18, fill: Look.card, start: 0.02, weight: 1.9, seed: 4)
        // Koden får gå nästan ända ut till skärmens kanter.
        .padding(.horizontal, -10)
    }
}

private struct TableView: View {
    let head: [String]
    let rows: [[String]]
    private var titled: Bool { head.contains { !$0.isEmpty } }

    var body: some View {
        Group {
            if head.count == 2 {
                VStack(spacing: 0) {
                    if titled { row(head).font(.ink(.small)) }
                    ForEach(Array(rows.enumerated()), id: \.offset) { i, cells in
                        row(cells)
                        if i < rows.count - 1 { PenLine().fill(Look.pen.opacity(0.7)).frame(height: 3) }
                    }
                }
                .padding(.horizontal, 14)
            } else {
                ScrollView(.horizontal) {
                    Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                        if titled { GridRow { ForEach(Array(head.enumerated()), id: \.offset) { _, cell in Text(AnswerView.inline(cell)).fontWeight(.semibold) } } }
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, cells in
                            PenLine().fill(Look.pen.opacity(0.7)).frame(height: 3).gridCellUnsizedAxes(.horizontal)
                            GridRow { ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in Text(AnswerView.inline(cell)) } }
                        }
                    }
                    .padding(14)
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(.vertical, head.count == 2 ? 6 : 0)
        .pen(18, start: 0.02, weight: 1.9, seed: 4)
        .padding(.horizontal, -10)
    }

    private func row(_ cells: [String]) -> some View {
        // Grepp och nummer blir lättare att läsa med luft emellan.
        let figures = cells[1].count > 3 && cells[1].allSatisfy { $0.isNumber || $0 == "x" }
        return HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(AnswerView.inline(cells[0])).fontWeight(.semibold)
            Spacer(minLength: 0)
            Text(AnswerView.inline(cells[1])).monospacedDigit().tracking(figures ? 2.4 : 0).foregroundStyle(Look.muted).multilineTextAlignment(.trailing)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

struct CopyButton: View {
    let label: String
    let text: String
    @State private var done = false

    var body: some View {
        RoundButton(label: done ? "Kopierat" : label, icon: done ? .copied : .copy) {
            UIPasteboard.general.string = text
            done = true
        }
        .sensoryFeedback(.success, trigger: done) { _, new in new }
        .task(id: done) {
            guard done else { return }
            try? await Task.sleep(for: .seconds(1.6))
            done = false
        }
    }
}
