import Foundation

/// Upgrades mid/low-resolution artwork URLs returned by metadata providers
/// (TMDB `w500`/`w1280`, Cinemeta/Metahub `small`/`medium`, Fanart `preview`)
/// to crisp 4K-ready candidates while always keeping the original URL as a fallback.
enum HighResolutionArtworkURL {
    private static let tmdbSmallSizes: Set<String> = [
        "w92", "w154", "w185", "w300", "w342", "w500"
    ]
    private static let tmdbMidSizes: Set<String> = [
        "w780", "w1280"
    ]

    /// Full-screen backdrops, hero drops, title logos, and Top Shelf artwork.
    /// Always prefers the largest asset the host serves (`original` / `large` / `fanart`).
    static func backdropCandidates(for url: URL) -> [URL] {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host?.lowercased() else {
            return [url]
        }
        var parts = components.path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        switch host {
        case "image.tmdb.org":
            // /t/p/<size>/<file>
            guard parts.count > 4, parts[1] == "t", parts[2] == "p", parts[3] != "original" else {
                return [url]
            }
            parts[3] = "original"
        case "images.metahub.space":
            // /<kind>/<size>/<imdb id>/img
            guard parts.count > 3, ["small", "medium"].contains(parts[2]) else {
                return [url]
            }
            parts[2] = "large"
        case "assets.fanart.tv":
            // /preview/<path> is a downscaled copy of /fanart/<path>.
            guard parts.count > 2, parts[1] == "preview" else {
                return [url]
            }
            parts[1] = "fanart"
        default:
            return [url]
        }
        components.path = parts.joined(separator: "/")
        guard let upgraded = components.url, upgraded != url else { return [url] }
        return [upgraded, url]
    }

    static func backdropCandidates(for text: String) -> [URL] {
        guard let url = URL(string: text) else { return [] }
        return backdropCandidates(for: url)
    }

    /// Card posters, landscape thumbnails, and featured shelves.
    /// Picks a crisp source matching `targetPixelSize` so cards look razor sharp
    /// on Apple TV 4K without wasting bandwidth downloading oversized assets for small tiles.
    static func posterCandidates(for url: URL, targetPixelSize: Int) -> [URL] {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host?.lowercased() else {
            return [url]
        }
        var parts = components.path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        var intermediates: [URL] = []
        switch host {
        case "image.tmdb.org":
            guard parts.count > 4, parts[1] == "t", parts[2] == "p" else { return [url] }
            let currentSize = parts[3]
            if currentSize == "original" { return [url] }
            if targetPixelSize > 1280 {
                parts[3] = "original"
            } else if targetPixelSize > 780 {
                if tmdbSmallSizes.contains(currentSize) || currentSize == "w780" {
                    parts[3] = "w1280"
                } else {
                    return [url]
                }
            } else if tmdbSmallSizes.contains(currentSize) {
                parts[3] = "w780"
            } else {
                return [url]
            }
        case "images.metahub.space":
            guard parts.count > 3, ["small", "medium"].contains(parts[2]) else { return [url] }
            parts[2] = "large"
            // Offer medium as a fallback if large is ever unavailable for a small title.
            if parts[2] == "large", url.path.contains("/small/") {
                var medComponents = components
                var medParts = parts
                medParts[2] = "medium"
                medComponents.path = medParts.joined(separator: "/")
                if let med = medComponents.url, med != url {
                    intermediates.append(med)
                }
            }
        case "assets.fanart.tv":
            guard parts.count > 2, parts[1] == "preview" else { return [url] }
            parts[1] = "fanart"
        default:
            return [url]
        }
        components.path = parts.joined(separator: "/")
        guard let upgraded = components.url, upgraded != url else { return [url] }
        return [upgraded] + intermediates + [url]
    }
}
