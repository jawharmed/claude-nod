import AppKit
import SwiftUI

struct AboutView: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)
            Text(verbatim: "Claude Nod").font(.title)
            Text("Version \(version)").foregroundStyle(.secondary)
            Text(
                "An independent project, not affiliated with or endorsed by Anthropic. Claude is a trademark of Anthropic."
            )
            .font(.callout)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                Link("Source Code", destination: Links.repository)
                Link("Documentation", destination: Links.documentation)
            }
            Text("MIT License").font(.callout).foregroundStyle(.secondary)
        }
        .padding(28)
        .frame(width: 360)
    }
}
