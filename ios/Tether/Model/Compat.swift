import Perception
import SwiftUI
import UIKit

// Helpers that let the app run on iOS 16 while using the newer APIs where the system has them.

private struct AppModelKey: EnvironmentKey {
    @MainActor static var defaultValue: AppModel { AppModel.shared }
}

private struct RouterKey: EnvironmentKey {
    @MainActor static var defaultValue: Router { Router.shared }
}

extension EnvironmentValues {
    var appModel: AppModel {
        get { self[AppModelKey.self] }
        set { self[AppModelKey.self] = newValue }
    }
    var router: Router {
        get { self[RouterKey.self] }
        set { self[RouterKey.self] = newValue }
    }
}

extension MainActor {
    /// `MainActor.assumeIsolated` needs iOS 17; the callers are already on the main queue.
    static func assumeIsolatedCompat<T>(_ body: @MainActor @escaping () -> T) -> T {
        if #available(iOS 17, *) { return assumeIsolated(body) }
        return unsafeBitCast(body, to: (() -> T).self)()
    }
}

extension View {
    /// `onChange(of:)` with the new value only (the two-value form needs iOS 17).
    func onChangeCompat<V: Equatable>(of value: V, _ action: @escaping (V) -> Void) -> some View {
        onChange(of: value, perform: action)
    }

    /// A scroll view that starts at its end (`defaultScrollAnchor(.bottom)` on iOS 17).
    @ViewBuilder
    func bottomAnchoredCompat<ID: Hashable>(_ proxy: ScrollViewProxy, last: ID?) -> some View {
        if #available(iOS 17, *) {
            defaultScrollAnchor(.bottom)
        } else {
            onAppear { if let last { proxy.scrollTo(last, anchor: .bottom) } }
        }
    }
}

/// `ContentUnavailableView` (iOS 17) with a plain stand-in for iOS 16.
struct EmptyStateView: View {
    private let title: Text
    private let image: String
    private let detail: Text?
    private let searchText: String?

    init(_ title: LocalizedStringKey, systemImage: String, description: Text? = nil) {
        self.title = Text(title); image = systemImage; detail = description; searchText = nil
    }

    init(_ title: String, systemImage: String, description: Text? = nil) {
        self.title = Text(title); image = systemImage; detail = description; searchText = nil
    }

    init(searchText searchText_: String) {
        title = Text("No Results for “\(searchText_)”"); image = "magnifyingglass"
        detail = Text("Check the spelling or try a new search."); searchText = searchText_
    }

    var body: some View {
        if #available(iOS 17, *) {
            if let searchText { ContentUnavailableView.search(text: searchText) }
            else { ContentUnavailableView { Label { title } icon: { Image(systemName: image) } } description: { detail } }
        } else {
            VStack(spacing: 8) {
                Image(systemName: image).font(.system(size: 44)).foregroundStyle(.secondary)
                title.font(.title2.weight(.bold)).multilineTextAlignment(.center)
                if let detail { detail.font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center) }
            }
            .padding(24)
        }
    }
}

// MARK: - Theme

/// The app's look. Colours come from the asset catalog (Light and Dark variants), so everything follows the system
/// appearance; backgrounds use the system's own semantic colours.
enum Theme {
    static let accent = Color("AccentColor")
    static let accentDeep = Color("AccentDeep")
    /// Text and icons on top of the accent colour (white on the light theme's teal, near-black on the dark theme's).
    static let onAccent = Color("OnAccent")

    static var brand: LinearGradient {
        LinearGradient(colors: [accent, accentDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private static let palette: [(Color, Color)] = [
        (Color(red: 0.36, green: 0.62, blue: 0.98), Color(red: 0.20, green: 0.40, blue: 0.86)),   // blue
        (Color(red: 0.62, green: 0.46, blue: 0.96), Color(red: 0.44, green: 0.28, blue: 0.82)),   // violet
        (Color(red: 0.96, green: 0.50, blue: 0.66), Color(red: 0.82, green: 0.30, blue: 0.50)),   // pink
        (Color(red: 0.98, green: 0.62, blue: 0.36), Color(red: 0.88, green: 0.42, blue: 0.20)),   // orange
        (Color(red: 0.96, green: 0.78, blue: 0.30), Color(red: 0.86, green: 0.60, blue: 0.14)),   // amber
        (Color(red: 0.40, green: 0.80, blue: 0.52), Color(red: 0.22, green: 0.62, blue: 0.38)),   // green
        (Color(red: 0.30, green: 0.80, blue: 0.80), Color(red: 0.14, green: 0.60, blue: 0.64)),   // teal
        (Color(red: 0.52, green: 0.58, blue: 0.96), Color(red: 0.34, green: 0.38, blue: 0.84)),   // indigo
    ]

    /// A colour pair for a name's avatar: the same name always gets the same colours (`hashValue` changes per launch).
    static func avatarGradient(for name: String) -> LinearGradient {
        var h: UInt = 5381
        for u in name.unicodeScalars { h = h &* 33 &+ UInt(u.value) }
        let pair = palette[Int(h % UInt(palette.count))]
        return LinearGradient(colors: [pair.0, pair.1], startPoint: .top, endPoint: .bottom)
    }

    /// A neutral grey pair for a number without a name.
    static let neutralGradient = LinearGradient(
        colors: [Color(red: 0.65, green: 0.67, blue: 0.72), Color(red: 0.52, green: 0.54, blue: 0.58)],
        startPoint: .top, endPoint: .bottom)
}

/// Decoded contact photos, so a list does not decode the same base64 image again on every redraw.
final class PhotoCache {
    static let shared = PhotoCache()
    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 200
        return c
    }()

    func image(for base64: String) -> UIImage? {
        let key = "\(base64.count):\(base64.prefix(48)):\(base64.suffix(48))" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let data = Data(base64Encoded: base64), let img = UIImage(data: data) else { return nil }
        cache.setObject(img, forKey: key)
        return img
    }
}

extension View {
    /// A rounded card on a grouped background.
    func themeCard(radius: CGFloat = 18) -> some View {
        background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}
