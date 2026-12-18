// Dweep · Copyright (c) 2026 Idievo Inc. · Built by Foyzul I.
// Released under the MIT License. See LICENSE in the project root.

import Foundation
import CoreLocation

struct Prayer: Identifiable, Equatable {
    let id: String
    let name: String
    let short: String
    let time: Date
}

/// Prayer times from the Mac's real location, calculated on-device
/// (Karachi angles 18°/18°, Hanafi or Shafi Asr). No network needed.
final class PrayerService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var today: [Prayer] = []
    @Published private(set) var place = ""
    @Published private(set) var hasLocation = false

    var hanafi: Bool {
        get { UserDefaults.standard.object(forKey: "hanafi") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "hanafi"); recompute() }
    }
    var onSoon: ((Prayer, Int) -> Void)?

    private let manager = CLLocationManager()
    private var coord: CLLocationCoordinate2D?
    private var timer: Timer?
    private var computedDay = ""
    private var announced = Set<String>()

    override init() {
        super.init()
        let d = UserDefaults.standard
        if d.object(forKey: "lat") != nil {
            coord = CLLocationCoordinate2D(latitude: d.double(forKey: "lat"), longitude: d.double(forKey: "lng"))
            place = d.string(forKey: "place") ?? ""
            hasLocation = true
        }
    }

    func start() {
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
        recompute()
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in self?.check() }
    }

    /// The next prayer (today's, or tomorrow's Fajr after Isha).
    func next(after now: Date = Date()) -> Prayer? {
        if let p = today.first(where: { $0.id != "sunrise" && $0.time > now }) { return p }
        guard let coord else { return nil }
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now)!
        return Self.prayers(on: tomorrow, at: coord, hanafi: hanafi).first
    }

    private func recompute() {
        guard let coord else { today = []; return }
        today = Self.prayers(on: Date(), at: coord, hanafi: hanafi)
        computedDay = Self.dayKey(Date())
    }

    private func check() {
        if Self.dayKey(Date()) != computedDay { recompute(); announced.removeAll() }
        guard let n = next() else { return }
        let mins = Int(ceil(n.time.timeIntervalSinceNow / 60))
        let key = "\(n.id)-\(Self.dayKey(n.time))"
        if mins <= 10, mins > 0, !announced.contains(key) {
            announced.insert(key)
            onSoon?(n, mins)
        }
    }

    private static func dayKey(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return "\(c.year!)-\(c.month!)-\(c.day!)"
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let s = manager.authorizationStatus
        if s == .authorizedAlways || s == .authorized { manager.startUpdatingLocation() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        manager.stopUpdatingLocation()
        let c = loc.coordinate
        let moved = coord.map { abs($0.latitude - c.latitude) > 0.05 || abs($0.longitude - c.longitude) > 0.05 } ?? true
        coord = c
        hasLocation = true
        UserDefaults.standard.set(c.latitude, forKey: "lat")
        UserDefaults.standard.set(c.longitude, forKey: "lng")
        recompute()
        if moved || place.isEmpty {
            CLGeocoder().reverseGeocodeLocation(loc) { [weak self] marks, _ in
                guard let self, let m = marks?.first else { return }
                let name = m.locality ?? m.subAdministrativeArea ?? m.administrativeArea ?? ""
                DispatchQueue.main.async {
                    self.place = name
                    UserDefaults.standard.set(name, forKey: "place")
                }
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    // MARK: Calculation

    static func prayers(on date: Date, at c: CLLocationCoordinate2D, hanafi: Bool) -> [Prayer] {
        let tz = TimeZone.current
        let h = PrayerCalc.times(date: date, lat: c.latitude, lng: c.longitude, tz: tz, hanafi: hanafi)
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let start = cal.startOfDay(for: date)
        func at(_ hours: Double, plusMinutes m: Double = 0) -> Date {
            let secs = ((hours * 60 + m) * 60).rounded()
            return start.addingTimeInterval(secs)
        }
        return [
            Prayer(id: "fajr", name: "Fajr", short: "Fajr", time: at(h[0])),
            Prayer(id: "sunrise", name: "Sunrise", short: "Rise", time: at(h[1])),
            Prayer(id: "dhuhr", name: "Dhuhr", short: "Dhuhr", time: at(h[2], plusMinutes: 1)),
            Prayer(id: "asr", name: "Asr", short: "Asr", time: at(h[3])),
            Prayer(id: "maghrib", name: "Maghrib", short: "Magh", time: at(h[4], plusMinutes: 1)),
            Prayer(id: "isha", name: "Isha", short: "Isha", time: at(h[5])),
        ]
    }
}

/// Classic astronomical prayer-time maths (after the PrayTimes.org algorithm).
enum PrayerCalc {
    static func dtr(_ d: Double) -> Double { d * .pi / 180 }
    static func rtd(_ r: Double) -> Double { r * 180 / .pi }
    static func fix(_ a: Double, _ b: Double) -> Double {
        let x = a - b * floor(a / b)
        return x < 0 ? x + b : x
    }

    static func julian(_ year: Int, _ month: Int, _ day: Int) -> Double {
        var y = year, m = month
        if m <= 2 { y -= 1; m += 12 }
        let a = floor(Double(y) / 100)
        let b = 2 - a + floor(a / 4)
        return floor(365.25 * Double(y + 4716)) + floor(30.6001 * Double(m + 1)) + Double(day) + b - 1524.5
    }

    static func sun(_ jd: Double) -> (decl: Double, eqt: Double) {
        let d = jd - 2451545.0
        let g = fix(357.529 + 0.98560028 * d, 360)
        let q = fix(280.459 + 0.98564736 * d, 360)
        let l = fix(q + 1.915 * sin(dtr(g)) + 0.020 * sin(dtr(2 * g)), 360)
        let e = 23.439 - 0.00000036 * d
        let ra = fix(rtd(atan2(cos(dtr(e)) * sin(dtr(l)), cos(dtr(l)))) / 15, 24)
        let decl = rtd(asin(sin(dtr(e)) * sin(dtr(l))))
        return (decl, q / 15 - ra)
    }

    /// Hours after local midnight: fajr, sunrise, dhuhr, asr, maghrib, isha.
    static func times(date: Date, lat: Double, lng: Double, tz: TimeZone, hanafi: Bool,
                      fajrAngle: Double = 18, ishaAngle: Double = 18) -> [Double] {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        let c = cal.dateComponents([.year, .month, .day], from: date)
        let jd = julian(c.year!, c.month!, c.day!) - lng / (15 * 24)

        func midDay(_ t: Double) -> Double { fix(12 - sun(jd + t).eqt, 24) }
        func angleTime(_ angle: Double, _ t: Double, ccw: Bool) -> Double {
            let decl = sun(jd + t).decl
            let v = (-sin(dtr(angle)) - sin(dtr(decl)) * sin(dtr(lat))) / (cos(dtr(decl)) * cos(dtr(lat)))
            let span = rtd(acos(max(-1, min(1, v)))) / 15
            return midDay(t) + (ccw ? -span : span)
        }
        func asrTime(_ factor: Double, _ t: Double) -> Double {
            let decl = sun(jd + t).decl
            let angle = -rtd(atan(1 / (factor + tan(dtr(abs(lat - decl))))))
            return angleTime(angle, t, ccw: false)
        }

        let raw = [
            angleTime(fajrAngle, 5.0 / 24, ccw: true),
            angleTime(0.833, 6.0 / 24, ccw: true),
            midDay(12.0 / 24),
            asrTime(hanafi ? 2 : 1, 13.0 / 24),
            angleTime(0.833, 18.0 / 24, ccw: false),
            angleTime(ishaAngle, 18.0 / 24, ccw: false),
        ]
        let offset = Double(tz.secondsFromGMT(for: date)) / 3600 - lng / 15
        return raw.map { $0 + offset }
    }
}
