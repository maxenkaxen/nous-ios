import Foundation

/// Ett svar i delar som går att rita. Klarar text som fortfarande strömmar in, som ett kodblock utan slut.
enum Block: Equatable {
    case text(String)
    case heading(String)
    case list([Item])
    case quote(String)
    case code(language: String, String)
    case table(head: [String], rows: [[String]])
    case line

    struct Item: Equatable {
        var mark: String
        var depth: Int
        var text: String
    }

    static func parse(_ text: String) -> [Block] {
        var out: [Block] = [], paragraph: [String] = []
        func flush() {
            if !paragraph.isEmpty { out.append(.text(paragraph.joined(separator: "\n"))) }
            paragraph = []
        }
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var i = 0
        while i < lines.count {
            let raw = lines[i], line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") {
                flush()
                let fence = String(line.prefix { $0 == "`" }), language = line.dropFirst(fence.count).trimmingCharacters(in: .whitespaces)
                var code: [String] = []
                i += 1
                while i < lines.count, lines[i].trimmingCharacters(in: .whitespaces) != fence { code.append(lines[i]); i += 1 }
                out.append(.code(language: language, code.joined(separator: "\n")))
            } else if line.isEmpty {
                flush()
            } else if let title = heading(line) {
                flush()
                out.append(.heading(title))
            } else if ["---", "***", "___"].contains(line) {
                flush()
                out.append(.line)
            } else if line.hasPrefix("|"), i + 1 < lines.count, divider(lines[i + 1]) {
                flush()
                let head = cells(line)
                var rows: [[String]] = []
                i += 2
                while i < lines.count, lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("|") {
                    let row = cells(lines[i])
                    rows.append((0..<head.count).map { $0 < row.count ? row[$0] : "" })
                    i += 1
                }
                out.append(.table(head: head, rows: rows))
                continue
            } else if line.hasPrefix(">") {
                flush()
                var quote: [String] = []
                while i < lines.count, lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(">") {
                    quote.append(lines[i].trimmingCharacters(in: .whitespaces).dropFirst().trimmingCharacters(in: .whitespaces))
                    i += 1
                }
                out.append(.quote(quote.joined(separator: "\n")))
                continue
            } else if let item = item(raw) {
                flush()
                if case .list(let items) = out.last, previousIsList(lines, i) { out[out.count - 1] = .list(items + [item]) } else { out.append(.list([item])) }
            } else if paragraph.isEmpty, case .list(var items) = out.last, i > 0, !lines[i - 1].trimmingCharacters(in: .whitespaces).isEmpty {
                // En rad som hör till punkten ovanför.
                items[items.count - 1].text += "\n" + line
                out[out.count - 1] = .list(items)
            } else {
                paragraph.append(line)
            }
            i += 1
        }
        flush()
        return out
    }

    /// Text som inte är färdigskriven, utan halva tecken för fetstil, kod och tabeller som annars skulle blinka till.
    static func partial(_ text: String) -> String {
        var lines = text.components(separatedBy: "\n")
        let inCode = lines.filter { $0.trimmingCharacters(in: .whitespaces).hasPrefix("```") }.count % 2 == 1
        guard !inCode, var last = lines.popLast() else { return text }
        let bare = last.trimmingCharacters(in: .whitespaces)
        // Tabellen visas när raden under rubriken har kommit.
        if bare.hasPrefix("|") || bare.isEmpty {
            let start = (lines.lastIndex { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("|") } ?? -1) + 1
            let table = Array(lines[start...])
            if !table.isEmpty || bare.hasPrefix("|"), table.count < 2 || !divider(table[1]) { return lines[..<start].joined(separator: "\n") }
            return (lines + [last]).joined(separator: "\n")
        }
        if bare.allSatisfy({ "`#*-_>".contains($0) }) { return lines.joined(separator: "\n") }
        while let end = last.last, "*`_".contains(end), !closes(last) { last.removeLast() }
        for mark in ["**", "`"] where last.components(separatedBy: mark).count % 2 == 0 {
            while last.last == " " { last.removeLast() }
            last += mark
        }
        return (lines + [last]).joined(separator: "\n")
    }

    /// Slutar raden med tecken som hör ihop med några tidigare på raden?
    private static func closes(_ line: String) -> Bool {
        line.hasSuffix("**") ? line.components(separatedBy: "**").count % 2 == 1 : line.hasSuffix("`") ? line.components(separatedBy: "`").count % 2 == 1 : false
    }

    private static func heading(_ line: String) -> String? {
        let marks = line.prefix { $0 == "#" }.count
        guard (1...6).contains(marks), line.dropFirst(marks).first == " " else { return nil }
        return line.dropFirst(marks).trimmingCharacters(in: .whitespaces)
    }

    private static func item(_ raw: String) -> Item? {
        let indent = raw.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
        let line = raw.trimmingCharacters(in: .whitespaces), depth = min(3, indent / 2)
        if let first = line.first, "-*•+".contains(first), line.dropFirst().first == " " {
            return Item(mark: "•", depth: depth, text: line.dropFirst(2).trimmingCharacters(in: .whitespaces))
        }
        let digits = line.prefix { $0.isASCII && $0.isNumber }
        guard (1...3).contains(digits.count), let sign = line.dropFirst(digits.count).first, sign == "." || sign == ")", line.dropFirst(digits.count + 1).first == " " else { return nil }
        return Item(mark: digits + ".", depth: depth, text: line.dropFirst(digits.count + 2).trimmingCharacters(in: .whitespaces))
    }

    /// Punkter med en tom rad emellan är fortfarande samma lista.
    private static func previousIsList(_ lines: [String], _ i: Int) -> Bool {
        var j = i - 1
        while j >= 0, lines[j].trimmingCharacters(in: .whitespaces).isEmpty { j -= 1 }
        return j >= 0
    }

    private static func divider(_ line: String) -> Bool {
        let line = line.trimmingCharacters(in: .whitespaces)
        return line.hasPrefix("|") && line.contains("-") && line.allSatisfy { "|-: ".contains($0) }
    }

    private static func cells(_ line: String) -> [String] {
        var line = line.trimmingCharacters(in: .whitespaces)
        if line.hasPrefix("|") { line.removeFirst() }
        if line.hasSuffix("|"), !line.hasSuffix("\\|") { line.removeLast() }
        return line.replacingOccurrences(of: "\\|", with: "\u{1}").components(separatedBy: "|").map { $0.replacingOccurrences(of: "\u{1}", with: "|").trimmingCharacters(in: .whitespaces) }
    }
}
