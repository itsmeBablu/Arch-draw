#if canImport(SwiftUI)
import SwiftUI

/// Compact tool control with the dWalkScan touch target and adaptive selection surface.
public struct ArchToolButton: View {
    @Environment(\.isEnabled) private var isEnabled
    private let title: String
    private let symbol: String
    private let isSelected: Bool
    private let selectionColor: Color
    private let action: () -> Void

    public init(_ title: String, symbol: String, isSelected: Bool, selectionColor: Color, action: @escaping () -> Void) {
        self.title = title; self.symbol = symbol; self.isSelected = isSelected
        self.selectionColor = selectionColor; self.action = action
    }
    public var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.caption.weight(.medium))
                .padding(.horizontal, 10).frame(minWidth: 44, minHeight: 44)
                .background(isSelected ? selectionColor : .clear, in: RoundedRectangle(cornerRadius: 8))
                .opacity(isEnabled ? 1 : 0.45)
        }.buttonStyle(.plain).accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
#endif
