import SwiftUI
import Combine
import CoreLocation
import UIKit
import MediaPlayer

enum WidgetKind: String, Codable, CaseIterable, Identifiable {
    case clock, calendar, weather, battery, notes
    case worldClock, reminders, currency, news, music, monitor

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clock: return "Relógio"
        case .calendar: return "Calendário"
        case .weather: return "Clima"
        case .battery: return "Bateria"
        case .notes: return "Notas Rápidas"
        case .worldClock: return "Fusos Horários"
        case .reminders: return "Lembretes"
        case .currency: return "Cotações"
        case .news: return "Notícias"
        case .music: return "Música"
        case .monitor: return "Monitorização"
        }
    }

    var symbol: String {
        switch self {
        case .clock: return "clock.fill"
        case .calendar: return "calendar"
        case .weather: return "cloud.sun.fill"
        case .battery: return "battery.75"
        case .notes: return "note.text"
        case .worldClock: return "globe.americas.fill"
        case .reminders: return "checklist"
        case .currency: return "dollarsign.circle.fill"
        case .news: return "newspaper.fill"
        case .music: return "music.note"
        case .monitor: return "gauge"
        }
    }

    var size: CGSize {
        switch self {
        case .notes, .worldClock, .music: return CGSize(width: 344, height: 164)
        case .reminders, .news: return CGSize(width: 344, height: 250)
        default: return CGSize(width: 164, height: 164)
        }
    }
}

struct WidgetItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: WidgetKind
    var origin: CGPoint
    /// Notas: texto. Lembretes: uma linha por item ("[ ] ..." / "[x] ..."). Fusos: cidades.
    var text: String = ""
    /// Lembretes: texto sendo digitado.
    var extra: String = ""

    init(kind: WidgetKind, origin: CGPoint, text: String = "") {
        self.kind = kind
        self.origin = origin
        self.text = text
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        kind = try c.decode(WidgetKind.self, forKey: .kind)
        origin = try c.decode(CGPoint.self, forKey: .origin)
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        extra = try c.decodeIfPresent(String.self, forKey: .extra) ?? ""
    }

    var reminders: [(done: Bool, text: String)] {
        text.split(separator: "\n").map { line -> (done: Bool, text: String) in
            let s = String(line)
            if s.hasPrefix("[x] ") { return (true, String(s.dropFirst(4))) }
            if s.hasPrefix("[ ] ") { return (false, String(s.dropFirst(4))) }
            return (false, s)
        }
    }

    mutating func setReminders(_ items: [(done: Bool, text: String)]) {
        text = items.map { ($0.done ? "[x] " : "[ ] ") + $0.text }.joined(separator: "\n")
    }
}

/// Medidas internas dos widgets (usadas para desenhar e para os cliques).
enum WidgetGeo {
    static let pad: CGFloat = 16
    // Lembretes
    static let reminderTop: CGFloat = 44
    static let reminderRow: CGFloat = 24
    static let reminderMax = 6
    // Notícias
    static let newsTop: CGFloat = 44
    static let newsRow: CGFloat = 36
    static let newsMax = 5
    // Música (botões)
    static func musicButton(_ i: Int) -> CGRect { CGRect(x: 140 + CGFloat(i) * 56, y: 104, width: 44, height: 40) }
}

// MARK: - Cartão do widget

struct WidgetView: View {
    let item: WidgetItem
    let editing: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return Group {
            switch item.kind {
            case .clock: ClockWidget()
            case .calendar: CalendarWidget()
            case .weather: WeatherWidget()
            case .battery: BatteryWidget()
            case .notes: NotesWidget(text: item.text, editing: editing)
            case .worldClock: WorldClockWidget(item: item)
            case .reminders: RemindersWidget(item: item, editing: editing)
            case .currency: CurrencyWidget()
            case .news: NewsWidget()
            case .music: MusicWidget()
            case .monitor: MonitorWidget()
            }
        }
        .padding(WidgetGeo.pad)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.ultraThinMaterial, in: shape)
        .overlay(shape.strokeBorder(Color.white.opacity(editing ? 0.6 : 0.14), lineWidth: editing ? 1.5 : 0.5))
        .shadow(color: Color.black.opacity(0.25), radius: 14, y: 6)
    }
}

private struct WidgetHeader: View {
    let symbol: String
    let title: String
    let color: Color
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
            Text(title).font(Typo.f(13, .bold))
            Spacer(minLength: 0)
        }
        .foregroundColor(color)
        .frame(height: 20)
    }
}

// MARK: - Relógio

struct ClockWidget: View {
    var body: some View {
        TimelineView(.periodic(from: Date(), by: 1)) { context in
            let c = Calendar.current.dateComponents([.hour, .minute, .second], from: context.date)
            let h = Double(c.hour ?? 0)
            let m = Double(c.minute ?? 0)
            let s = Double(c.second ?? 0)
            ZStack {
                Circle().fill(Color.white)
                ForEach(0..<12, id: \.self) { i in
                    Capsule()
                        .fill(Color.black.opacity(i % 3 == 0 ? 0.85 : 0.35))
                        .frame(width: i % 3 == 0 ? 3 : 2, height: i % 3 == 0 ? 10 : 6)
                        .offset(y: -55)
                        .rotationEffect(.degrees(Double(i) * 30))
                }
                ClockHand(width: 4.5, length: 32, angle: (h.truncatingRemainder(dividingBy: 12) + m / 60) * 30, color: .black)
                ClockHand(width: 3, length: 46, angle: (m + s / 60) * 6, color: .black)
                ClockHand(width: 1.5, length: 50, angle: s * 6, color: .orange)
                Circle().fill(Color.orange).frame(width: 7, height: 7)
            }
            .frame(width: 132, height: 132)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct ClockHand: View {
    let width: CGFloat
    let length: CGFloat
    let angle: Double
    let color: Color
    var body: some View {
        Capsule()
            .fill(color)
            .frame(width: width, height: length)
            .offset(y: -length / 2)
            .rotationEffect(.degrees(angle))
    }
}

// MARK: - Fusos horários

struct WorldClockWidget: View {
    let item: WidgetItem
    static let defaultCities = "America/Sao_Paulo|São Paulo,Europe/Lisbon|Lisboa,America/New_York|Nova York,Asia/Tokyo|Tóquio"

    var body: some View {
        let raw = item.text.isEmpty ? Self.defaultCities : item.text
        let cities: [(TimeZone, String)] = raw.split(separator: ",").compactMap { part in
            let pieces = part.split(separator: "|")
            guard let tz = TimeZone(identifier: String(pieces[0])) else { return nil }
            return (tz, pieces.count > 1 ? String(pieces[1]) : String(pieces[0]))
        }
        return TimelineView(.periodic(from: Date(), by: 30)) { context in
            VStack(alignment: .leading, spacing: 8) {
                WidgetHeader(symbol: "globe.americas.fill", title: "Fusos Horários", color: Color(hex: 0x64D2FF))
                HStack(spacing: 0) {
                    ForEach(0..<min(4, cities.count), id: \.self) { i in
                        let tz = cities[i].0
                        let hour = Calendar.current.dateComponents(in: tz, from: context.date).hour ?? 12
                        VStack(spacing: 6) {
                            Image(systemName: hour >= 6 && hour < 18 ? "sun.max.fill" : "moon.stars.fill")
                                .symbolRenderingMode(.multicolor)
                                .font(.system(size: 18))
                            Text(Self.time(context.date, tz))
                                .font(Typo.f(20, .semibold))
                            Text(cities[i].1)
                                .font(Typo.f(11, .medium))
                                .foregroundColor(Color.white.opacity(0.7))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .foregroundColor(.white)
                .padding(.top, 8)
            }
        }
    }

    static func time(_ date: Date, _ tz: TimeZone) -> String {
        let f = DateFormatter()
        f.timeZone = tz
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}

// MARK: - Calendário

struct CalendarWidget: View {
    static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "LLLL"
        return f
    }()
    static let weekdays = ["D", "S", "T", "Q", "Q", "S", "S"]

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 60)) { context in
            let cal = Calendar.current
            let today = context.date
            let first = cal.date(from: cal.dateComponents([.year, .month], from: today)) ?? today
            let days = cal.range(of: .day, in: .month, for: today)?.count ?? 30
            let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
            let day = cal.component(.day, from: today)
            let symbols = (0..<7).map { Self.weekdays[($0 + cal.firstWeekday - 1) % 7] }
            VStack(alignment: .leading, spacing: 5) {
                Text(Self.monthFormatter.string(from: today).uppercased())
                    .font(Typo.f(11, .bold))
                    .foregroundColor(Color(hex: 0xFF453A))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                    ForEach(0..<7, id: \.self) { i in
                        Text(symbols[i])
                            .font(Typo.f(9, .semibold))
                            .foregroundColor(Color.white.opacity(0.5))
                            .frame(height: 13)
                    }
                    ForEach(0..<(lead + days), id: \.self) { i in
                        if i < lead {
                            Color.clear.frame(height: 13)
                        } else {
                            let d = i - lead + 1
                            Text("\(d)")
                                .font(Typo.f(9.5, d == day ? .bold : .regular))
                                .foregroundColor(Color.white.opacity(d == day ? 1 : 0.85))
                                .frame(width: 16, height: 13)
                                .background(Circle().fill(d == day ? Color(hex: 0xFF453A) : Color.clear).frame(width: 16, height: 16))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Clima (Open-Meteo, sem chave)

final class WeatherService: ObservableObject {
    static let shared = WeatherService()
    static let ticker = Timer.publish(every: 1800, on: .main, in: .common).autoconnect()

    @Published var temperature: Double?
    @Published var code = 0

    private var lastCity = ""
    private var lastFetch: Date?
    private var pending: DispatchWorkItem?
    private let geocoder = CLGeocoder()

    private struct Response: Decodable {
        struct Current: Decodable {
            let temperature_2m: Double
            let weather_code: Int
        }
        let current: Current
    }

    func refresh(city: String, force: Bool = false) {
        let name = city.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        if !force, name == lastCity, let last = lastFetch, Date().timeIntervalSince(last) < 1800 { return }
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.geocode(name) }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (force ? 1.2 : 0), execute: work)
    }

    private func geocode(_ city: String) {
        lastCity = city
        lastFetch = Date()
        geocoder.cancelGeocode()
        geocoder.geocodeAddressString(city) { [weak self] placemarks, _ in
            guard let self = self, let location = placemarks?.first?.location else { return }
            self.fetch(lat: location.coordinate.latitude, lon: location.coordinate.longitude)
        }
    }

    private func fetch(lat: Double, lon: Double) {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            URLQueryItem(name: "latitude", value: String(lat)),
            URLQueryItem(name: "longitude", value: String(lon)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code"),
            URLQueryItem(name: "timezone", value: "auto"),
        ]
        guard let url = c.url else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data, let r = try? JSONDecoder().decode(Response.self, from: data) else { return }
            DispatchQueue.main.async {
                self?.temperature = r.current.temperature_2m
                self?.code = r.current.weather_code
            }
        }.resume()
    }

    static func symbol(for code: Int) -> String {
        switch code {
        case 0: return "sun.max.fill"
        case 1, 2: return "cloud.sun.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    static func label(for code: Int) -> String {
        switch code {
        case 0: return "Céu limpo"
        case 1, 2: return "Parcialmente nublado"
        case 3: return "Nublado"
        case 45, 48: return "Neblina"
        case 51...57: return "Garoa"
        case 61...67, 80...82: return "Chuva"
        case 71...77, 85, 86: return "Neve"
        case 95...99: return "Tempestade"
        default: return "—"
        }
    }
}

struct WeatherWidget: View {
    @EnvironmentObject var state: DesktopState
    @ObservedObject private var weather = WeatherService.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(state.weatherCity)
                .font(Typo.f(14, .semibold))
                .lineLimit(1)
            Text(weather.temperature.map { "\(Int($0.rounded()))°" } ?? "--°")
                .font(Typo.f(44, .light))
            Spacer(minLength: 0)
            Image(systemName: WeatherService.symbol(for: weather.code))
                .symbolRenderingMode(.multicolor)
                .font(.system(size: 20))
            Text(WeatherService.label(for: weather.code))
                .font(Typo.f(12, .medium))
                .lineLimit(1)
        }
        .foregroundColor(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { weather.refresh(city: state.weatherCity) }
        .onChange(of: state.weatherCity) { city in weather.refresh(city: city, force: true) }
        .onReceive(WeatherService.ticker) { _ in weather.refresh(city: state.weatherCity) }
    }
}

// MARK: - Bateria do iPhone

struct BatteryWidget: View {
    var body: some View {
        TimelineView(.periodic(from: Date(), by: 30)) { _ in
            let level = max(0, UIDevice.current.batteryLevel)
            let charging = UIDevice.current.batteryState == .charging || UIDevice.current.batteryState == .full
            VStack(spacing: 10) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.15), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: CGFloat(level))
                        .stroke(level < 0.2 ? Color(hex: 0xFF453A) : Color(hex: 0x30D158),
                                style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: charging ? "bolt.fill" : "iphone")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundColor(.white)
                }
                .frame(width: 84, height: 84)
                Text("\(Int(level * 100))%")
                    .font(Typo.f(17, .semibold))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Notas rápidas

struct NotesWidget: View {
    let text: String
    let editing: Bool

    var body: some View {
        let placeholder = text.isEmpty && !editing
        return VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(symbol: "note.text", title: "Notas", color: Color(hex: 0xFFD60A))
            (Text(placeholder ? "Clique para escrever…" : text)
                + Text(editing ? "|" : "").foregroundColor(Color(hex: 0xFFD60A)))
                .font(Typo.f(14))
                .foregroundColor(placeholder ? Color.white.opacity(0.4) : .white)
                .lineLimit(5)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Lembretes

struct RemindersWidget: View {
    let item: WidgetItem
    let editing: Bool

    var body: some View {
        let items = item.reminders
        let pending = items.filter { !$0.done }.count
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                WidgetHeader(symbol: "checklist", title: "Lembretes", color: Color(hex: 0xFF9F0A))
                Text("\(pending)").font(Typo.f(20, .bold)).foregroundColor(.white)
            }
            .frame(height: WidgetGeo.reminderTop - WidgetGeo.pad, alignment: .top)
            ForEach(0..<min(items.count, WidgetGeo.reminderMax), id: \.self) { i in
                HStack(spacing: 8) {
                    Image(systemName: items[i].done ? "checkmark.circle.fill" : "circle")
                        .foregroundColor(items[i].done ? Color(hex: 0xFF9F0A) : Color.white.opacity(0.6))
                    Text(items[i].text)
                        .font(Typo.f(13))
                        .strikethrough(items[i].done)
                        .foregroundColor(Color.white.opacity(items[i].done ? 0.45 : 0.95))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .frame(height: WidgetGeo.reminderRow)
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill").foregroundColor(Color(hex: 0xFF9F0A))
                if editing {
                    (Text(item.extra) + Text("|").foregroundColor(Color(hex: 0xFF9F0A)))
                        .font(Typo.f(13))
                        .foregroundColor(.white)
                } else {
                    Text("Novo lembrete").font(Typo.f(13)).foregroundColor(Color.white.opacity(0.5))
                }
                Spacer(minLength: 0)
            }
            .frame(height: 26)
        }
    }
}

// MARK: - Cotações (AwesomeAPI, sem chave)

final class CurrencyService: ObservableObject {
    static let shared = CurrencyService()
    static let ticker = Timer.publish(every: 600, on: .main, in: .common).autoconnect()

    struct Quote { let code: String; let bid: Double; let change: Double }
    @Published var quotes: [Quote] = []
    private var lastFetch: Date?

    private struct Raw: Decodable { let code: String; let bid: String; let pctChange: String }

    func refresh(force: Bool = false) {
        if !force, let last = lastFetch, Date().timeIntervalSince(last) < 300 { return }
        lastFetch = Date()
        guard let url = URL(string: "https://economia.awesomeapi.com.br/json/last/USD-BRL,EUR-BRL,BTC-BRL") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let data = data, let dict = try? JSONDecoder().decode([String: Raw].self, from: data) else { return }
            let order = ["USDBRL", "EURBRL", "BTCBRL"]
            let list = order.compactMap { key -> Quote? in
                guard let r = dict[key] else { return nil }
                return Quote(code: r.code, bid: Double(r.bid) ?? 0, change: Double(r.pctChange) ?? 0)
            }
            DispatchQueue.main.async { self?.quotes = list }
        }.resume()
    }
}

struct CurrencyWidget: View {
    @ObservedObject private var service = CurrencyService.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            WidgetHeader(symbol: "chart.line.uptrend.xyaxis", title: "Cotações", color: Color(hex: 0x30D158))
            if service.quotes.isEmpty {
                Text("Carregando…").font(Typo.f(12)).foregroundColor(Color.white.opacity(0.5))
            }
            ForEach(0..<service.quotes.count, id: \.self) { i in
                let q = service.quotes[i]
                HStack {
                    Text(q.code).font(Typo.f(13, .semibold))
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(Self.money(q.bid, big: q.code == "BTC")).font(Typo.f(13, .medium))
                        Text(String(format: "%+.2f%%", q.change))
                            .font(Typo.f(10, .semibold))
                            .foregroundColor(q.change >= 0 ? Color(hex: 0x30D158) : Color(hex: 0xFF453A))
                    }
                }
                .foregroundColor(.white)
            }
            Spacer(minLength: 0)
        }
        .onAppear { service.refresh() }
        .onReceive(CurrencyService.ticker) { _ in service.refresh(force: true) }
    }

    static func money(_ v: Double, big: Bool) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .currency
        f.maximumFractionDigits = big ? 0 : 2
        return f.string(from: NSNumber(value: v)) ?? "\(v)"
    }
}

// MARK: - Notícias (RSS do g1)

final class NewsService: NSObject, ObservableObject, XMLParserDelegate {
    static let shared = NewsService()
    static let ticker = Timer.publish(every: 1800, on: .main, in: .common).autoconnect()

    struct Item { let title: String; let link: String }
    @Published var items: [Item] = []
    private var lastFetch: Date?

    // estado do parser
    private var parsed: [Item] = []
    private var element = ""
    private var currentTitle = ""
    private var currentLink = ""
    private var inItem = false

    func refresh(force: Bool = false) {
        if !force, let last = lastFetch, Date().timeIntervalSince(last) < 900 { return }
        lastFetch = Date()
        guard let url = URL(string: "https://g1.globo.com/rss/g1/") else { return }
        URLSession.shared.dataTask(with: url) { [weak self] data, _, _ in
            guard let self = self, let data = data else { return }
            self.parsed = []
            let parser = XMLParser(data: data)
            parser.delegate = self
            parser.parse()
            let result = Array(self.parsed.prefix(12))
            DispatchQueue.main.async { self.items = result }
        }.resume()
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        element = elementName
        if elementName == "item" {
            inItem = true
            currentTitle = ""
            currentLink = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard inItem else { return }
        if element == "title" { currentTitle += string }
        if element == "link" { currentLink += string }
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        guard inItem, element == "title", let s = String(data: CDATABlock, encoding: .utf8) else { return }
        currentTitle += s
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "item" {
            inItem = false
            let t = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let l = currentLink.trimmingCharacters(in: .whitespacesAndNewlines)
            if !t.isEmpty { parsed.append(Item(title: t, link: l)) }
        }
        element = ""
    }
}

struct NewsWidget: View {
    @ObservedObject private var service = NewsService.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetHeader(symbol: "newspaper.fill", title: "Notícias • g1", color: Color(hex: 0xFF453A))
                .frame(height: WidgetGeo.newsTop - WidgetGeo.pad, alignment: .top)
            if service.items.isEmpty {
                Text("Carregando manchetes…").font(Typo.f(12)).foregroundColor(Color.white.opacity(0.5))
            }
            ForEach(0..<min(service.items.count, WidgetGeo.newsMax), id: \.self) { i in
                Text(service.items[i].title)
                    .font(Typo.f(13, .medium))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: WidgetGeo.newsRow)
            }
            Spacer(minLength: 0)
        }
        .onAppear { service.refresh() }
        .onReceive(NewsService.ticker) { _ in service.refresh(force: true) }
    }
}

// MARK: - Música (app Música do iPhone)

final class MusicService: NSObject, ObservableObject {
    static let shared = MusicService()
    private let player = MPMusicPlayerController.systemMusicPlayer

    @Published var title = "Nada tocando"
    @Published var artist = "Abra o app Música"
    @Published var artwork: UIImage?
    @Published var playing = false
    @Published var authorized = false
    private var started = false

    func start() {
        guard !started else { return }
        started = true
        MPMediaLibrary.requestAuthorization { status in
            DispatchQueue.main.async {
                self.authorized = status == .authorized
                self.player.beginGeneratingPlaybackNotifications()
                NotificationCenter.default.addObserver(self, selector: #selector(self.update),
                                                       name: .MPMusicPlayerControllerNowPlayingItemDidChange, object: self.player)
                NotificationCenter.default.addObserver(self, selector: #selector(self.update),
                                                       name: .MPMusicPlayerControllerPlaybackStateDidChange, object: self.player)
                self.update()
            }
        }
    }

    @objc func update() {
        let item = player.nowPlayingItem
        title = item?.title ?? "Nada tocando"
        artist = item?.artist ?? (authorized ? "Abra o app Música" : "Permita o acesso à Música")
        artwork = item?.artwork?.image(at: CGSize(width: 200, height: 200))
        playing = player.playbackState == .playing
    }

    func togglePlay() {
        if player.playbackState == .playing { player.pause() } else { player.play() }
    }
    func next() { player.skipToNextItem() }
    func previous() { player.skipToPreviousItem() }
}

struct MusicWidget: View {
    @ObservedObject private var music = MusicService.shared

    var body: some View {
        ZStack(alignment: .topLeading) {
            Group {
                if let art = music.artwork {
                    Image(uiImage: art).resizable().aspectRatio(contentMode: .fill)
                } else {
                    LinearGradient(colors: [Color(hex: 0xFA2D48), Color(hex: 0xA2133A)], startPoint: .top, endPoint: .bottom)
                        .overlay(Image(systemName: "music.note").font(.system(size: 36)).foregroundColor(.white))
                }
            }
            .frame(width: 112, height: 112)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .offset(x: 0, y: 4)

            VStack(alignment: .leading, spacing: 3) {
                Text(music.title).font(Typo.f(15, .semibold)).lineLimit(1)
                Text(music.artist).font(Typo.f(13)).foregroundColor(Color.white.opacity(0.65)).lineLimit(1)
            }
            .foregroundColor(.white)
            .frame(width: 170, alignment: .leading)
            .offset(x: 128, y: 14)

            ForEach(0..<3, id: \.self) { i in
                let r = WidgetGeo.musicButton(i).offsetBy(dx: -WidgetGeo.pad, dy: -WidgetGeo.pad)
                Image(systemName: i == 0 ? "backward.fill" : (i == 1 ? (music.playing ? "pause.fill" : "play.fill") : "forward.fill"))
                    .font(.system(size: i == 1 ? 26 : 20))
                    .foregroundColor(.white)
                    .place(r)
            }
        }
        .onAppear { music.start() }
    }
}

// MARK: - Monitorização

struct MonitorWidget: View {
    @EnvironmentObject var state: DesktopState

    var body: some View {
        TimelineView(.periodic(from: Date(), by: 10)) { _ in
            let battery = max(0, UIDevice.current.batteryLevel)
            let free = Self.freeSpace()
            let thermal = ProcessInfo.processInfo.thermalState
            VStack(alignment: .leading, spacing: 7) {
                WidgetHeader(symbol: "gauge", title: "Sistema", color: Color(hex: 0x64D2FF))
                row("battery.75", "Bateria", "\(Int(battery * 100))%")
                row("internaldrive", "Livre", free)
                row("thermometer.medium", "Temp.", Self.thermalLabel(thermal))
                row("macwindow", "Janelas", "\(state.windows.count)")
            }
            .foregroundColor(.white)
        }
    }

    private func row(_ symbol: String, _ label: String, _ value: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).frame(width: 16).foregroundColor(Color.white.opacity(0.6))
            Text(label).font(Typo.f(12)).foregroundColor(Color.white.opacity(0.7))
            Spacer(minLength: 0)
            Text(value).font(Typo.f(12, .semibold))
        }
    }

    static func freeSpace() -> String {
        let values = try? FileService.root.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        let bytes = values?.volumeAvailableCapacityForImportantUsage ?? 0
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func thermalLabel(_ s: ProcessInfo.ThermalState) -> String {
        switch s {
        case .nominal: return "Normal"
        case .fair: return "Morna"
        case .serious: return "Quente"
        case .critical: return "Crítica"
        @unknown default: return "—"
        }
    }
}
