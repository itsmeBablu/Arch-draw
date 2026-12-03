#if canImport(SwiftUI)
import SwiftUI

/// Compact tool control with the dWalkScan touch target and adaptive selection surface.
public struct ArchToolButton: View {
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
                .padding(.horizontal, 10).frame(minHeight: 44)
                .background(isSelected ? selectionColor : .clear, in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(.plain).accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
#endif
