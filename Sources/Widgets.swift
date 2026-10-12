import SwiftUI
import Combine
import CoreLocation
import UIKit

enum WidgetKind: String, Codable, CaseIterable, Identifiable {
    case clock, calendar, weather, battery, notes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clock: return "Relógio"
        case .calendar: return "Calendário"
        case .weather: return "Clima"
        case .battery: return "Bateria"
        case .notes: return "Notas"
        }
    }

    var symbol: String {
        switch self {
        case .clock: return "clock.fill"
        case .calendar: return "calendar"
        case .weather: return "cloud.sun.fill"
        case .battery: return "battery.75"
        case .notes: return "note.text"
        }
    }

    var size: CGSize {
        self == .notes ? CGSize(width: 344, height: 164) : CGSize(width: 164, height: 164)
    }
}

struct WidgetItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: WidgetKind
    var origin: CGPoint
    var text: String = ""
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
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.ultraThinMaterial, in: shape)
        .overlay(shape.strokeBorder(Color.white.opacity(editing ? 0.6 : 0.14), lineWidth: editing ? 1.5 : 0.5))
        .shadow(color: Color.black.opacity(0.25), radius: 14, y: 6)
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
                hand(width: 4.5, length: 32, angle: (h.truncatingRemainder(dividingBy: 12) + m / 60) * 30, color: .black)
                hand(width: 3, length: 46, angle: (m + s / 60) * 6, color: .black)
                hand(width: 1.5, length: 50, angle: s * 6, color: .orange)
                Circle().fill(Color.orange).frame(width: 7, height: 7)
            }
            .frame(width: 132, height: 132)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func hand(width: CGFloat, length: CGFloat, angle: Double, color: Color) -> some View {
        Capsule()
            .fill(color)
            .frame(width: width, height: length)
            .offset(y: -length / 2)
            .rotationEffect(.degrees(angle))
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
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Color(hex: 0xFF453A))
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                    ForEach(0..<7, id: \.self) { i in
                        Text(symbols[i])
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundColor(Color.white.opacity(0.5))
                            .frame(height: 13)
                    }
                    ForEach(0..<(lead + days), id: \.self) { i in
                        if i < lead {
                            Color.clear.frame(height: 13)
                        } else {
                            let d = i - lead + 1
                            Text("\(d)")
                                .font(.system(size: 9.5, weight: d == day ? .bold : .regular))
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
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)
            Text(weather.temperature.map { "\(Int($0.rounded()))°" } ?? "--°")
                .font(.system(size: 44, weight: .light))
            Spacer(minLength: 0)
            Image(systemName: WeatherService.symbol(for: weather.code))
                .symbolRenderingMode(.multicolor)
                .font(.system(size: 20))
            Text(WeatherService.label(for: weather.code))
                .font(.system(size: 12, weight: .medium))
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
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

// MARK: - Notas

struct NotesWidget: View {
    let text: String
    let editing: Bool

    var body: some View {
        let placeholder = text.isEmpty && !editing
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "note.text")
                Text("Notas").font(.system(size: 13, weight: .bold))
            }
            .foregroundColor(Color(hex: 0xFFD60A))
            (Text(placeholder ? "Clique para escrever…" : text)
                + Text(editing ? "|" : "").foregroundColor(Color(hex: 0xFFD60A)))
                .font(.system(size: 14))
                .foregroundColor(placeholder ? Color.white.opacity(0.4) : .white)
                .lineLimit(5)
            Spacer(minLength: 0)
        }
    }
}
