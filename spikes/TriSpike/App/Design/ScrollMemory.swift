import SwiftUI

/// Where a screen was scrolled to, kept outside the views. A theme change rebuilds the whole shell, which would
/// send the screen back to the top: the athlete taps a theme at the bottom of Learn and loses their place. The
/// appearance card asks this to hold the place just before the change, and the rebuilt screen takes it back once.
@MainActor
final class ScrollMemory {
    static let shared = ScrollMemory()

    private var live: [String: CGFloat] = [:]
    private var held: [String: CGFloat] = [:]

    /// Called as the screen scrolls.
    func note(_ key: String, offset: CGFloat) { live[key] = max(0, offset) }

    /// Keeps every screen's current place for the rebuild that is about to happen.
    func holdForRebuild() { held = live }

    /// The place to go back to, handed out once. Nil when nothing was held, so an ordinary first appearance starts at the top.
    func take(_ key: String) -> CGFloat? { held.removeValue(forKey: key) }

    func clear() {
        live = [:]
        held = [:]
    }

    /// Waits until a screen that has just appeared is on its navigation bar. Pair it with `glide`: a scroll that
    /// jumps leaves the large title standing over the content, a short animated one collapses it as a finger would.
    static func settle() async {
        try? await Task.sleep(for: .milliseconds(120))
    }

    /// The short animation a programmatic scroll rides, so the navigation bar follows it.
    static let glide: Animation = .easeOut(duration: 0.2)
}

/// Put on a ScrollView: it reports its place to `ScrollMemory` and returns to a held place after a rebuild.
struct RemembersScroll: ViewModifier {
    var key: String
    @State private var position = ScrollPosition()

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
                ScrollMemory.shared.note(key, offset: y)
            }
            .task {
                let held = ScrollMemory.shared.take(key)
                guard let y = (held ?? 0) > 0 ? held : ShotScroll.requested else { return }
                await ScrollMemory.settle()
                withAnimation(ScrollMemory.glide) { position.scrollTo(y: y) }
            }
    }
}

/// Screenshot runs only: `-shotScroll <points>` opens a screen already scrolled down, so the lower half can be
/// captured without touching it. A Release build never reads the argument.
struct ShotScroll: ViewModifier {
    @State private var position = ScrollPosition()

    /// The offset asked for at launch, or nil.
    static var requested: CGFloat? {
        LaunchArgs.value("-shotScroll").flatMap(Double.init).map { CGFloat(max(0, $0)) }
    }

    func body(content: Content) -> some View {
        if let y = Self.requested {
            content
                .scrollPosition($position)
                .task {
                    await ScrollMemory.settle()
                    withAnimation(ScrollMemory.glide) { position.scrollTo(y: y) }
                }
        } else {
            content
        }
    }
}

extension View {
    /// Keeps this scroll view's place across a theme change.
    func remembersScroll(_ key: String) -> some View { modifier(RemembersScroll(key: key)) }
    /// Put on a screen's root ScrollView so `-shotScroll <points>` can capture its lower half. A screen that
    /// already uses `remembersScroll` gets this for free and must not add it again.
    func shotScroll() -> some View { modifier(ShotScroll()) }
}
