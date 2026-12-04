#if canImport(SwiftUI)
import SwiftUI

/// A compact, labelled numeric-entry field; validation belongs to the engine.
public struct ArchLabeledField: View {
    private let title: String
    @Binding private var text: String
    private let maximumWidth: CGFloat?

    public init(_ title: String, text: Binding<String>, maximumWidth: CGFloat? = 130) {
        self.title = title; self._text = text; self.maximumWidth = maximumWidth
    }
    public var body: some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption)
            TextField(title, text: $text)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                #if os(iOS)
                .keyboardType(.numbersAndPunctuation)
                #endif
        }.frame(maxWidth: maximumWidth)
    }
}
#endif
