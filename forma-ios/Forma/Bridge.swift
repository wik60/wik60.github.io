import Foundation
import WebKit
import HealthKit
import UserNotifications
import AVFoundation

/// Most między stroną (JavaScript) a iPhonem.
/// Strona wysyła: window.webkit.messageHandlers.forma.postMessage({id, method, args})
/// Odpowiedź wraca przez: window.__formaResolve(id, wynik)
final class Bridge: NSObject, WKScriptMessageHandler {
    weak var webView: WKWebView?
    private let health = HKHealthStore()
    private var scanner: AnyObject?

    // MARK: - Zapis danych

    private var stateURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("forma.json")
    }

    func loadState() -> String? {
        guard let data = try? Data(contentsOf: stateURL),
              (try? JSONSerialization.jsonObject(with: data)) != nil,
              let text = String(data: data, encoding: .utf8) else { return nil }
        return text
    }

    // MARK: - Wiadomości ze strony

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let method = body["method"] as? String else { return }
        let id = (body["id"] as? NSNumber)?.intValue ?? 0
        let args = body["args"] as? [String: Any] ?? [:]

        switch method {
        case "save":
            if let json = args["json"] as? String, let data = json.data(using: .utf8) {
                try? data.write(to: stateURL, options: .atomic)
            }
            reply(id, true)
        case "healthAuth":
            healthAuth { self.reply(id, $0) }
        case "healthToday":
            healthToday { self.reply(id, $0) }
        case "healthSleep":
            healthSleep(days: (args["days"] as? NSNumber)?.intValue ?? 7) { self.reply(id, $0) }
        case "healthWeights":
            healthWeights(days: (args["days"] as? NSNumber)?.intValue ?? 60) { self.reply(id, $0) }
        case "saveWeight":
            saveWeight((args["kg"] as? NSNumber)?.doubleValue ?? 0) { self.reply(id, $0) }
        case "notify":
            schedule(args["items"] as? [[String: Any]] ?? []) { self.reply(id, $0) }
        case "scanBarcode":
            scanBarcode { self.reply(id, $0) }
        default:
            reply(id, nil)
        }
    }

    private func reply(_ id: Int, _ value: Any?) {
        DispatchQueue.main.async {
            var json = "null"
            let wrapped: [Any] = [value ?? NSNull()]
            if JSONSerialization.isValidJSONObject(wrapped),
               let data = try? JSONSerialization.data(withJSONObject: wrapped),
               let text = String(data: data, encoding: .utf8) {
                json = text
            }
            self.webView?.evaluateJavaScript("window.__formaResolve && window.__formaResolve(\(id), \(json)[0])", completionHandler: nil)
        }
    }

    // MARK: - Apple Zdrowie

    private var readTypes: Set<HKObjectType> {
        var types = Set<HKObjectType>()
        if let t = HKObjectType.quantityType(forIdentifier: .stepCount) { types.insert(t) }
        if let t = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) { types.insert(t) }
        if let t = HKObjectType.quantityType(forIdentifier: .bodyMass) { types.insert(t) }
        if let t = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(t) }
        return types
    }

    private func healthAuth(_ done: @escaping (Bool) -> Void) {
        guard HKHealthStore.isHealthDataAvailable(),
              let mass = HKObjectType.quantityType(forIdentifier: .bodyMass) else { return done(false) }
        health.requestAuthorization(toShare: [mass], read: readTypes) { ok, _ in done(ok) }
    }

    private func sumToday(_ id: HKQuantityTypeIdentifier, unit: HKUnit, _ done: @escaping (Double) -> Void) {
        guard let type = HKQuantityType.quantityType(forIdentifier: id) else { return done(0) }
        let start = Calendar.current.startOfDay(for: Date())
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
            done(stats?.sumQuantity()?.doubleValue(for: unit) ?? 0)
        }
        health.execute(query)
    }

    private func healthToday(_ done: @escaping ([String: Any]) -> Void) {
        sumToday(.stepCount, unit: .count()) { steps in
            self.sumToday(.activeEnergyBurned, unit: .kilocalorie()) { kcal in
                done(["steps": steps, "kcal": kcal])
            }
        }
    }

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = format
        return f
    }

    /// Noce z ostatnich dni: najwcześniejsze zaśnięcie i najpóźniejsza pobudka, pogrupowane po dniu pobudki.
    private func healthSleep(days: Int, _ done: @escaping ([[String: Any]]) -> Void) {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return done([]) }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: [])
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, _ in
            let asleep: Set<Int> = [
                HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
                HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                HKCategoryValueSleepAnalysis.asleepREM.rawValue
            ]
            let dayF = Bridge.formatter("yyyy-MM-dd"), timeF = Bridge.formatter("HH:mm")
            var nights: [String: (Date, Date)] = [:]
            for s in (samples as? [HKCategorySample]) ?? [] where asleep.contains(s.value) {
                let key = dayF.string(from: s.endDate.addingTimeInterval(6 * 3600))
                if let n = nights[key] {
                    nights[key] = (min(n.0, s.startDate), max(n.1, s.endDate))
                } else {
                    nights[key] = (s.startDate, s.endDate)
                }
            }
            let result: [[String: Any]] = nights.keys.sorted().compactMap { key in
                guard let n = nights[key] else { return nil }
                return ["d": key, "bed": timeF.string(from: n.0), "wake": timeF.string(from: n.1)]
            }
            done(result)
        }
        health.execute(query)
    }

    private func healthWeights(days: Int, _ done: @escaping ([[String: Any]]) -> Void) {
        guard let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return done([]) }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: [])
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, _ in
            let dayF = Bridge.formatter("yyyy-MM-dd")
            var byDay: [String: Double] = [:]
            for s in (samples as? [HKQuantitySample]) ?? [] {
                byDay[dayF.string(from: s.startDate)] = s.quantity.doubleValue(for: .gramUnit(with: .kilo))
            }
            done(byDay.keys.sorted().map { ["d": $0, "kg": ((byDay[$0] ?? 0) * 10).rounded() / 10] })
        }
        health.execute(query)
    }

    private func saveWeight(_ kg: Double, _ done: @escaping (Bool) -> Void) {
        guard kg > 0, let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else { return done(false) }
        let quantity = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg)
        let sample = HKQuantitySample(type: type, quantity: quantity, start: Date(), end: Date())
        health.save(sample) { ok, _ in done(ok) }
    }

    // MARK: - Przypomnienia

    private func schedule(_ items: [[String: Any]], _ done: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        if items.isEmpty { return done(true) }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return done(false) }
            let now = Date().timeIntervalSince1970
            for (index, item) in items.prefix(60).enumerated() {
                guard let ts = (item["ts"] as? NSNumber)?.doubleValue, ts / 1000 > now else { continue }
                let content = UNMutableNotificationContent()
                content.title = item["title"] as? String ?? "Forma"
                content.body = item["body"] as? String ?? ""
                content.sound = .default
                let date = Date(timeIntervalSince1970: ts / 1000)
                let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                center.add(UNNotificationRequest(identifier: "forma-\(index)", content: content, trigger: trigger))
            }
            done(true)
        }
    }

    // MARK: - Skaner kodów kreskowych

    private func scanBarcode(_ done: @escaping (Any?) -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                guard granted, var host = self.webView?.window?.rootViewController else { return done(nil) }
                while let presented = host.presentedViewController { host = presented }
                let scanner = BarcodeScanner()
                self.scanner = scanner
                scanner.present(from: host) { code in
                    self.scanner = nil
                    done(code)
                }
            }
        }
    }
}
