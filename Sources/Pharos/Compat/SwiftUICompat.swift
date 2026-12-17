import Foundation
import SwiftUI

extension Task where Success == Never, Failure == Never {
    /// macOS 12–compatible async sleep wrapper avoiding `Duration` (macOS 13+).
    static func sleepSeconds(_ seconds: Double) async {
        let clamped = max(0, seconds)
        guard clamped > 0 else { return }
        try? await sleep(nanoseconds: UInt64(clamped * 1_000_000_000))
    }
}

extension View {
    /// Bridges two-parameter `.onChange` (macOS 14+) and single-parameter `.onChange` (macOS 11–13)
    /// without deprecation warnings under newer SDKs.
    @ViewBuilder
    func onValueChange<V: Equatable>(of value: V, perform action: @escaping (V) -> Void) -> some View {
        if #available(macOS 14.0, *) {
            onChange(of: value) { _, newValue in action(newValue) }
        } else {
            onChange(of: value, perform: action)
        }
    }

    @ViewBuilder
    func pharosNumericTextTransition(value: Double? = nil) -> some View {
        if #available(macOS 14.0, *) {
            if let value {
                contentTransition(.numericText(value: value))
            } else {
                contentTransition(.numericText())
            }
        } else if #available(macOS 13.0, *) {
            contentTransition(.numericText())
        } else {
            self
        }
    }

    @ViewBuilder
    func pharosSymbolReplaceTransition() -> some View {
        if #available(macOS 14.0, *) {
            contentTransition(.symbolEffect(.replace))
        } else {
            self
        }
    }

    @ViewBuilder
    func pharosContinuousHover(onPoint: @escaping (CGPoint?) -> Void) -> some View {
        if #available(macOS 13.0, *) {
            onContinuousHover { phase in
                if case .active(let point) = phase {
                    onPoint(point)
                } else {
                    onPoint(nil)
                }
            }
        } else {
            onHover { hovering in
                onPoint(hovering ? .zero : nil)
            }
        }
    }

    @ViewBuilder
    func pharosScrollDisabled(_ disabled: Bool) -> some View {
        if #available(macOS 13.0, *) {
            scrollDisabled(disabled)
        } else {
            self
        }
    }

    @ViewBuilder
    func pharosHideScrollIndicators() -> some View {
        if #available(macOS 13.0, *) {
            scrollIndicators(.hidden)
        } else {
            self
        }
    }

    @ViewBuilder
    func pharosVisibleHorizontalScrollIndicators() -> some View {
        if #available(macOS 13.0, *) {
            scrollIndicators(.visible, axes: .horizontal)
        } else {
            self
        }
    }

    @ViewBuilder
    func pharosDefaultFocus<V: Hashable>(_ binding: FocusState<V>.Binding, _ value: V) -> some View {
        if #available(macOS 13.0, *) {
            defaultFocus(binding, value)
        } else {
            self
        }
    }
}

struct PharosUnavailableView: View {
    let title: String
    let systemImage: String
    let description: String?

    init(_ title: String, systemImage: String, description: String? = nil) {
        self.title = title
        self.systemImage = systemImage
        self.description = description
    }

    var body: some View {
        if #available(macOS 14.0, *) {
            if let description {
                ContentUnavailableView(title, systemImage: systemImage, description: Text(description))
            } else {
                ContentUnavailableView(title, systemImage: systemImage)
            }
        } else {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 32, weight: .regular))
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.headline)
                if let description, !description.isEmpty {
                    Text(description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
        }
    }
}
