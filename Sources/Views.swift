import SwiftUI
import UIKit

// MARK: - App

@main
struct TruyenDemApp: App {
    @StateObject private var store = Store()

    init() {
        let seg = UISegmentedControl.appearance()
        seg.selectedSegmentTintColor = UIColor(Theme.lamp)
        seg.setTitleTextAttributes([.foregroundColor: UIColor.black], for: .selected)
        seg.setTitleTextAttributes([.foregroundColor: UIColor(Theme.paper)], for: .normal)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .tint(Theme.lamp)
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            HomeView().tabItem { Label("Khám phá", systemImage: "moon.stars") }
            SearchView().tabItem { Label("Tìm truyện", systemImage: "magnifyingglass") }
            LibraryView().tabItem { Label("Thư viện", systemImage: "books.vertical") }
            SettingsView().tabItem { Label("Cài đặt", systemImage: "slider.horizontal.3") }
        }
    }
}

// MARK: - Thành phần dùng chung

struct RemoteImage: View {
    let url: URL?
    @State private var image: UIImage?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Theme.panel
                if let img = image {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .task(id: url) {
            guard let u = url else { return }
            image = await ImageStore.shared.image(u)
        }
    }
}

struct MangaCard: View {
    let manga: MDManga

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.clear
                .aspectRatio(2.0 / 3.0, contentMode: .fit)
                .overlay(RemoteImage(url: manga.cover(256)))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(manga.displayTitle)
                .font(.footnote.weight(.semibold))
                .foregroundColor(Theme.paper)
                .lineLimit(2, reservesSpace: true)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ScreenTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.display(34))
            .foregroundColor(Theme.paper)
    }
}

struct ErrorBox: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundColor(Theme.mist)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(20)
    }
}

// MARK: - Khám phá

final class HomeVM: ObservableObject {
    @Published var hero: MDManga?
    @Published var latest: [MDManga] = []
    @Published var popular: [MDManga] = []
    @Published var newest: [MDManga] = []
    @Published var failed = false
    private var loadedKey = ""

    @MainActor func load(key: String, force: Bool = false) async {
        if !force && key == loadedKey { return }
        failed = false
        do {
            async let a = MD.mangaList(sort: "latestUploadedChapter", limit: 20)
            async let b = MD.mangaList(sort: "followedCount", limit: 20)
            async let c = MD.mangaList(sort: "createdAt", limit: 20)
            let (x, y, z) = try await (a, b, c)
            latest = x
            popular = y
            newest = z
            hero = y.prefix(8).randomElement()
            loadedKey = key
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }
}

struct HomeView: View {
    @StateObject private var vm = HomeVM()
    @AppStorage("lang") private var lang = "vi"
    @AppStorage("adult") private var adult = false

    private var key: String { "\(lang)-\(adult)" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    ScreenTitle(text: "Truyện Đêm").padding(.horizontal, 20)
                    if let hero = vm.hero { HeroCard(manga: hero) }
                    if vm.failed && vm.latest.isEmpty {
                        ErrorBox(text: "Không tải được dữ liệu. Kiểm tra mạng rồi kéo xuống để thử lại.")
                    }
                    Shelf(title: "Mới cập nhật", items: vm.latest)
                    Shelf(title: "Được theo dõi nhiều", items: vm.popular)
                    Shelf(title: "Vừa thêm", items: vm.newest)
                }
                .padding(.vertical, 12)
                .padding(.bottom, 24)
            }
            .background(Theme.ink.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await vm.load(key: key, force: true) }
            .navigationDestination(for: MDManga.self) { DetailView(manga: $0) }
        }
        .task(id: key) { await vm.load(key: key) }
    }
}

struct HeroCard: View {
    let manga: MDManga

    var body: some View {
        NavigationLink(value: manga) {
            ZStack(alignment: .bottomLeading) {
                RemoteImage(url: manga.cover(512))
                LinearGradient(colors: [Color.clear, Theme.ink.opacity(0.95)],
                               startPoint: UnitPoint(x: 0.5, y: 0.4),
                               endPoint: .bottom)
                VStack(alignment: .leading, spacing: 8) {
                    Text(manga.displayTitle)
                        .font(.display(26))
                        .foregroundColor(Theme.paper)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(manga.genreNames.prefix(3).joined(separator: ", "))
                        .font(.footnote)
                        .foregroundColor(Theme.mist)
                }
                .padding(20)
            }
            .frame(height: 430)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.horizontal, 20)
        }
        .buttonStyle(.plain)
    }
}

struct Shelf: View {
    let title: String
    let items: [MDManga]

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text(title)
                    .font(.display(22))
                    .foregroundColor(Theme.paper)
                    .padding(.horizontal, 20)
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 14) {
                        ForEach(items) { m in
                            NavigationLink(value: m) {
                                MangaCard(manga: m).frame(width: 128)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
    }
}

// MARK: - Tìm truyện

final class SearchVM: ObservableObject {
    @Published var results: [MDManga] = []
    @Published var genres: [MDManga.Tag] = []
    @Published var loading = true
    @Published var failed = false
    private var done = false
    private var offset = 0
    private var query = ""
    private var tag: String?
    private var ticket = 0
    private var loadedKey = ""

    @MainActor func start(key: String) async {
        if key == loadedKey { return }
        if genres.isEmpty, let g = try? await MD.genres() { genres = g }
        await run(query: query, tag: tag)
        if !results.isEmpty { loadedKey = key }
    }

    @MainActor func run(query: String, tag: String?) async {
        ticket += 1
        self.query = query
        self.tag = tag
        offset = 0
        done = false
        failed = false
        results = []
        loading = true
        await fetchPage(ticket)
    }

    @MainActor func more() async {
        guard !loading, !done else { return }
        loading = true
        await fetchPage(ticket)
    }

    @MainActor private func fetchPage(_ t: Int) async {
        do {
            let sort = query.isEmpty ? "followedCount" : "relevance"
            let items = try await MD.mangaList(sort: sort, title: query, tag: tag,
                                               offset: offset, limit: 24)
            guard t == ticket else { return }
            let have = Set(results.map { $0.id })
            results += items.filter { !have.contains($0.id) }
            offset += items.count
            if items.count < 24 { done = true }
        } catch {
            if t == ticket && !Task.isCancelled {
                failed = true
                done = true
            }
        }
        if t == ticket { loading = false }
    }
}

struct SearchView: View {
    @StateObject private var vm = SearchVM()
    @State private var query = ""
    @State private var tag: String? = nil
    @AppStorage("lang") private var lang = "vi"
    @AppStorage("adult") private var adult = false

    private let cols = Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3)
    private var key: String { "\(lang)-\(adult)" }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenTitle(text: "Tìm truyện")
                    searchField
                    genreRow
                    LazyVGrid(columns: cols, spacing: 18) {
                        ForEach(vm.results) { m in
                            NavigationLink(value: m) { MangaCard(manga: m) }
                                .buttonStyle(.plain)
                                .onAppear {
                                    if m.id == vm.results.last?.id {
                                        Task { await vm.more() }
                                    }
                                }
                        }
                    }
                    if vm.loading {
                        ProgressView().frame(maxWidth: .infinity).padding(.vertical, 20)
                    }
                    if vm.failed {
                        ErrorBox(text: "Không tải được. Kiểm tra mạng rồi thử lại.")
                    }
                    if !vm.loading && !vm.failed && vm.results.isEmpty {
                        ErrorBox(text: "Không tìm thấy truyện nào.")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.ink.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: MDManga.self) { DetailView(manga: $0) }
        }
        .task(id: key) { await vm.start(key: key) }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundColor(Theme.mist)
            TextField("", text: $query,
                      prompt: Text("Tên truyện hoặc tác giả").foregroundColor(Theme.mist))
                .submitLabel(.search)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundColor(Theme.paper)
                .onSubmit { Task { await vm.run(query: query, tag: tag) } }
            if !query.isEmpty {
                Button {
                    query = ""
                    Task { await vm.run(query: "", tag: tag) }
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(Theme.mist)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var genreRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(vm.genres) { g in
                    let on = (tag == g.id)
                    Button {
                        tag = on ? nil : g.id
                        Task { await vm.run(query: query, tag: tag) }
                    } label: {
                        Text(genreVi(g.attributes.name["en"] ?? ""))
                            .font(.footnote.weight(.medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(on ? Theme.lamp : Theme.panel))
                            .foregroundColor(on ? Color.black : Theme.paper)
                    }
                }
            }
            .padding(.horizontal, 20)
        }
        .padding(.horizontal, -20)
    }
}

// MARK: - Chi tiết truyện

struct DetailView: View {
    let manga: MDManga
    @EnvironmentObject private var store: Store
    @State private var chapters: [MDChapter] = []
    @State private var loading = true
    @State private var failed = false
    @State private var group: String? = nil
    @State private var expand = false
    @State private var target: ReadTarget? = nil

    struct ReadTarget: Identifiable {
        let id = UUID()
        let list: [MDChapter]
        let index: Int
    }

    private var shown: [MDChapter] {
        var base = chapters
        if let g = group { base = chapters.filter { $0.groupName == g } }
        var seen = Set<String>()
        var out: [MDChapter] = []
        for c in base {
            if seen.insert(c.key).inserted { out.append(c) }
        }
        return out.sorted { $0.number > $1.number }
    }

    private var groups: [String] {
        Array(Set(chapters.map { $0.groupName })).sorted()
    }

    private var primaryTitle: String {
        if loading { return "Đang tải chương..." }
        if shown.isEmpty { return "Chưa có chương" }
        if let e = store.lastRead(manga.id) { return "Đọc tiếp \(e.chapterName)" }
        return "Bắt đầu đọc"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                actions
                tagRow
                about
                chapterSection
            }
            .padding(.bottom, 40)
        }
        .background(Theme.ink.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadChapters() }
        .fullScreenCover(item: $target) { t in
            ReaderView(manga: manga, chapters: t.list, start: t.index)
                .environmentObject(store)
        }
    }

    private var header: some View {
        HStack(alignment: .bottom, spacing: 16) {
            Color.clear
                .frame(width: 124, height: 186)
                .overlay(RemoteImage(url: manga.cover(512)))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .shadow(color: Color.black.opacity(0.5), radius: 16, y: 8)
            VStack(alignment: .leading, spacing: 8) {
                Text(manga.displayTitle)
                    .font(.display(24))
                    .foregroundColor(Theme.paper)
                    .lineLimit(4)
                if let alt = manga.altTitle {
                    Text(alt).font(.footnote).foregroundColor(Theme.mist).lineLimit(2)
                }
                Text(manga.authors).font(.subheadline).foregroundColor(Theme.mist).lineLimit(2)
                HStack(spacing: 6) {
                    Circle().fill(manga.statusColor).frame(width: 7, height: 7)
                    Text(manga.statusText).font(.footnote).foregroundColor(Theme.paper)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(alignment: .top) { backdrop }
    }

    private var backdrop: some View {
        ZStack {
            RemoteImage(url: manga.cover(512))
                .blur(radius: 34)
                .opacity(0.5)
                .scaleEffect(1.3)
            LinearGradient(colors: [Theme.ink.opacity(0.1), Theme.ink],
                           startPoint: .top, endPoint: .bottom)
        }
        .clipped()
        .ignoresSafeArea(edges: .top)
    }

    private var actions: some View {
        HStack(spacing: 12) {
            Button { openPrimary() } label: {
                Text(primaryTitle)
                    .font(.headline)
                    .foregroundColor(Color.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Capsule().fill(Theme.lamp))
            }
            .disabled(shown.isEmpty)
            .opacity(shown.isEmpty ? 0.45 : 1)

            Button { store.toggleFav(manga) } label: {
                Image(systemName: store.isFav(manga.id) ? "heart.fill" : "heart")
                    .font(.title3)
                    .foregroundColor(store.isFav(manga.id) ? Theme.lamp : Theme.paper)
                    .frame(width: 50, height: 50)
                    .background(Circle().fill(Theme.panel))
            }
        }
        .padding(.horizontal, 20)
    }

    private var tagRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(manga.genreNames, id: \.self) { t in
                    Text(t)
                        .font(.footnote)
                        .foregroundColor(Theme.paper)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(Theme.panel))
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private var about: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(manga.summary)
                .font(.subheadline)
                .foregroundColor(Theme.paper.opacity(0.85))
                .lineSpacing(4)
                .lineLimit(expand ? nil : 4)
            if manga.summary.count > 180 {
                Button(expand ? "Thu gọn" : "Xem thêm") {
                    withAnimation(.easeInOut(duration: 0.2)) { expand.toggle() }
                }
                .font(.footnote.weight(.semibold))
            }
        }
        .padding(.horizontal, 20)
    }

    private var chapterSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Chương").font(.display(22)).foregroundColor(Theme.paper)
                Text("\(shown.count)").font(.subheadline).foregroundColor(Theme.mist)
                Spacer()
                if groups.count > 1 {
                    Menu {
                        Button("Tất cả nhóm") { group = nil }
                        ForEach(groups, id: \.self) { g in
                            Button(g) { group = g }
                        }
                    } label: {
                        Label(group ?? "Tất cả nhóm", systemImage: "person.2")
                            .font(.footnote.weight(.medium))
                            .lineLimit(1)
                    }
                }
            }
            .padding(.bottom, 8)

            if loading {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 30)
            } else if failed {
                VStack(spacing: 10) {
                    ErrorBox(text: "Không tải được danh sách chương.")
                    Button("Thử lại") { Task { await loadChapters(force: true) } }
                }
                .frame(maxWidth: .infinity)
            } else if shown.isEmpty {
                ErrorBox(text: "Chưa có chương nào bằng ngôn ngữ đã chọn. Đổi ngôn ngữ trong Cài đặt.")
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(shown) { c in chapterRow(c) }
                }
            }
        }
        .padding(.horizontal, 20)
    }

    private func chapterRow(_ c: MDChapter) -> some View {
        let seen = store.isRead(c.id)
        return VStack(spacing: 0) {
            Button { open(c) } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(c.label)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(seen ? Theme.mist : Theme.paper)
                            .lineLimit(1)
                        HStack(spacing: 10) {
                            Text(c.groupName).lineLimit(1)
                            Text(c.dateText)
                        }
                        .font(.caption)
                        .foregroundColor(Theme.mist)
                    }
                    Spacer(minLength: 8)
                    if seen {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundColor(Theme.lamp)
                    }
                }
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Divider().overlay(Color.white.opacity(0.08))
        }
    }

    private func openPrimary() {
        let asc = Array(shown.reversed())
        guard !asc.isEmpty else { return }
        var i = 0
        if let e = store.lastRead(manga.id),
           let k = asc.firstIndex(where: { $0.id == e.chapterId }) { i = k }
        target = ReadTarget(list: asc, index: i)
    }

    private func open(_ c: MDChapter) {
        let asc = Array(shown.reversed())
        if let i = asc.firstIndex(where: { $0.id == c.id }) {
            target = ReadTarget(list: asc, index: i)
        }
    }

    @MainActor private func loadChapters(force: Bool = false) async {
        if !chapters.isEmpty && !force { return }
        loading = true
        failed = false
        do {
            chapters = try await MD.chapters(mangaId: manga.id)
        } catch {
            if !Task.isCancelled { failed = true }
        }
        loading = false
    }
}

// MARK: - Đọc truyện

struct PageImage: View {
    let url: URL
    @State private var image: UIImage?
    @State private var ratio: CGFloat = 0.7
    @State private var failed = false

    var body: some View {
        ZStack {
            Color(white: 0.06)
            if let img = image {
                Image(uiImage: img).resizable().scaledToFit()
            } else if failed {
                Button { Task { await load() } } label: {
                    VStack(spacing: 8) {
                        Image(systemName: "arrow.clockwise")
                        Text("Tải lại trang").font(.footnote)
                    }
                    .foregroundColor(Theme.paper)
                }
            } else {
                ProgressView().tint(Theme.mist)
            }
        }
        .aspectRatio(ratio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .task { await load() }
        .onDisappear { image = nil }
    }

    @MainActor private func load() async {
        failed = false
        if let img = await ImageStore.shared.image(url) {
            ratio = img.size.width / max(img.size.height, 1)
            image = img
        } else if !Task.isCancelled {
            failed = true
        }
    }
}

struct ReaderView: View {
    let manga: MDManga
    let chapters: [MDChapter]
    @State private var index: Int
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("saver") private var saver = false
    @State private var urls: [URL] = []
    @State private var loading = true
    @State private var failed = false
    @State private var showBars = true

    init(manga: MDManga, chapters: [MDChapter], start: Int) {
        self.manga = manga
        self.chapters = chapters
        _index = State(initialValue: start)
    }

    private var chapter: MDChapter { chapters[index] }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(urls, id: \.self) { u in
                        PageImage(url: u)
                    }
                    if !urls.isEmpty { endCard }
                }
            }
            .id(chapter.id)

            if loading {
                ProgressView().tint(Theme.lamp).scaleEffect(1.3)
            }
            if failed {
                VStack(spacing: 14) {
                    Text("Không tải được chương này").foregroundColor(Theme.paper)
                    Button { Task { await openChapter() } } label: {
                        Text("Thử lại")
                            .font(.headline)
                            .foregroundColor(Color.black)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 12)
                            .background(Capsule().fill(Theme.lamp))
                    }
                }
            }
        }
        .overlay(alignment: .top) {
            if showBars { topBar.transition(.opacity) }
        }
        .overlay(alignment: .bottom) {
            if showBars { bottomBar.transition(.opacity) }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) { showBars.toggle() }
        }
        .statusBarHidden(!showBars)
        .preferredColorScheme(.dark)
        .task(id: index) { await openChapter() }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundColor(Theme.paper)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(manga.displayTitle).font(.footnote).foregroundColor(Theme.mist).lineLimit(1)
                Text(chapter.label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(Theme.paper)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 28)
        .background(
            LinearGradient(colors: [Color.black.opacity(0.85), Color.clear],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
        )
    }

    private var bottomBar: some View {
        HStack {
            barButton("chevron.left", enabled: index > 0) { go(-1) }
            Spacer()
            Text(chapter.shortName)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(Theme.paper)
            Spacer()
            barButton("chevron.right", enabled: index < chapters.count - 1) { go(1) }
        }
        .padding(.horizontal, 16)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [Color.clear, Color.black.opacity(0.85)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func barButton(_ icon: String, enabled: Bool,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundColor(Theme.paper)
                .frame(width: 44, height: 44)
                .background(.ultraThinMaterial, in: Circle())
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
    }

    private var endCard: some View {
        VStack(spacing: 16) {
            Text("Hết \(chapter.shortName)")
                .font(.display(22))
                .foregroundColor(Theme.paper)
            if index < chapters.count - 1 {
                Button { go(1) } label: {
                    Text("Đọc \(chapters[index + 1].shortName)")
                        .font(.headline)
                        .foregroundColor(Color.black)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 13)
                        .background(Capsule().fill(Theme.lamp))
                }
            }
            Button("Đóng") { dismiss() }.foregroundColor(Theme.mist)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
        .padding(.bottom, 40)
    }

    private func go(_ d: Int) {
        let n = index + d
        if chapters.indices.contains(n) { index = n }
    }

    @MainActor private func openChapter() async {
        loading = true
        failed = false
        urls = []
        do {
            let list = try await MD.pages(chapterId: chapter.id, dataSaver: saver)
            urls = list
            store.markRead(manga, chapter)
        } catch {
            if !Task.isCancelled { failed = true }
        }
        if !Task.isCancelled { loading = false }
    }
}

// MARK: - Thư viện

struct LibraryView: View {
    @EnvironmentObject private var store: Store
    @State private var tab = 0

    private let cols = Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenTitle(text: "Thư viện")
                    Picker("", selection: $tab) {
                        Text("Đang theo dõi").tag(0)
                        Text("Lịch sử đọc").tag(1)
                    }
                    .pickerStyle(.segmented)

                    if tab == 0 {
                        if store.favorites.isEmpty {
                            empty("Chưa theo dõi truyện nào",
                                  "Mở một truyện và bấm biểu tượng trái tim để lưu vào đây.")
                        } else {
                            LazyVGrid(columns: cols, spacing: 18) {
                                ForEach(store.favorites) { m in
                                    NavigationLink(value: m) { MangaCard(manga: m) }
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    } else {
                        if store.history.isEmpty {
                            empty("Chưa đọc chương nào",
                                  "Những truyện bạn đã đọc sẽ hiện ở đây để đọc tiếp.")
                        } else {
                            LazyVStack(spacing: 0) {
                                ForEach(store.history) { e in historyRow(e) }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .background(Theme.ink.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: MDManga.self) { DetailView(manga: $0) }
        }
    }

    private func empty(_ title: String, _ hint: String) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.headline).foregroundColor(Theme.paper)
            Text(hint)
                .font(.subheadline)
                .foregroundColor(Theme.mist)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
    }

    private func historyRow(_ e: Store.Entry) -> some View {
        NavigationLink(value: e.manga) {
            HStack(spacing: 14) {
                Color.clear
                    .frame(width: 52, height: 78)
                    .overlay(RemoteImage(url: e.manga.cover(256)))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(e.manga.displayTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(Theme.paper)
                        .lineLimit(2)
                    Text("\(e.chapterName), \(timeAgo(e.date))")
                        .font(.caption)
                        .foregroundColor(Theme.mist)
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Cài đặt

struct SettingsView: View {
    @AppStorage("lang") private var lang = "vi"
    @AppStorage("saver") private var saver = false
    @AppStorage("adult") private var adult = false
    @State private var cleared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenTitle(text: "Cài đặt")
                .padding(.horizontal, 20)
                .padding(.top, 12)
            Form {
                Section(header: Text("Nội dung")) {
                    Picker("Ngôn ngữ chương", selection: $lang) {
                        Text("Tiếng Việt").tag("vi")
                        Text("English").tag("en")
                    }
                    .listRowBackground(Theme.panel)
                    Toggle("Hiện nội dung 18+", isOn: $adult)
                        .listRowBackground(Theme.panel)
                }
                Section(header: Text("Đọc truyện"),
                        footer: Text("Ảnh nén nhẹ hơn nhiều, hợp khi dùng 4G.")) {
                    Toggle("Tiết kiệm dữ liệu", isOn: $saver)
                        .listRowBackground(Theme.panel)
                }
                Section(footer: Text("Dữ liệu và ảnh lấy từ MangaDex. Mỗi chương thuộc về nhóm dịch được ghi trong danh sách chương.")) {
                    Button(cleared ? "Đã xóa bộ nhớ đệm" : "Xóa bộ nhớ đệm ảnh") {
                        ImageStore.shared.clear()
                        cleared = true
                    }
                    .listRowBackground(Theme.panel)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .background(Theme.ink.ignoresSafeArea())
    }
}
