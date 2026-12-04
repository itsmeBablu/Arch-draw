#if canImport(SwiftUI)
import SwiftUI

/// Adaptive floating control surface; respects the system transparency setting.
public struct ArchFloatingSurface: ViewModifier {
    private let cornerRadius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    public init(cornerRadius: CGFloat = 16) { self.cornerRadius = cornerRadius }

    @ViewBuilder public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if reduceTransparency {
            content.background(colorScheme == .dark ? Color.black : Color.white, in: shape)
                .overlay(shape.strokeBorder(Color.primary.opacity(0.2), lineWidth: 1))
        } else {
            #if compiler(>=6.2)
            if #available(iOS 26, macOS 26, *) {
                content.glassEffect(.regular, in: shape)
            } else {
                content.background(.regularMaterial, in: shape)
            }
            #else
            content.background(.regularMaterial, in: shape)
            #endif
        }
    }
}

public extension View {
    func archFloatingSurface(cornerRadius: CGFloat = 16) -> some View {
        modifier(ArchFloatingSurface(cornerRadius: cornerRadius))
    }
}
#endif
