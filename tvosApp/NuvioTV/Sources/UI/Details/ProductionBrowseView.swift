import SwiftUI

/// Full catalog of titles from a production company or network.
struct ProductionBrowseView: View {
    let company: MetaCompany
    let onSelect: (RelatedTitle) -> Void
    let onBack: () -> Void

    @State private var titles: [RelatedTitle] = []
    @State private var networkBrowse: TmdbNetworkBrowseData?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @AppStorage(SettingsKey.amoled) private var amoled = false
    @AppStorage(SettingsKey.bodyColor) private var bodyColor = SettingsBackground.charcoal.rawValue

    var body: some View {
        ZStack {
            Color.nuvioBackground(amoled: amoled, body: bodyColor)
                .ignoresSafeArea()

            CompanyBrowseContent(
                company: company,
                data: networkBrowse,
                providedRails: company.kind == .network ? (networkBrowse?.rails ?? []) : productionRails,
                fallbackTitles: titles,
                isLoading: isLoading,
                errorMessage: errorMessage,
                onSelect: onSelect
            )

        }
        .onExitCommand(perform: onBack)
        .task(id: company.id) {
            await load()
        }
    }

    private var productionRails: [TmdbNetworkBrowseRail] {
        let series = titles.filter { $0.type == "series" }
        let movies = titles.filter { $0.type == "movie" }
        var rails: [TmdbNetworkBrowseRail] = []
        if !series.isEmpty {
            rails.append(TmdbNetworkBrowseRail(id: "series", title: L10n.string("details_series_popular", fallback: "Series • Popular"), items: series))
        }
        if !movies.isEmpty {
            rails.append(TmdbNetworkBrowseRail(id: "movies", title: L10n.string("details_movies_popular", fallback: "Movies • Popular"), items: movies))
        }
        if rails.isEmpty && !titles.isEmpty {
            rails.append(TmdbNetworkBrowseRail(id: "titles", title: L10n.string("details_titles_popular", fallback: "Titles • Popular"), items: titles))
        }
        return rails
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        networkBrowse = nil
        let results: [RelatedTitle]
        if company.kind == .network {
            let browse = await TmdbDetailsService.fetchNetworkBrowse(company: company)
            networkBrowse = browse
            if let browse, !browse.rails.isEmpty {
                results = browse.rails.flatMap(\.items)
            } else {
                results = await TmdbDetailsService.discoverTitles(company: company)
            }
        } else {
            results = await TmdbDetailsService.discoverTitles(company: company)
        }
        titles = results
        isLoading = false
    }
}

/// Company catalog presentation matching the Android TV layout: a cinematic
/// identity hero followed by horizontally scrolling title rails.
private struct CompanyBrowseContent: View {
    let company: MetaCompany
    let data: TmdbNetworkBrowseData?
    let providedRails: [TmdbNetworkBrowseRail]
    let fallbackTitles: [RelatedTitle]
    let isLoading: Bool
    let errorMessage: String?
    let onSelect: (RelatedTitle) -> Void

    @FocusState private var placeholderFocused: Bool
    @State private var scrollOffset: CGFloat = 0
    /// tvOS doesn't scroll the page: Core Animation moves it to the rail focus is in.
    @State private var railTops = TVScrollTops()
    @AppStorage(SettingsKey.amoled) private var amoled = false
    @AppStorage(SettingsKey.bodyColor) private var bodyColor = SettingsBackground.charcoal.rawValue

    private var displayName: String { data?.name ?? company.name }
    private var logoURL: String? { data?.logoURL ?? company.logoURL }
    private var usesWhiteLogo: Bool {
        company.kind == .network && displayName.localizedCaseInsensitiveContains("apple")
    }

    private var rails: [TmdbNetworkBrowseRail] {
        if !providedRails.isEmpty { return providedRails }
        guard !fallbackTitles.isEmpty else { return [] }
        return [TmdbNetworkBrowseRail(
            id: "popular",
            title: company.kind == .network
                ? L10n.string("details_series_popular", fallback: "Series • Popular")
                : L10n.string("details_titles_popular", fallback: "Titles • Popular"),
            items: fallbackTitles
        )]
    }

    private var backdropURL: URL? {
        guard let item = rails.first?.items.first,
              let string = item.backdropURL ?? item.posterURL else { return nil }
        return URL(string: string)
    }

    private var scrollShadowProgress: CGFloat {
        min(max(scrollOffset / CompanyBrowseScrollTracker.shadowDistance, 0), 1)
    }

    var body: some View {
        ZStack(alignment: .top) {
            backdrop

            Color.black
                .opacity(0.78 * scrollShadowProgress)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            ScrollView {
                VStack(alignment: .leading, spacing: 34) {
                    GeometryReader { geometry in
                        Color.clear
                            .preference(
                                key: CompanyBrowseScrollOffsetKey.self,
                                value: geometry.frame(in: .named("company-browse-scroll")).minY
                            )
                    }
                    .frame(height: 0)

                    hero

                    if isLoading {
                        ProgressView()
                            .scaleEffect(1.6)
                            .frame(maxWidth: .infinity, minHeight: 260)
                    } else if let errorMessage {
                        Text(errorMessage)
                            .font(.system(size: 30, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(maxWidth: .infinity, minHeight: 260)
                    } else if rails.isEmpty {
                        Text(L10n.format("details_no_titles_found_for", fallback: "No titles found for %@", displayName))
                            .font(.system(size: 30, weight: .medium))
                            .foregroundColor(.white.opacity(0.7))
                            .frame(maxWidth: .infinity, minHeight: 260)
                    } else {
                        ForEach(rails) { rail in
                            NetworkBrowseRail(
                                rail: rail,
                                movesByCA: true,
                                onFocusRail: {
                                    railTops.move(to: rail.id, margin: TVBrowsePageMove.margin, toTop: rail.id == rails.first?.id)
                                },
                                onSelect: onSelect
                            )
                            .equatable()
                            .modifier(TVScrollTopReader(key: rail.id, tops: railTops, space: "company-browse-content"))
                        }
                    }
                }
                .padding(.bottom, 70)
                .background {
                    TVScrollViewFinder(box: railTops.scrollBox)
                        .frame(width: 1, height: 1)
                        .allowsHitTesting(false)
                    TVScrollLock(locked: true)
                        .frame(width: 1, height: 1)
                        .allowsHitTesting(false)
                }
                .coordinateSpace(name: "company-browse-content")
            }
            .focusSection()
            .coordinateSpace(name: "company-browse-scroll")
            .modifier(CompanyBrowseScrollTracker(offset: $scrollOffset))

            CompanyBrowseScrollTransitionShadow(progress: scrollShadowProgress)

            if isLoading || rails.isEmpty {
                placeholderFocusAnchor
            }
        }
        .ignoresSafeArea(edges: .top)
    }

    private var backdrop: some View {
        let backdropColor = Color.nuvioBackground(amoled: amoled, body: bodyColor)

        return ZStack {
            if let backdropURL {
                AsyncImage(url: backdropURL) { phase in
                    if case .success(let image) = phase {
                        image
                            .resizable()
                            .scaledToFill()
                    }
                }
                // Match TvDetailsBackdrop: the artwork fills the entire
                // screen layer, so its crop starts at the same vertical point
                // instead of being constrained to the hero's shorter frame.
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            } else {
                backdropColor
            }

            GeometryReader { proxy in
                LinearGradient(
                    stops: [
                        .init(color: backdropColor.opacity(0.95), location: 0),
                        .init(color: backdropColor.opacity(0.86), location: 0.25),
                        .init(color: backdropColor.opacity(0.64), location: 0.50),
                        .init(color: backdropColor.opacity(0.34), location: 0.70),
                        .init(color: backdropColor.opacity(0.10), location: 0.88),
                        .init(color: .clear, location: 1)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: proxy.size.width * 0.76)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var hero: some View {
        HStack(alignment: .bottom, spacing: 50) {
            VStack(alignment: .leading, spacing: 12) {
                Text(company.kind == .network
                     ? L10n.string("tmdb_entity_kind_network", fallback: "Network")
                     : L10n.string("details_production", fallback: "Production"))
                    .font(.system(size: 32, weight: .medium))
                    .foregroundColor(.white.opacity(0.72))

                Text(displayName)
                    .font(.system(size: 64, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(2)

                let location = [data?.headquarters, data?.originCountry]
                    .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                    .joined(separator: ", ")
                if !location.isEmpty {
                    Text(location)
                        .font(.system(size: 30, weight: .regular))
                        .foregroundColor(.white.opacity(0.72))
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 20)

            if let logoURL, let url = URL(string: logoURL) {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        if usesWhiteLogo {
                            image
                                .renderingMode(.template)
                                .resizable()
                                .foregroundColor(.white)
                                .scaledToFit()
                        } else {
                            image
                                .resizable()
                                .scaledToFit()
                        }
                    } else {
                        Text(displayName)
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundColor(.white)
                    }
                }
                .frame(width: 520, height: 190)
            }
        }
        .padding(.horizontal, 80)
        .padding(.top, 72)
        .frame(maxWidth: .infinity, minHeight: 390, alignment: .bottom)
    }

    private var placeholderFocusAnchor: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .focusable(true)
            .focused($placeholderFocused)
            .focusEffectDisabledIfAvailable()
            .onAppear {
                DispatchQueue.main.async { placeholderFocused = true }
            }
    }
}

/// How far below the top of the screen a browse page's rail starts once the page moved to it
/// (the first rail: the page at its top, with its heading).
private enum TVBrowsePageMove {
    static let margin: CGFloat = 60
}

private struct CompanyBrowseScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct CompanyBrowseScrollTracker: ViewModifier {
    @Binding var offset: CGFloat

    /// The shadow is full past this far down; scrolling further changes nothing on screen.
    static let shadowDistance: CGFloat = 120

    /// The offset the page keeps: within the shadow's range, in steps of 4 points. Every point
    /// of scrolling used to redraw the whole page, all its rails and cards with it, on every
    /// frame of every scroll.
    static func kept(_ offset: CGFloat) -> CGFloat {
        let clamped = min(max(0, offset), shadowDistance)
        return (clamped / 4).rounded() * 4
    }

    func body(content: Content) -> some View {
        if #available(tvOS 18.0, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { geometry in
                Self.kept(geometry.contentOffset.y)
            } action: { _, newOffset in
                if offset != newOffset { offset = newOffset }
            }
        } else {
            content.onPreferenceChange(CompanyBrowseScrollOffsetKey.self) { minY in
                let kept = Self.kept(-minY)
                if offset != kept { offset = kept }
            }
        }
    }
}

private struct CompanyBrowseScrollTransitionShadow: View {
    let progress: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [
                    .black.opacity(0.34 * progress),
                    .black.opacity(0.12 * progress),
                    .clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 72)

            Spacer(minLength: 0)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct NetworkBrowseRail: View, Equatable {
    let rail: TmdbNetworkBrowseRail
    var externalFocus: FocusState<String?>.Binding? = nil
    /// Names under the posters even with poster labels off (an AniList voice actor's roles).
    var alwaysShowLabels = false
    /// tvOS doesn't scroll the rail: Core Animation moves the focused card under the title.
    var movesByCA = false
    /// Focus came to one of the rail's cards.
    var onFocusRail: (() -> Void)? = nil
    let onSelect: (RelatedTitle) -> Void

    @State private var focusedIndex = 0
    @AppStorage(SettingsKey.smoothFocus) private var smoothFocus = true
    @Environment(\.cardAppearance) private var cardAppearance
    private var cardSizeScale: CGFloat { cardAppearance.sizeScale }

    /// What the rail shows; `onSelect` is left out (closures can't be compared), so the page
    /// redrawing (loading, its scroll shadow) no longer rebuilds every card of every rail.
    static func == (lhs: NetworkBrowseRail, rhs: NetworkBrowseRail) -> Bool {
        lhs.rail == rhs.rail
            && (lhs.externalFocus == nil) == (rhs.externalFocus == nil)
            && lhs.alwaysShowLabels == rhs.alwaysShowLabels
            && lhs.movesByCA == rhs.movesByCA
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(rail.title)
                .font(.system(size: 34, weight: .semibold))
                .foregroundColor(.white.opacity(0.92))
                .padding(.horizontal, 80)

            if movesByCA {
                TVCAStrip(
                    index: focusedIndex,
                    step: TmdbBrowseGridMetrics.scaledWidth(cardSizeScale) + TmdbBrowseGridMetrics.posterGap,
                    animated: smoothFocus
                ) {
                    // Lazy, as below.
                    LazyHStack(alignment: .top, spacing: TmdbBrowseGridMetrics.posterGap) {
                        ForEach(Array(rail.items.enumerated()), id: \.element.id) { index, title in
                            ProductionBrowseCard(
                                title: title,
                                alwaysShowLabels: alwaysShowLabels,
                                externalFocus: externalFocus,
                                onFocus: {
                                    if focusedIndex != index { focusedIndex = index }
                                    onFocusRail?()
                                },
                                onSelect: {
                                    onSelect(title)
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 80)
                    .padding(.vertical, 12)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    // Lazy: an actor's rail can hold well over a hundred titles, and all their cards
                    // were built at once as the page opened (more than a second on an Apple TV 4K).
                    LazyHStack(alignment: .top, spacing: TmdbBrowseGridMetrics.posterGap) {
                        ForEach(rail.items) { title in
                            ProductionBrowseCard(
                                title: title,
                                alwaysShowLabels: alwaysShowLabels,
                                externalFocus: externalFocus,
                                onSelect: {
                                    onSelect(title)
                                }
                            )
                        }
                    }
                    .padding(.horizontal, 80)
                    .padding(.vertical, 12)
                }
                .scrollClipDisabledIfAvailable()
            }
        }
    }
}

/// Movies and series associated with a TMDB actor, director, or creator.
/// Redesigned to match the Apple TV glass Details aesthetic: vibrant blurred backdrop,
/// expanded biography/synopsis on top, frosted metadata pills, interactive Movies/TV
/// filter pills, and a chronological year-by-year filmography.
struct PersonBrowseView: View {
    let person: TmdbPersonMetadata
    let onSelect: (RelatedTitle) -> Void
    let onBack: () -> Void

    private enum CreditFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case movies = "Movies"
        case series = "TV Shows"
        var id: String { rawValue }
    }

    private struct YearSection: Identifiable, Equatable {
        let id: String
        let yearLabel: String
        let items: [RelatedTitle]
    }

    @State private var detail: ScenePersonDetail? = nil
    /// Fallback rails for AniList pages when ScenePersonDetail credits aren't separated by year.
    @State private var aniListRails: [TmdbNetworkBrowseRail] = []
    /// An AniList title's voice actor or character, from AniList instead of TMDB.
    @State private var aniListPage: AniListPeople.Page? = nil
    @State private var isLoading = true
    @State private var selectedFilter: CreditFilter = .all
    @State private var scrollOffset: CGFloat = 0
    /// tvOS doesn't scroll the page: Core Animation moves it smoothly to the section focus is in.
    @State private var railTops = TVScrollTops()
    @State private var lastScrolledSectionKey: String? = nil
    @FocusState private var focusedCardID: String?
    @FocusState private var focusedFilter: CreditFilter?
    @FocusState private var placeholderFocused: Bool
    @AppStorage(SettingsKey.amoled) private var amoled = false
    @AppStorage(SettingsKey.bodyColor) private var bodyColor = SettingsBackground.charcoal.rawValue

    private var displayName: String { detail?.name ?? AniListPeople.name(for: person) ?? person.name }

    private var allCredits: [ScenePersonMediaCredit] {
        guard let detail else { return [] }
        switch selectedFilter {
        case .all:
            return detail.movies + detail.series
        case .movies:
            return detail.movies
        case .series:
            return detail.series
        }
    }

    private var yearSections: [YearSection] {
        if person.hasAniListPage && !aniListRails.isEmpty {
            return aniListRails.map { rail in
                YearSection(id: "anilist-\(rail.id)", yearLabel: rail.title, items: rail.items)
            }
        }
        var grouped: [String: [RelatedTitle]] = [:]
        var seen = Set<String>()
        for credit in allCredits {
            let related = credit.asRelatedTitle
            let dedupeKey = "\(credit.mediaType)|\(credit.tmdbId)"
            guard seen.insert(dedupeKey).inserted else { continue }
            let rawYear = (credit.releaseYear ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let yearKey = rawYear.count >= 4 ? String(rawYear.prefix(4)) : "TBA"
            grouped[yearKey, default: []].append(related)
        }
        let sortedYears = grouped.keys.sorted { lhs, rhs in
            if lhs == "TBA" { return false }
            if rhs == "TBA" { return true }
            return lhs > rhs
        }
        return sortedYears.map { year in
            let items = (grouped[year] ?? []).sorted { ($0.rating ?? 0) > ($1.rating ?? 0) }
            return YearSection(id: "year-\(year)", yearLabel: year, items: items)
        }
    }

    private var careerSpanText: String? {
        guard let detail else { return nil }
        let years = (detail.movies + detail.series)
            .compactMap { $0.releaseYear?.prefix(4) }
            .compactMap { Int($0) }
            .filter { $0 > 1900 && $0 < 2100 }
        guard let minYear = years.min(), let maxYear = years.max() else { return nil }
        return minYear == maxYear ? "\(minYear)" : "\(minYear)–\(maxYear)"
    }

    private var backdropURL: URL? {
        if let aniListBackdrop = aniListPage?.backdropURL { return aniListBackdrop }
        let movieBackdrop = detail?.movies.compactMap(\.backdropURL).first
        let seriesBackdrop = detail?.series.compactMap(\.backdropURL).first
        return movieBackdrop ?? seriesBackdrop ?? detail?.profileURL
    }

    private var scrollProgress: CGFloat {
        min(max(scrollOffset / 120, 0), 1)
    }

    var body: some View {
        ZStack(alignment: .top) {
            backdrop

            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    GeometryReader { geometry in
                        Color.clear
                            .preference(
                                key: CompanyBrowseScrollOffsetKey.self,
                                value: geometry.frame(in: .named("person-browse-scroll")).minY
                            )
                    }
                    .frame(height: 0)
                    .modifier(TVScrollTopReader(key: "person-hero", tops: railTops, space: "person-browse-content"))

                    hero

                    if !isLoading && !person.hasAniListPage && ((detail?.movies.count ?? 0) > 0 || (detail?.series.count ?? 0) > 0) {
                        filterBar
                            .padding(.horizontal, 80)
                            .modifier(TVScrollTopReader(key: "person-filters", tops: railTops, space: "person-browse-content"))
                    }

                    if isLoading {
                        ProgressView()
                            .scaleEffect(1.6)
                            .frame(maxWidth: .infinity, minHeight: 240)
                    } else if yearSections.isEmpty {
                        Text(L10n.format("details_no_titles_found_for_person", fallback: "No movies or series found for %@", displayName))
                            .font(.appFont(size: 26, weight: .medium))
                            .foregroundColor(.white.opacity(0.82))
                            .frame(maxWidth: .infinity, minHeight: 240)
                    } else {
                        ForEach(yearSections) { section in
                            VStack(alignment: .leading, spacing: 14) {
                                HStack(spacing: 12) {
                                    Text(section.yearLabel)
                                        .font(.appFont(size: 28, weight: .bold))
                                        .foregroundColor(.white)
                                        .shadow(color: .black.opacity(0.5), radius: 4, y: 1)

                                    if !person.hasAniListPage {
                                        Text("\(section.items.count)")
                                            .font(.appFont(size: 16, weight: .bold))
                                            .foregroundColor(.white.opacity(0.92))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 4)
                                            .background(Color.black.opacity(0.36), in: Capsule())
                                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.24), lineWidth: 0.75))
                                    }
                                }
                                .padding(.horizontal, 80)

                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(alignment: .top, spacing: 24) {
                                        ForEach(section.items) { item in
                                            ProductionBrowseCard(
                                                title: item,
                                                alwaysShowLabels: true,
                                                externalFocus: $focusedCardID,
                                                onFocus: {
                                                    scrollToSection(section.id)
                                                },
                                                onSelect: { onSelect(item) }
                                            )
                                        }
                                    }
                                    .padding(.horizontal, 80)
                                    .padding(.vertical, 16)
                                }
                                .scrollClipDisabledIfAvailable()
                            }
                            .focusSection()
                            .modifier(TVScrollTopReader(key: section.id, tops: railTops, space: "person-browse-content"))
                        }
                    }
                }
                .padding(.bottom, 96)
                .background {
                    TVScrollViewFinder(box: railTops.scrollBox)
                        .frame(width: 1, height: 1)
                        .allowsHitTesting(false)
                    TVScrollLock(locked: true)
                        .frame(width: 1, height: 1)
                        .allowsHitTesting(false)
                }
                .coordinateSpace(name: "person-browse-content")
            }
            .focusSection()
            .coordinateSpace(name: "person-browse-scroll")
            .modifier(CompanyBrowseScrollTracker(offset: $scrollOffset))

            if isLoading || yearSections.isEmpty {
                placeholderFocusAnchor
            }
        }
        .defaultFocusIfAvailable($focusedCardID, yearSections.first?.items.first?.id)
        .onChange(of: yearSections.first?.items.first?.id) { _, newFirstID in
            if focusedCardID == nil, focusedFilter == nil, let newFirstID {
                focusedCardID = newFirstID
            }
        }
        .ignoresSafeArea(edges: .top)
        .onExitCommand(perform: onBack)
        .task(id: person.id) {
            isLoading = true
            if person.hasAniListPage {
                let page = await AniListPeople.page(for: person)
                aniListPage = page
                detail = page?.detail
                aniListRails = page?.rails ?? []
            } else {
                let provider = TmdbSceneCastProvider()
                detail = await provider.fetchPersonDetail(for: person)
            }
            isLoading = false
            if focusedCardID == nil, let firstID = yearSections.first?.items.first?.id {
                focusedCardID = firstID
            }
        }
    }

    private func scrollToSection(_ key: String) {
        guard lastScrolledSectionKey != key else { return }
        lastScrolledSectionKey = key
        let isTop = key == "person-hero" || key == "person-filters"
        railTops.move(to: key, margin: isTop ? 0 : 120, toTop: key == "person-hero")
    }

    private var filterBar: some View {
        HStack(spacing: 12) {
            ForEach(CreditFilter.allCases) { filter in
                let count: Int = {
                    switch filter {
                    case .all: return (detail?.movies.count ?? 0) + (detail?.series.count ?? 0)
                    case .movies: return detail?.movies.count ?? 0
                    case .series: return detail?.series.count ?? 0
                    }
                }()
                let isSelected = selectedFilter == filter
                let isFocused = focusedFilter == filter
                Button {
                    withAnimation(TVMotion.filterChange) {
                        selectedFilter = filter
                        lastScrolledSectionKey = nil
                    }
                    scrollToSection("person-filters")
                } label: {
                    Text("\(filter.rawValue) (\(count))")
                        .font(.appFont(size: 18, weight: .semibold))
                        .foregroundColor((isSelected || isFocused) ? .black : .white.opacity(0.95))
                        .padding(.horizontal, 20)
                        .frame(height: 42)
                        .background {
                            Capsule()
                                .fill((isSelected || isFocused) ? Color.white.opacity(0.96) : Color.black.opacity(0.32))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.white.opacity((isSelected || isFocused) ? 0.65 : 0.24), lineWidth: 0.75)
                                )
                        }
                        .shadow(color: .black.opacity(isFocused ? 0.30 : 0.14), radius: isFocused ? 14 : 6, y: isFocused ? 6 : 2)
                }
                .buttonStyle(PosterCardButtonStyle())
                .focused($focusedFilter, equals: filter)
                .focusEffectDisabledIfAvailable()
                .scaleEffect(isFocused ? 1.06 : 1.0)
                .animation(TVMotion.focusSpring, value: isFocused)
                .onChange(of: isFocused) { _, focused in
                    if focused { scrollToSection("person-hero") }
                }
            }
            Spacer(minLength: 0)
        }
        .focusSection()
    }

    private var backdrop: some View {
        let backdropColor = Color.nuvioBackground(amoled: amoled, body: bodyColor)

        return ZStack {
            backdropColor
                .ignoresSafeArea()

            if let backdropURL {
                AsyncImage(url: backdropURL) { phase in
                    if case .success(let image) = phase {
                        image
                            .resizable()
                            .scaledToFill()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .blur(radius: 34, opaque: true)
                .clipped()
                .ignoresSafeArea()

                // Soft uniform ambient veil (no dark side walls) keeping text crisp on bright photos.
                Color.black
                    .opacity(0.30 + 0.12 * scrollProgress)
                    .ignoresSafeArea()
            }
        }
        .allowsHitTesting(false)
    }

    private var hero: some View {
        HStack(alignment: .top, spacing: 44) {
            // Round portrait matching the Details Cast look requested by the user.
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 210, height: 210)

                let profileURL = detail?.profileURL ?? AniListPeople.portrait(for: person) ?? person.profileURL.flatMap(URL.init)
                if let profileURL {
                    AsyncImage(url: profileURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                                .frame(width: 210, height: 210)
                                .clipShape(Circle())
                        case .failure, .empty:
                            personFallback
                        @unknown default:
                            personFallback
                        }
                    }
                } else {
                    personFallback
                }
            }
            .overlay(
                Circle()
                    .strokeBorder(Color.white.opacity(0.32), lineWidth: 1.5)
            )
            .shadow(color: .black.opacity(0.32), radius: 22, y: 10)

            VStack(alignment: .leading, spacing: 14) {
                Text(displayName)
                    .font(.appFont(size: 54, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.45), radius: 6, y: 2)
                    .lineLimit(2)

                // Frosted metadata pills
                let pills: [String] = [
                    categoryLabel,
                    aniListPage?.nativeName,
                    detail?.birthInfo,
                    detail?.placeOfBirth,
                    careerSpanText
                ].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }

                if !pills.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(pills.enumerated()), id: \.offset) { _, label in
                                Text(label)
                                    .font(.appFont(size: 16, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.96))
                                    .padding(.horizontal, 14)
                                    .frame(height: 34)
                                    .background(Color.black.opacity(0.32), in: Capsule())
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.24), lineWidth: 0.75))
                            }
                        }
                    }
                }

                // Expanded biography / synopsis card right on top
                if let bio = detail?.biography?.trimmingCharacters(in: .whitespacesAndNewlines), !bio.isEmpty {
                    Text(bio)
                        .font(.appFont(size: 18, weight: .regular))
                        .foregroundColor(.white.opacity(0.96))
                        .lineSpacing(4)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 14)
                        .background {
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color.black.opacity(0.32))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
                                )
                        }
                        .frame(maxWidth: 1_120, alignment: .leading)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 80)
        .padding(.top, 78)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var categoryLabel: String {
        AniListPeople.category(for: person)
            ?? person.displayRole
            ?? L10n.string("details_cast_and_crew", fallback: "Cast & Crew")
    }

    private var personFallback: some View {
        Image(systemName: "person.fill")
            .resizable()
            .scaledToFit()
            .frame(width: 80, height: 80)
            .foregroundColor(.white.opacity(0.45))
    }

    private var placeholderFocusAnchor: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .focusable(true)
            .focused($placeholderFocused)
            .focusEffectDisabledIfAvailable()
            .onAppear {
                DispatchQueue.main.async { placeholderFocused = true }
            }
    }
}

enum TmdbBrowseGridMetrics: ScalablePosterMetrics {
    static let posterWidth: CGFloat = 210
    static let posterHeight: CGFloat = 315
    static let posterGap: CGFloat = 28

    static var columns: [GridItem] {
        [GridItem(
            .adaptive(minimum: posterWidth, maximum: posterWidth),
            spacing: posterGap,
            alignment: .top
        )]
    }
}

struct ProductionBrowseCard: View {
    let title: RelatedTitle
    let alwaysShowLabels: Bool
    var externalFocus: FocusState<String?>.Binding?
    var onFocus: (() -> Void)?
    let onSelect: () -> Void

    @FocusState private var isFocused: Bool
    @AppStorage(SettingsKey.posterLabels) private var posterLabels = false
    @AppStorage(SettingsKey.smoothFocus) private var smoothFocus = true
    @AppStorage(SettingsKey.focusHighlighter) private var focusHighlighter = false
    @AppStorage(SettingsKey.cardCornerRadius) private var cardCornerRadiusSetting = AppCardStyle.defaultCornerRadiusRaw
    @AppStorage(SettingsKey.liquidGlassCards) private var liquidGlassCards = true
    @Environment(\.cardAppearance) private var cardAppearance
    private var cardSizeScale: CGFloat { cardAppearance.sizeScale }

    private var cardCornerRadius: CGFloat {
        AppCardStyle.cornerRadius(for: cardCornerRadiusSetting, fallback: 16)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
    }

    init(
        title: RelatedTitle,
        alwaysShowLabels: Bool = false,
        externalFocus: FocusState<String?>.Binding? = nil,
        onFocus: (() -> Void)? = nil,
        onSelect: @escaping () -> Void
    ) {
        self.title = title
        self.alwaysShowLabels = alwaysShowLabels
        self.externalFocus = externalFocus
        self.onFocus = onFocus
        self.onSelect = onSelect
    }

    var body: some View {
        if let externalFocus {
            cardButton
                .focused(externalFocus, equals: title.id)
        } else {
            cardButton
        }
    }

    private var cardButton: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 12) {
                ZStack {
                    shape
                        .fill(Color.white.opacity(0.08))
                    if let poster = title.posterURL, let url = URL(string: poster) {
                        AsyncImage(url: url) { phase in
                            if case .success(let image) = phase {
                                image
                                    .resizable()
                                    .scaledToFill()
                            }
                        }
                        .frame(width: TmdbBrowseGridMetrics.scaledWidth(cardSizeScale), height: TmdbBrowseGridMetrics.scaledHeight(cardSizeScale))
                        .clipped()
                    } else {
                        Image(systemName: "film")
                            .font(.system(size: 40, weight: .medium))
                            .foregroundColor(.white.opacity(0.4))
                    }
                }
                .frame(width: TmdbBrowseGridMetrics.scaledWidth(cardSizeScale), height: TmdbBrowseGridMetrics.scaledHeight(cardSizeScale))
                .clipShape(shape)
                .modifier(
                    LiquidGlassCardModifier(
                        cornerRadius: cardCornerRadius,
                        isFocused: isFocused,
                        isEnabled: liquidGlassCards,
                        coveredByArtwork: true
                    )
                )
                .overlay(
                    shape.stroke(
                        isFocused && focusHighlighter ? AppFocusOutline.color : .clear,
                        lineWidth: focusHighlighter ? AppFocusOutline.emphasizedWidth : 0
                    )
                )
                .shadow(
                    color: .black.opacity(isFocused ? TVAppHome.focusShadowOpacity : 0.14),
                    radius: isFocused ? TVAppHome.focusShadowRadius : 8,
                    y: isFocused ? TVAppHome.focusShadowY : 4
                )

                if posterLabels || alwaysShowLabels {
                    VStack(alignment: .leading, spacing: 3) {
                        MarqueeText(title.name, size: 19, weight: .semibold,
                                    color: isFocused ? .white : .white.opacity(0.92), isActive: isFocused)
                            .shadow(color: .black.opacity(0.55), radius: 4, y: 1)
                        Text(subtitle)
                            .font(.appFont(size: 15, weight: .medium))
                            .foregroundColor(.white.opacity(isFocused ? 0.88 : 0.72))
                            .shadow(color: .black.opacity(0.45), radius: 4, y: 1)
                            .lineLimit(1)
                    }
                    .frame(width: TmdbBrowseGridMetrics.scaledWidth(cardSizeScale), alignment: .leading)
                }
            }
        }
        .buttonStyle(PosterCardButtonStyle())
        .focused($isFocused)
        .focusEffectDisabledIfAvailable()
        .titleActionsContextMenu(
            meta: title.asMeta,
            onOpenDetails: onSelect
        )
        .scaleEffect(isFocused ? 1.055 : 1)
        .offset(y: isFocused ? TVAppHome.focusLiftY : 0)
        .animation(smoothFocus ? TVMotion.focusSpring : nil, value: isFocused)
        .zIndex(isFocused ? 1 : 0)
        .onChange(of: isFocused) { _, focused in
            if focused { onFocus?() }
        }
    }

    private var subtitle: String {
        if let caption = title.caption { return caption }
        var parts = [title.type == "series" ? "Series" : "Movie"]
        if let year = title.year { parts.append(year) }
        if let rating = title.rating, rating > 0 {
            parts.append(String(format: "★ %.1f", rating))
        }
        return parts.joined(separator: "  ·  ")
    }
}
