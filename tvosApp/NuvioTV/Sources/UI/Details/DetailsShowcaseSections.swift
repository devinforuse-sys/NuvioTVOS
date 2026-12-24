import SwiftUI

/// Frosted translucent glass surface used across the showcase Details sections
/// (`IMG_1400`–`IMG_1404`), using native Liquid Glass on tvOS 26 and ultraThinMaterial earlier.
struct DetailsShowcaseGlassSurface<S: InsettableShape>: ViewModifier {
    var shape: S
    var tintOpacity: Double = 0.24
    var isFocused: Bool = false

    func body(content: Content) -> some View {
        // Use a lightweight frosted translucent surface instead of dozens of simultaneous
        // live `.glassEffect` / `.ultraThinMaterial` blur passes inside a scrolling list,
        // which causes severe GPU frame drops during vertical scrolling on Apple TV.
        content
            .background {
                if isFocused {
                    shape.fill(Color.white.opacity(0.96))
                } else {
                    shape
                        .fill(Color.black.opacity(Swift.max(tintOpacity, 0.30)))
                        .overlay(
                            shape.fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.14), Color.white.opacity(0.04)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        )
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(
                        colors: isFocused
                            ? [Color.white.opacity(0.85), Color.white.opacity(0.45)]
                            : [Color.white.opacity(0.36), Color.white.opacity(0.10), Color.white.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: isFocused ? 1.0 : 0.75
                )
            }
    }
}

private struct DetailsSectionHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.appFont(size: 26, weight: .semibold))
                .foregroundColor(.white.opacity(0.98))
                .shadow(color: .black.opacity(0.55), radius: 6, y: 2)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.appFont(size: 16, weight: .medium))
                    .foregroundColor(.white.opacity(0.84))
                    .shadow(color: .black.opacity(0.50), radius: 4, y: 1)
            }
        }
    }
}

// MARK: - Tagline (`IMG_1399`)

struct TvDetailsTaglineSection: View {
    let tagline: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.string("details_tagline", fallback: "Tagline"))
                .font(.appFont(size: 18, weight: .semibold))
                .foregroundColor(.white.opacity(0.90))
                .shadow(color: .black.opacity(0.55), radius: 4, y: 1)

            Text("\u{201C}\(tagline)\u{201D}")
                .font(.appFont(size: 32, weight: .bold).italic())
                .foregroundColor(.white.opacity(0.98))
                .shadow(color: .black.opacity(0.45), radius: 6, y: 2)
                .lineLimit(2)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.black.opacity(0.24))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.75)
                )
        }
        .frame(maxWidth: 1_100, alignment: .leading)
    }
}

// MARK: - Trailers (`IMG_1400`)

struct TvDetailsTrailersSection: View {
    let videos: [TmdbTrailerVideo]
    let onSelect: (TmdbTrailerVideo) -> Void
    var onBack: (() -> Void)? = nil
    let onFocus: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            DetailsSectionHeader(title: L10n.string("details_trailers", fallback: "Trailers"))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 26) {
                    ForEach(videos) { video in
                        TvDetailsTrailerCard(
                            video: video,
                            onSelect: { onSelect(video) },
                            onFocus: onFocus,
                            onBack: onBack
                        )
                    }
                }
                .padding(.vertical, 16)
            }
            .scrollClipDisabledIfAvailable()
        }
        .focusSection()
        .onExitCommand { onBack?() }
    }
}

private struct TvDetailsTrailerCard: View {
    let video: TmdbTrailerVideo
    let onSelect: () -> Void
    let onFocus: () -> Void
    var onBack: (() -> Void)? = nil

    @FocusState private var isFocused: Bool
    private let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    shape
                        .fill(Color.white.opacity(0.10))

                    AsyncImage(url: URL(string: video.thumbnailURL)) { phase in
                        if case .success(let image) = phase {
                            image
                                .resizable()
                                .scaledToFill()
                        } else {
                            LinearGradient(
                                colors: [Color.white.opacity(0.14), Color.white.opacity(0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        }
                    }
                    .frame(width: 348, height: 196)
                    .clipped()

                    Circle()
                        .fill(Color.clear)
                        .frame(width: 60, height: 60)
                        .modifier(DetailsShowcaseGlassSurface(shape: Circle(), tintOpacity: 0.24, isFocused: isFocused))
                        .overlay {
                            Image(systemName: "play.fill")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(isFocused ? .black : .white)
                                .offset(x: 2)
                        }
                        .shadow(color: .black.opacity(0.30), radius: 10, y: 4)
                }
                .frame(width: 348, height: 196)
                .clipShape(shape)
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: isFocused
                                ? [Color.white.opacity(0.60), Color.white.opacity(0.16), Color.white.opacity(0.36)]
                                : [Color.white.opacity(0.16), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: isFocused ? 1.25 : 0.75
                    )
                }
                .shadow(
                    color: .black.opacity(isFocused ? TVAppHome.focusShadowOpacity : 0.18),
                    radius: isFocused ? TVAppHome.focusShadowRadius : 8,
                    y: isFocused ? TVAppHome.focusShadowY : 4
                )

                Text(video.name)
                    .font(.appFont(size: 19, weight: .semibold))
                    .foregroundColor(isFocused ? .white : .white.opacity(0.95))
                    .shadow(color: .black.opacity(0.55), radius: 5, y: 1)
                    .lineLimit(1)
                    .frame(width: 348, alignment: .leading)

                HStack(spacing: 6) {
                    Image(systemName: "play.rectangle")
                        .font(.system(size: 14, weight: .semibold))
                    Text(video.official ? "Official \(video.type)" : video.type)
                        .font(.appFont(size: 15, weight: .medium))
                }
                .foregroundColor(.white.opacity(isFocused ? 0.90 : 0.78))
                .shadow(color: .black.opacity(0.50), radius: 4, y: 1)
                .lineLimit(1)
            }
            .frame(width: 348, alignment: .leading)
        }
        .buttonStyle(PosterCardButtonStyle())
        .focused($isFocused)
        .focusEffectDisabledIfAvailable()
        .scaleEffect(isFocused ? 1.04 : 1.0)
        .offset(y: isFocused ? -3 : 0)
        .animation(TVMotion.focusSpring, value: isFocused)
        .onChange(of: isFocused) { _, focused in
            if focused { onFocus() }
        }
        .onExitCommand { onBack?() }
    }
}

// MARK: - Ratings & Reviews (`IMG_1400` / `IMG_1401`)

struct TvDetailsRatingsOverviewSection: View {
    let voteAverage: Double?
    let voteCount: Int?
    let externalRatings: [NuvioExternalRating]
    let reviews: [TraktCommentReview]
    var onRateClick: (() -> Void)? = nil
    let onSelectReview: (TraktCommentReview) -> Void
    var onBack: (() -> Void)? = nil
    let onFocus: () -> Void

    private var headlineScore: Double? {
        if let voteAverage, voteAverage > 0 { return voteAverage }
        if let tmdb = externalRatings.first(where: { $0.source.lowercased().contains("tmdb") }), tmdb.value > 0 {
            return tmdb.max == 100 ? tmdb.value / 10.0 : tmdb.value
        }
        if let imdb = externalRatings.first(where: { $0.source.lowercased().contains("imdb") }), imdb.value > 0 {
            return imdb.value
        }
        return nil
    }

    private var barRatings: [(id: String, label: String, valueText: String, fraction: Double)] {
        externalRatings.prefix(5).compactMap { rating in
            guard rating.value > 0 else { return nil }
            let scaleMax = rating.max ?? (rating.value <= 5 ? 5 : (rating.value <= 10 ? 10 : 100))
            guard scaleMax > 0 else { return nil }
            let fraction = Swift.min(Swift.max(rating.value / scaleMax, 0.04), 1.0)
            let label = (rating.name?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
                ?? rating.source.uppercased()
            let valueText: String
            if scaleMax == 100 {
                valueText = "\(Int(rating.value.rounded()))%"
            } else if rating.value.truncatingRemainder(dividingBy: 1) == 0 {
                valueText = "\(Int(rating.value))/\(Int(scaleMax))"
            } else {
                valueText = String(format: "%.1f", rating.value)
            }
            return (id: rating.id, label: label, valueText: valueText, fraction: fraction)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            DetailsSectionHeader(title: L10n.string("details_ratings_and_reviews", fallback: "Ratings & Reviews"))

            HStack(alignment: .center, spacing: 56) {
                VStack(alignment: .leading, spacing: 10) {
                    if let headlineScore {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(String(format: "%.1f", headlineScore))
                                .font(.system(size: 62, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                            Text("/10")
                                .font(.system(size: 30, weight: .regular, design: .rounded))
                                .foregroundColor(.white.opacity(0.60))
                        }
                    }

                    if let voteCount, voteCount > 0 {
                        Text("\(voteCount.formatted()) ratings · TMDB")
                            .font(.appFont(size: 17, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                    }

                    if let onRateClick {
                        TvDetailsRateItPillButton(action: onRateClick, onFocus: onFocus, onBack: onBack)
                            .padding(.top, 4)
                    }
                }
                .frame(minWidth: 220, alignment: .leading)

                if !barRatings.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(barRatings, id: \.id) { bar in
                            HStack(spacing: 14) {
                                Text(bar.label)
                                    .font(.appFont(size: 16, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.82))
                                    .frame(width: 132, alignment: .leading)
                                    .lineLimit(1)

                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule()
                                            .fill(Color.white.opacity(0.18))
                                        Capsule()
                                            .fill(Color.white.opacity(0.92))
                                            .frame(width: Swift.max(10, geo.size.width * bar.fraction))
                                    }
                                }
                                .frame(width: 300, height: 10)

                                Text(bar.valueText)
                                    .font(.appFont(size: 16, weight: .bold))
                                    .foregroundColor(.white.opacity(0.92))
                                    .frame(width: 68, alignment: .trailing)
                            }
                        }
                    }
                }

                Spacer(minLength: 0)
            }

            if !reviews.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 22) {
                        ForEach(reviews) { review in
                            TvDetailsShowcaseReviewCard(
                                review: review,
                                onSelect: { onSelectReview(review) },
                                onFocus: onFocus,
                                onBack: onBack
                            )
                        }
                    }
                    .padding(.vertical, 16)
                }
                .scrollClipDisabledIfAvailable()
            }
        }
        .focusSection()
        .onExitCommand { onBack?() }
    }
}

private struct TvDetailsRateItPillButton: View {
    let action: () -> Void
    let onFocus: () -> Void
    var onBack: (() -> Void)? = nil
    @FocusState private var isFocused: Bool

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "star")
                    .font(.system(size: 17, weight: .semibold))
                Text(L10n.string("details_rate_it", fallback: "Rate It"))
                    .font(.appFont(size: 18, weight: .semibold))
            }
            .foregroundColor(isFocused ? .black : .white)
            .padding(.horizontal, 20)
            .frame(height: 44)
            .modifier(DetailsShowcaseGlassSurface(shape: Capsule(), tintOpacity: 0.18, isFocused: isFocused))
            .shadow(color: .black.opacity(isFocused ? 0.30 : 0.14), radius: isFocused ? 14 : 6, y: isFocused ? 6 : 2)
        }
        .buttonStyle(PosterCardButtonStyle())
        .focused($isFocused)
        .focusEffectDisabledIfAvailable()
        .scaleEffect(isFocused ? 1.06 : 1.0)
        .animation(TVMotion.focusSpring, value: isFocused)
        .onChange(of: isFocused) { _, focused in
            if focused { onFocus() }
        }
        .onExitCommand { onBack?() }
    }
}

private struct TvDetailsShowcaseReviewCard: View {
    let review: TraktCommentReview
    let onSelect: () -> Void
    let onFocus: () -> Void
    var onBack: (() -> Void)? = nil

    @FocusState private var isFocused: Bool
    private let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 14) {
                Text(review.spoiler
                     ? L10n.string("details_spoiler_notice", fallback: "Spoiler — select to read")
                     : (review.summary ?? review.comment))
                    .font(.appFont(size: 19, weight: .regular))
                    .foregroundColor(isFocused ? .black.opacity(0.90) : .white.opacity(review.spoiler ? 0.55 : 0.90))
                    .lineSpacing(4)
                    .lineLimit(4)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .topLeading)

                Spacer(minLength: 0)

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(review.author)
                            .font(.appFont(size: 17, weight: .semibold))
                            .foregroundColor(isFocused ? .black : .white)
                            .lineLimit(1)
                        Text(review.tag ?? "Trakt")
                            .font(.appFont(size: 14, weight: .medium))
                            .foregroundColor(isFocused ? .black.opacity(0.62) : .white.opacity(0.66))
                    }

                    Spacer(minLength: 8)

                    if let score = review.scoreText {
                        HStack(spacing: 5) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 14, weight: .bold))
                            Text(score)
                                .font(.appFont(size: 17, weight: .bold))
                        }
                        .foregroundColor(isFocused ? .black : .white.opacity(0.94))
                    }
                }
            }
            .padding(22)
            .frame(width: 396, height: 212, alignment: .topLeading)
            .modifier(DetailsShowcaseGlassSurface(shape: shape, tintOpacity: 0.14, isFocused: isFocused))
            .shadow(
                color: .black.opacity(isFocused ? 0.36 : 0.16),
                radius: isFocused ? 18 : 8,
                y: isFocused ? 10 : 4
            )
        }
        .buttonStyle(PosterCardButtonStyle())
        .focused($isFocused)
        .focusEffectDisabledIfAvailable()
        .scaleEffect(isFocused ? 1.04 : 1.0)
        .offset(y: isFocused ? -3 : 0)
        .animation(TVMotion.focusSpring, value: isFocused)
        .onChange(of: isFocused) { _, focused in
            if focused { onFocus() }
        }
        .onExitCommand { onBack?() }
    }
}

// MARK: - Themes (`IMG_1401`)

struct TvDetailsThemesSection: View {
    let keywords: [String]
    var maxWidth: CGFloat? = nil
    var onBack: (() -> Void)? = nil
    let onFocus: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            DetailsSectionHeader(title: L10n.string("details_themes", fallback: "Themes"))

            TvFlowTagLayout(horizontalSpacing: 12, verticalSpacing: 12) {
                ForEach(keywords, id: \.self) { keyword in
                    TvDetailsThemePill(label: keyword, onFocus: onFocus, onBack: onBack)
                }
            }
            .frame(maxWidth: maxWidth ?? 1_560, alignment: .leading)
        }
        .focusSection()
        .onExitCommand { onBack?() }
    }
}

private struct TvDetailsThemePill: View {
    let label: String
    let onFocus: () -> Void
    var onBack: (() -> Void)? = nil
    @FocusState private var isFocused: Bool

    var body: some View {
        Button {} label: {
            Text(label)
                .font(.appFont(size: 18, weight: .semibold))
                .foregroundColor(isFocused ? .black : .white.opacity(0.95))
                .lineLimit(1)
                .padding(.horizontal, 18)
                .frame(height: 44)
                .modifier(DetailsShowcaseGlassSurface(shape: Capsule(), tintOpacity: 0.16, isFocused: isFocused))
                .shadow(
                    color: .black.opacity(isFocused ? 0.30 : 0.12),
                    radius: isFocused ? 14 : 6,
                    y: isFocused ? 6 : 2
                )
        }
        .buttonStyle(PosterCardButtonStyle())
        .focused($isFocused)
        .focusEffectDisabledIfAvailable()
        .scaleEffect(isFocused ? 1.06 : 1.0)
        .animation(TVMotion.focusSpring, value: isFocused)
        .onChange(of: isFocused) { _, focused in
            if focused { onFocus() }
        }
        .onExitCommand { onBack?() }
    }
}

private struct TvFlowTagLayout: Layout {
    var horizontalSpacing: CGFloat = 12
    var verticalSpacing: CGFloat = 12

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                y += rowHeight + verticalSpacing
                x = 0
                rowHeight = 0
            }
            x += size.width + horizontalSpacing
            usedWidth = Swift.max(usedWidth, x - horizontalSpacing)
            rowHeight = Swift.max(rowHeight, size.height)
        }
        return CGSize(width: usedWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += rowHeight + verticalSpacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + horizontalSpacing
            rowHeight = Swift.max(rowHeight, size.height)
        }
    }
}

// MARK: - Box Office (`IMG_1402`)

struct TvDetailsBoxOfficeSection: View {
    let budget: Int64?
    let revenue: Int64?

    private var ratio: Double? {
        guard let budget, let revenue, budget > 0, revenue > 0 else { return nil }
        return Double(revenue) / Double(budget)
    }

    private var statusBadge: (label: String, color: Color)? {
        guard let ratio else { return nil }
        if ratio >= 2.5 {
            return ("Box office hit", Color(red: 0.24, green: 0.80, blue: 0.44))
        } else if ratio >= 1.5 {
            return ("Profitable", Color(red: 0.28, green: 0.72, blue: 0.94))
        } else if ratio >= 0.9 {
            return ("Near break-even", Color(red: 0.95, green: 0.68, blue: 0.22))
        } else {
            return ("Below budget", Color(red: 0.92, green: 0.36, blue: 0.34))
        }
    }

    private var maxValue: Double {
        Double(Swift.max(budget ?? 0, revenue ?? 0, 1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            DetailsSectionHeader(title: L10n.string("details_box_office", fallback: "Box Office"))

            VStack(alignment: .leading, spacing: 18) {
                if let ratio, let statusBadge {
                    HStack(alignment: .center, spacing: 14) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(String(format: "%.1fx", ratio))
                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                .foregroundColor(Color(red: 1.0, green: 0.78, blue: 0.38))
                            Text("its budget")
                                .font(.appFont(size: 18, weight: .medium))
                                .foregroundColor(.white.opacity(0.78))
                        }

                        Spacer(minLength: 8)

                        Text(statusBadge.label)
                            .font(.appFont(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(statusBadge.color.opacity(0.72), in: Capsule())
                    }
                }

                if let revenue, revenue > 0 {
                    barRow(
                        label: "Box Office",
                        valueText: Self.formatCurrency(revenue),
                        fraction: Double(revenue) / maxValue,
                        color: Color(red: 0.95, green: 0.68, blue: 0.22)
                    )
                }

                if let budget, budget > 0 {
                    barRow(
                        label: "Budget",
                        valueText: Self.formatCurrency(budget),
                        fraction: Double(budget) / maxValue,
                        color: Color.white.opacity(0.85)
                    )
                }
            }
            .padding(26)
            .frame(width: 470, alignment: .leading)
            .modifier(DetailsShowcaseGlassSurface(shape: RoundedRectangle(cornerRadius: 22, style: .continuous), tintOpacity: 0.14))
            .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
        }
    }

    private func barRow(label: String, valueText: String, fraction: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label)
                    .font(.appFont(size: 17, weight: .semibold))
                    .foregroundColor(.white.opacity(0.92))
                Spacer()
                Text(valueText)
                    .font(.appFont(size: 17, weight: .bold))
                    .foregroundColor(.white)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.18))
                    Capsule()
                        .fill(color)
                        .frame(width: Swift.max(10, geo.size.width * Swift.min(Swift.max(fraction, 0), 1)))
                }
            }
            .frame(height: 10)
        }
    }

    private static func formatCurrency(_ amount: Int64) -> String {
        let value = Double(amount)
        if value >= 1_000_000_000 {
            return String(format: "$%.2fB", value / 1_000_000_000)
        } else if value >= 1_000_000 {
            let millions = value / 1_000_000
            return millions >= 100 || millions.truncatingRemainder(dividingBy: 1) < 0.05
                ? String(format: "$%.0fM", millions)
                : String(format: "$%.1fM", millions)
        } else if value >= 1_000 {
            return String(format: "$%.0fK", value / 1_000)
        }
        return "$\(amount)"
    }
}

// MARK: - About (`IMG_1402` / `IMG_1403`)

struct TvDetailsAboutSection: View {
    let rows: [(label: String, value: String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DetailsSectionHeader(title: L10n.string("details_about", fallback: "About"))

            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                    HStack(alignment: .firstTextBaseline) {
                        Text(row.label)
                            .font(.appFont(size: 19, weight: .semibold))
                            .foregroundColor(.white.opacity(0.92))
                        Spacer(minLength: 32)
                        Text(row.value)
                            .font(.appFont(size: 19, weight: .regular))
                            .foregroundColor(.white.opacity(0.84))
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, 16)

                    if index < rows.count - 1 {
                        Rectangle()
                            .fill(Color.white.opacity(0.16))
                            .frame(height: 1)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .modifier(DetailsShowcaseGlassSurface(shape: RoundedRectangle(cornerRadius: 20, style: .continuous), tintOpacity: 0.24))
            .shadow(color: .black.opacity(0.18), radius: 12, y: 5)
        }
    }
}

// MARK: - Soundtrack (`IMG_1403` / `IMG_1404`)

struct TvDetailsSoundtrackSection: View {
    let soundtrack: DetailsSoundtrack
    var onBack: (() -> Void)? = nil
    let onFocus: () -> Void

    private var trackColumns: [[DetailsSoundtrackTrack]] {
        stride(from: 0, to: soundtrack.tracks.count, by: 3).map { start in
            Array(soundtrack.tracks[start..<Swift.min(start + 3, soundtrack.tracks.count)])
        }
    }

    private var subtitleText: String {
        let parts = [
            soundtrack.artist,
            soundtrack.year,
            "\(soundtrack.trackCount) songs"
        ].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            DetailsSectionHeader(title: L10n.string("details_soundtrack", fallback: "Soundtrack"))

            HStack(spacing: 18) {
                if let artURL = soundtrack.artworkURL, let url = URL(string: artURL) {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase {
                            image
                                .resizable()
                                .scaledToFill()
                        } else {
                            Color.white.opacity(0.14)
                        }
                    }
                    .frame(width: 88, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.28), radius: 10, y: 4)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(soundtrack.title)
                        .font(.appFont(size: 24, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.55), radius: 5, y: 2)
                        .lineLimit(1)
                    Text(subtitleText)
                        .font(.appFont(size: 17, weight: .medium))
                        .foregroundColor(.white.opacity(0.84))
                        .shadow(color: .black.opacity(0.45), radius: 4, y: 1)
                        .lineLimit(1)
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 18) {
                    ForEach(Array(trackColumns.enumerated()), id: \.offset) { _, column in
                        VStack(spacing: 10) {
                            ForEach(column) { track in
                                TvDetailsTrackRow(
                                    track: track,
                                    albumAppleMusicURL: soundtrack.appleMusicURL,
                                    onFocus: onFocus,
                                    onBack: onBack
                                )
                            }
                        }
                        .frame(width: 400)
                    }
                }
                .padding(.vertical, 12)
            }
            .scrollClipDisabledIfAvailable()

            Text("Select a track to open in Apple Music · Hold for Spotify")
                .font(.appFont(size: 15, weight: .medium))
                .foregroundColor(.white.opacity(0.76))
                .shadow(color: .black.opacity(0.45), radius: 4, y: 1)
        }
        .focusSection()
        .onExitCommand { onBack?() }
    }
}

private struct TvDetailsTrackRow: View {
    let track: DetailsSoundtrackTrack
    var albumAppleMusicURL: String? = nil
    let onFocus: () -> Void
    var onBack: (() -> Void)? = nil
    @FocusState private var isFocused: Bool
    private let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

    private func openInAppleMusic() {
        #if os(tvOS) || os(iOS)
        let target = track.resolvedAppleMusicURL
            ?? albumAppleMusicURL.flatMap { URL(string: $0) }
        guard let target else {
            openInSpotify()
            return
        }
        UIApplication.shared.open(target, options: [:]) { success in
            if !success {
                openInSpotify()
            }
        }
        #endif
    }

    private func openInSpotify() {
        #if os(tvOS) || os(iOS)
        if let appURL = track.spotifyAppURL {
            UIApplication.shared.open(appURL, options: [:]) { success in
                if !success, let webURL = track.spotifySearchURL {
                    UIApplication.shared.open(webURL, options: [:], completionHandler: nil)
                }
            }
        } else if let webURL = track.spotifySearchURL {
            UIApplication.shared.open(webURL, options: [:], completionHandler: nil)
        }
        #endif
    }

    var body: some View {
        Button(action: openInAppleMusic) {
            HStack(spacing: 14) {
                Text("\(track.number)")
                    .font(.appFont(size: 17, weight: .semibold))
                    .foregroundColor(isFocused ? .black.opacity(0.60) : .white.opacity(0.72))
                    .frame(width: 28, alignment: .center)

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.appFont(size: 19, weight: .semibold))
                        .foregroundColor(isFocused ? .black : .white)
                        .lineLimit(1)
                    Text([track.artist, track.durationText].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.appFont(size: 15, weight: .medium))
                        .foregroundColor(isFocused ? .black.opacity(0.64) : .white.opacity(0.78))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(isFocused ? .black.opacity(0.55) : .white.opacity(0.55))
            }
            .padding(.horizontal, 16)
            .frame(width: 400, height: 68, alignment: .leading)
            .modifier(DetailsShowcaseGlassSurface(shape: shape, tintOpacity: 0.24, isFocused: isFocused))
        }
        .buttonStyle(PosterCardButtonStyle())
        .focused($isFocused)
        .focusEffectDisabledIfAvailable()
        .scaleEffect(isFocused ? 1.03 : 1.0)
        .animation(TVMotion.focusSpring, value: isFocused)
        .contextMenu {
            Button(action: openInAppleMusic) {
                Label("Open in Apple Music", systemImage: "music.note")
            }
            Button(action: openInSpotify) {
                Label("Search in Spotify", systemImage: "magnifyingglass")
            }
        }
        .onChange(of: isFocused) { _, focused in
            if focused { onFocus() }
        }
        .onExitCommand { onBack?() }
    }
}

// MARK: - Where to Watch (`IMG_1403` / `IMG_1404`)

struct TvDetailsWhereToWatchSection: View {
    let providers: [TmdbWatchProvider]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DetailsSectionHeader(
                title: L10n.string("details_where_to_watch", fallback: "Where to Watch?"),
                subtitle: "Provided by JustWatch via TMDB"
            )

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 22) {
                    ForEach(providers) { provider in
                        VStack(spacing: 8) {
                            Group {
                                if let logo = provider.logoURL, let url = URL(string: logo) {
                                    AsyncImage(url: url) { phase in
                                        if case .success(let image) = phase {
                                            image
                                                .resizable()
                                                .scaledToFill()
                                        } else {
                                            Color.white.opacity(0.14)
                                        }
                                    }
                                } else {
                                    ZStack {
                                        Color.white.opacity(0.16)
                                        Text(String(provider.name.prefix(2)).uppercased())
                                            .font(.appFont(size: 20, weight: .bold))
                                            .foregroundColor(.white)
                                    }
                                }
                            }
                            .frame(width: 68, height: 68)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .shadow(color: .black.opacity(0.22), radius: 8, y: 3)

                            VStack(spacing: 2) {
                                Text(provider.name)
                                    .font(.appFont(size: 14, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.92))
                                    .lineLimit(1)
                                Text(provider.kind)
                                    .font(.appFont(size: 13, weight: .medium))
                                    .foregroundColor(.white.opacity(0.66))
                            }
                            .frame(width: 78)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .scrollClipDisabledIfAvailable()
        }
    }
}

// MARK: - Sources / Find Direct Links (`IMG_1404`)

struct TvDetailsDirectLinksSection: View {
    let action: () -> Void
    var onBack: (() -> Void)? = nil
    let onFocus: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            DetailsSectionHeader(title: L10n.string("details_sources", fallback: "Sources"))

            Button(action: action) {
                HStack(spacing: 10) {
                    Image(systemName: "link")
                        .font(.system(size: 18, weight: .semibold))
                    Text(L10n.string("details_find_direct_links", fallback: "Find Direct Links"))
                        .font(.appFont(size: 19, weight: .semibold))
                }
                .foregroundColor(isFocused ? .black : .white)
                .padding(.horizontal, 24)
                .frame(height: 50)
                .modifier(DetailsShowcaseGlassSurface(shape: Capsule(), tintOpacity: 0.16, isFocused: isFocused))
                .shadow(color: .black.opacity(isFocused ? 0.34 : 0.16), radius: isFocused ? 16 : 8, y: isFocused ? 8 : 3)
            }
            .buttonStyle(PosterCardButtonStyle())
            .focused($isFocused)
            .focusEffectDisabledIfAvailable()
            .scaleEffect(isFocused ? 1.05 : 1.0)
            .animation(TVMotion.focusSpring, value: isFocused)
            .onChange(of: isFocused) { _, focused in
                if focused { onFocus() }
            }
            .onExitCommand { onBack?() }
        }
        .focusSection()
        .onExitCommand { onBack?() }
    }
}
