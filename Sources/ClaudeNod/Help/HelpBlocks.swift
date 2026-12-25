import AppKit
import SwiftUI

struct HelpText: View {
    private let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One numbered step, with the command to type if there is one.
struct HelpStep: View {
    private let number: Int
    private let text: LocalizedStringKey
    private let command: String?

    init(_ number: Int, _ text: LocalizedStringKey, command: String? = nil) {
        self.number = number
        self.text = text
        self.command = command
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(number, format: .number)
                .font(.headline)
                .foregroundStyle(.secondary)
                .frame(minWidth: 14)
            VStack(alignment: .leading, spacing: 8) {
                HelpText(text)
                if let command { HelpCommand(command) }
            }
        }
    }
}

/// Something to paste elsewhere, with a button to copy it.
struct HelpCommand: View {
    @State private var isCopied = false
    private let command: String

    init(_ command: String) {
        self.command = command
    }

    var body: some View {
        HStack {
            Text(verbatim: command)
                .font(.callout.monospaced())
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            Button(isCopied ? "Copied" : "Copy", systemImage: isCopied ? "checkmark" : "doc.on.doc", action: copy)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Copy")
        }
        .padding(8)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 6))
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        isCopied = NSPasteboard.general.setString(command, forType: .string)
    }
}

/// A word or a button of the app, and what it means.
struct HelpItem: View {
    private let title: LocalizedStringKey
    private let symbol: String?
    private let meaning: LocalizedStringKey

    init(_ title: LocalizedStringKey, symbol: String? = nil, _ meaning: LocalizedStringKey) {
        self.title = title
        self.symbol = symbol
        self.meaning = meaning
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            if let symbol {
                Label(title, systemImage: symbol).fontWeight(.medium)
            } else {
                Text(title).fontWeight(.medium)
            }
            HelpText(meaning).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}
