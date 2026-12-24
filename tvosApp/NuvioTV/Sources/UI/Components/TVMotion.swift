import SwiftUI

/// Shared motion curves and transitions tuned for a native Apple TV (tvOS) feel:
/// crisp spring acceleration, gentle settle without distracting overshoot, and
/// immediate focus release on exit to avoid UIKit focus-engine crashes.
enum TVMotion {
    /// Opening a full-screen page (Details, Browse, Cloud Library, Profile → Home).
    /// Weighted and calm, matching the Apple TV app's unhurried deceleration.
    static let pageOpen = Animation.spring(response: 0.52, dampingFraction: 0.94, blendDuration: 0.22)

    /// Closing a full-screen page back to Home or the previous page.
    static let pageClose = Animation.spring(response: 0.44, dampingFraction: 0.94, blendDuration: 0.18)

    /// Entering or exiting the full-screen video player / multiview.
    static let playerOpen = Animation.spring(response: 0.48, dampingFraction: 0.95, blendDuration: 0.20)

    /// Staggered hero and metadata reveal when a Movie or Series Details page opens.
    static let contentReveal = Animation.spring(response: 0.58, dampingFraction: 0.92, blendDuration: 0.22)

    /// Dismissing the launch splash into the app.
    static let splashDismiss = Animation.spring(response: 0.56, dampingFraction: 0.94)

    /// Calm, tactile spring for focused posters, cards, and chips on tvOS.
    static let focusSpring = Animation.spring(response: 0.38, dampingFraction: 0.88)

    /// Weighted press feedback when pressing Select on a card.
    static let pressSpring = Animation.spring(response: 0.26, dampingFraction: 0.84)

    /// Switching filters, sort options, or tabs inside a page.
    static let filterChange = Animation.spring(response: 0.36, dampingFraction: 0.92)

    /// Switching top-level navigation tabs (Home, Search, Library, Calendar, Settings, Collections).
    static let tabSwitch = Animation.spring(response: 0.48, dampingFraction: 0.95, blendDuration: 0.22)
}

extension AnyTransition {
    /// Full-screen page transition with subtle tvOS depth scaling and focus-safe removal.
    static var tvOSPage: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 1.03)),
            removal: .opacity
                .combined(with: .scale(scale: 0.97))
                .combined(
                    with: .modifier(
                        active: LeavingScreenModifier(isLeaving: true),
                        identity: LeavingScreenModifier(isLeaving: false)
                    )
                )
        )
    }

    /// Full-screen player transition with gentle cinema zoom and focus-safe removal.
    static var tvOSPlayer: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 1.02)),
            removal: .opacity
                .combined(with: .scale(scale: 0.985))
                .combined(
                    with: .modifier(
                        active: LeavingScreenModifier(isLeaving: true),
                        identity: LeavingScreenModifier(isLeaving: false)
                    )
                )
        )
    }

    /// Details transition: covers Home immediately on insertion (preventing a black blink or
    /// GPU double-composite stutter) while internal content glides in smoothly, then recedes
    /// with gentle depth scaling on exit back to Home.
    static var tvOSDetails: AnyTransition {
        .asymmetric(
            insertion: .identity,
            removal: .opacity
                .combined(with: .scale(scale: 0.985))
                .combined(
                    with: .modifier(
                        active: LeavingScreenModifier(isLeaving: true),
                        identity: LeavingScreenModifier(isLeaving: false)
                    )
                )
        )
    }

    /// Launch splash exit: subtle zoom-through dissolve into Home.
    static var tvOSSplash: AnyTransition {
        .asymmetric(
            insertion: .identity,
            removal: .opacity.combined(with: .scale(scale: 1.06))
        )
    }

    /// Top-level tab switch: calm opacity cross-fade with gentle depth settle.
    static var tvOSTab: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.99)),
            removal: .opacity
        )
    }
}
