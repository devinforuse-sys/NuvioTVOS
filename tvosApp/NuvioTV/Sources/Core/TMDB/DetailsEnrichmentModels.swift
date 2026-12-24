import Foundation

/// A YouTube trailer, teaser, or clip returned by TMDB for the Details Trailers row.
struct TmdbTrailerVideo: Identifiable, Equatable {
    /// YouTube video key.
    let id: String
    let name: String
    let type: String
    let official: Bool
    let publishedAt: String?

    var thumbnailURL: String {
        "https://img.youtube.com/vi/\(id)/hqdefault.jpg"
    }

    var highResThumbnailURL: String {
        "https://img.youtube.com/vi/\(id)/maxresdefault.jpg"
    }

    var youtubeURL: URL? {
        URL(string: "https://www.youtube.com/watch?v=\(id)")
    }
}

/// A streaming, rent, or buy provider from TMDB `watch/providers` (JustWatch attribution).
struct TmdbWatchProvider: Identifiable, Equatable {
    let id: String
    let providerId: Int
    let name: String
    let logoURL: String?
    /// "Stream", "Rent", or "Buy".
    let kind: String
}

/// Additional real metadata fetched in a single cached TMDB request for the Details page.
struct TmdbDetailsExtras: Equatable {
    let tagline: String?
    let status: String?
    let releaseDate: String?
    let countries: [String]
    let budget: Int64?
    let revenue: Int64?
    let voteAverage: Double?
    let voteCount: Int?
    let keywords: [String]
    let trailers: [TmdbTrailerVideo]
    let watchProviders: [TmdbWatchProvider]
    let reviews: [TraktCommentReview]
}

/// One track from a verified soundtrack album returned by Apple's public iTunes Search API.
struct DetailsSoundtrackTrack: Identifiable, Equatable {
    let id: String
    let number: Int
    let title: String
    let artist: String
    let durationText: String?
    let previewURL: String?
    let appleMusicURL: String?

    var spotifySearchURL: URL? {
        let query = [title, artist].filter { !$0.isEmpty }.joined(separator: " ")
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return nil
        }
        return URL(string: "https://open.spotify.com/search/\(encoded)")
    }

    var spotifyAppURL: URL? {
        let query = [title, artist].filter { !$0.isEmpty }.joined(separator: " ")
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            return nil
        }
        return URL(string: "spotify:search:\(encoded)")
    }

    var resolvedAppleMusicURL: URL? {
        guard let raw = appleMusicURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else { return nil }
        return URL(string: raw)
    }
}

/// Soundtrack album details fetched from Apple's public iTunes Search & Lookup API.
struct DetailsSoundtrack: Equatable {
    let collectionId: Int
    let title: String
    let artist: String
    let year: String?
    let artworkURL: String?
    let trackCount: Int
    let appleMusicURL: String?
    let tracks: [DetailsSoundtrackTrack]
}

/// Lightweight cached lookup for movie/TV original soundtrack albums via Apple's public iTunes API.
/// Returns `nil` unless a genuine soundtrack/score album match is found so unrelated albums never appear.
enum DetailsSoundtrackService {
    private actor Cache {
        private var entries: [String: DetailsSoundtrack?] = [:]
        func get(_ key: String) -> (found: Bool, value: DetailsSoundtrack?) {
            if let value = entries[key] {
                return (true, value)
            }
            return (false, nil)
        }
        func set(_ key: String, value: DetailsSoundtrack?) {
            if entries.count > 48, let first = entries.keys.first {
                entries.removeValue(forKey: first)
            }
            entries[key] = value
        }
    }

    private static let cache = Cache()

    static func fetchSoundtrack(for meta: NuvioMeta) async -> DetailsSoundtrack? {
        let title = meta.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard title.count >= 2 else { return nil }
        let year = meta.year
        let cacheKey = "\(title.lowercased())|\(year.map(String.init) ?? "")"
        let cached = await cache.get(cacheKey)
        if cached.found {
            return cached.value
        }

        let queryParts = [title, year.map(String.init), "soundtrack"].compactMap { $0 }
        let term = queryParts.joined(separator: " ")
        guard let encoded = term.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let searchURL = URL(string: "https://itunes.apple.com/search?term=\(encoded)&entity=album&limit=8") else {
            await cache.set(cacheKey, value: nil)
            return nil
        }

        guard let (searchData, searchResponse) = try? await URLSession.shared.data(from: searchURL),
              let http = searchResponse as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let bestAlbum = parseBestAlbum(from: searchData, title: title, year: year) else {
            await cache.set(cacheKey, value: nil)
            return nil
        }

        guard let lookupURL = URL(string: "https://itunes.apple.com/lookup?id=\(bestAlbum.collectionId)&entity=song&limit=60"),
              let (lookupData, lookupResponse) = try? await URLSession.shared.data(from: lookupURL),
              let lookupHTTP = lookupResponse as? HTTPURLResponse,
              (200...299).contains(lookupHTTP.statusCode) else {
            await cache.set(cacheKey, value: nil)
            return nil
        }

        let tracks = parseTracks(from: lookupData)
        guard !tracks.isEmpty else {
            await cache.set(cacheKey, value: nil)
            return nil
        }

        let soundtrack = DetailsSoundtrack(
            collectionId: bestAlbum.collectionId,
            title: bestAlbum.title,
            artist: bestAlbum.artist,
            year: bestAlbum.year,
            artworkURL: bestAlbum.artworkURL,
            trackCount: max(bestAlbum.trackCount, tracks.count),
            appleMusicURL: bestAlbum.appleMusicURL,
            tracks: tracks
        )
        await cache.set(cacheKey, value: soundtrack)
        return soundtrack
    }

    private struct AlbumCandidate {
        let collectionId: Int
        let title: String
        let artist: String
        let year: String?
        let artworkURL: String?
        let trackCount: Int
        let appleMusicURL: String?
        let score: Int
    }

    private static func normalized(_ value: String) -> String {
        value.lowercased()
            .replacingOccurrences(of: "the ", with: "")
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private static func parseBestAlbum(from data: Data, title: String, year: Int?) -> AlbumCandidate? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]],
              !results.isEmpty else {
            return nil
        }

        let targetNorm = normalized(title)
        guard !targetNorm.isEmpty else { return nil }
        let soundtrackKeywords = [
            "soundtrack",
            "original motion picture",
            "original score",
            "original television",
            "original tv",
            "original series",
            "from the motion picture",
            "music from"
        ]

        var best: AlbumCandidate?
        for item in results {
            guard let collectionId = item["collectionId"] as? Int,
                  let collectionName = (item["collectionName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !collectionName.isEmpty else {
                continue
            }
            let lower = collectionName.lowercased()
            let normAlbum = normalized(collectionName)
            let isSoundtrack = soundtrackKeywords.contains { lower.contains($0) }
                || ((item["primaryGenreName"] as? String)?.lowercased().contains("soundtrack") == true)
            guard isSoundtrack else { continue }
            guard normAlbum.contains(targetNorm) else { continue }

            let releaseString = item["releaseDate"] as? String
            let albumYearString = releaseString.map { String($0.prefix(4)) }
            let albumYear = albumYearString.flatMap(Int.init)

            var score = 100
            if normAlbum.hasPrefix(targetNorm) { score += 30 }
            if lower.contains("original motion picture soundtrack") || lower.contains("original soundtrack") {
                score += 25
            } else if lower.contains("original score") {
                score += 20
            }
            if let year, let albumYear {
                let diff = abs(year - albumYear)
                if diff == 0 {
                    score += 40
                } else if diff == 1 {
                    score += 25
                } else if diff <= 2 {
                    score += 5
                } else {
                    // Avoid matching a completely unrelated remake/sequel decades apart.
                    continue
                }
            }
            let trackCount = (item["trackCount"] as? Int) ?? 0
            if trackCount < 3 { continue }
            if trackCount >= 8 { score += 10 }

            let artist = ((item["artistName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines))
                .flatMap { $0.isEmpty ? nil : $0 } ?? "Various Artists"
            let rawArt = item["artworkUrl100"] as? String
            let artworkURL = rawArt?.replacingOccurrences(of: "100x100bb", with: "600x600bb")

            let candidate = AlbumCandidate(
                collectionId: collectionId,
                title: cleanAlbumTitle(collectionName),
                artist: artist,
                year: albumYearString,
                artworkURL: artworkURL,
                trackCount: trackCount,
                appleMusicURL: item["collectionViewUrl"] as? String,
                score: score
            )
            if best == nil || candidate.score > best!.score {
                best = candidate
            }
        }
        return best
    }

    private static func cleanAlbumTitle(_ raw: String) -> String {
        let suffixes = [
            " (Original Motion Picture Soundtrack)",
            " (Original Motion Picture Score)",
            " (Original Television Soundtrack)",
            " (Original Series Soundtrack)",
            " (Original Soundtrack)",
            " [Original Motion Picture Soundtrack]"
        ]
        var result = raw
        for suffix in suffixes {
            if let range = result.range(of: suffix, options: [.caseInsensitive, .anchored, .backwards]) {
                result.removeSubrange(range)
                break
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func parseTracks(from data: Data) -> [DetailsSoundtrackTrack] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]] else {
            return []
        }

        var tracks: [DetailsSoundtrackTrack] = []
        for item in results {
            guard (item["wrapperType"] as? String) == "track",
                  let trackName = (item["trackName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !trackName.isEmpty else {
                continue
            }
            let trackId = (item["trackId"] as? Int).map(String.init) ?? "\(tracks.count + 1)-\(trackName)"
            let number = (item["trackNumber"] as? Int) ?? (tracks.count + 1)
            let artist = (item["artistName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let durationText: String? = (item["trackTimeMillis"] as? Int).flatMap { ms in
                guard ms > 0 else { return nil }
                let totalSeconds = ms / 1000
                return String(format: "%d:%02d", totalSeconds / 60, totalSeconds % 60)
            }
            tracks.append(
                DetailsSoundtrackTrack(
                    id: trackId,
                    number: number,
                    title: trackName,
                    artist: artist,
                    durationText: durationText,
                    previewURL: item["previewUrl"] as? String,
                    appleMusicURL: item["trackViewUrl"] as? String
                )
            )
        }
        return tracks.sorted { $0.number < $1.number }
    }
}
