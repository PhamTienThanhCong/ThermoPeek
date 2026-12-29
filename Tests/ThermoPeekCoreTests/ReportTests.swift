import Foundation
import Testing
@testable import ThermoPeekCore

struct ReportTests {
    @Test func namesTheTableAndListsEverySensor() {
        let hardware = FakeHardware(["Tp01": 50, "Tp02": 70, "TH0x": 36, "FNum": 1, "F0Ac": 1200, "PSTR": 9])
        let report = SensorReport.text(hardware: hardware, brand: "Apple M4", model: "Mac16,12", system: "26.6 (X)")
        for expected in ["Chip: Apple M4", "Model: Mac16,12", "macOS: 26.6 (X)", "cpu: 50.0 from table \"M4\"",
                         "gpu: nothing plausible", "fans: 1200.0", "SMC: 6 keys", "Tp02=70.0", "F0Ac=1200.0"] {
            #expect(report.contains(expected), "missing: \(expected)")
        }
        #expect(!report.contains("PSTR"))
    }

    @Test func namesTheFallback() {
        let report = SensorReport.text(hardware: FakeHardware(["Tp77": 50]), brand: "Apple M9", model: "?", system: "?")
        #expect(report.contains("cpu: 50.0 from fallback, all keys starting with Tp, Te"))
    }

    @Test func realReportHoldsNothingPersonal() async {
        let report = await SensorReport.text()
        #expect(report.contains("macOS: "))
        let host = ProcessInfo.processInfo.hostName.split(separator: ".").first.map(String.init) ?? ""
        for secret in [NSUserName(), NSFullUserName(), host] where secret.count > 3 {
            #expect(!report.localizedCaseInsensitiveContains(secret))
        }
    }
}
