import Testing
import ThermoPeekCore
@testable import ThermoPeek

@MainActor
@Suite struct MenuBarTests {
    @Test func cpuAloneNeedsNoLabel() {
        let model = makeModel()
        model.receive(Snapshot(cpu: 52, gpu: 47))
        let content = MenuBarContent(model: model)
        #expect(content.items.map(\.text) == ["52°"])
        #expect(content.items.map(\.label) == [nil])
        #expect(content.glyph == .cool)
    }

    @Test func followsTheUnit() {
        let model = makeModel()
        model.receive(Snapshot(cpu: 50))
        model.settings.unit = .fahrenheit
        let content = MenuBarContent(model: model)
        #expect(content.items.map(\.text) == ["122°"])
        #expect(content.description.contains("122°"))
    }

    @Test func temperatureAndLoadAreBothLabelledCPU() {
        let model = makeModel(pins: [.cpu, .cpuLoad])
        model.receive(Snapshot(cpu: 52, cpuLoad: 0.12))
        let items = MenuBarContent(model: model).items
        #expect(items.map(\.metric) == [.cpu, .cpuLoad])
        #expect(items.map(\.label) == ["CPU", "CPU"])
        #expect(items.map(\.text) == ["52°", "12%"])
    }

    /// Both items carry the same label, so the kept space must not leak from one to the other.
    @Test func keptSpaceBelongsToTheMetric() {
        let model = makeModel(pins: [.cpu, .cpuLoad])
        model.receive(Snapshot(cpu: 101, cpuLoad: 0.97))
        let first = MenuBarContent(model: model)
        #expect(first.items.map(\.room) == ["000°", "00%"])
        model.receive(Snapshot(cpu: 98, cpuLoad: 0.97))
        let second = MenuBarContent(model: model, previous: first)
        #expect(second.items.map(\.room) == ["000°", "00%"])
        model.receive(Snapshot(cpu: 94, cpuLoad: 0.97))
        #expect(MenuBarContent(model: model, previous: second).items.map(\.room) == ["00°", "00%"])
    }

    @Test func silentSensorKeepsItsPlaceWithADash() {
        let model = makeModel(pins: [.cpu, .gpu, .ssd])
        model.receive(Snapshot(cpu: 52, gpu: 47))
        let before = MenuBarContent(model: model)
        model.receive(Snapshot(cpu: 52))
        let after = MenuBarContent(model: model, previous: before)
        #expect(model.rows == [.gpu], "the SSD never reported and stays hidden")
        #expect(after.items.map(\.metric) == [.cpu, .gpu])
        #expect(after.items.map(\.text) == ["52°", nil])
        #expect(MenuBarImage.make(after).size == MenuBarImage.make(before).size)
        #expect(after.description.contains("no reading"))
    }

    @Test func widthStaysPutWhenTheColourAppears() {
        let model = makeModel()
        var content: MenuBarContent?
        let widths = [9.0, 52, 79, 81, 96].map { celsius in
            model.receive(Snapshot(cpu: celsius))
            content = MenuBarContent(model: model, previous: content)
            return MenuBarImage.make(content!).size.width
        }
        #expect(Set(widths).count == 1, "\(widths)")
    }

    @Test func onlyHotValuesAreColoured() {
        let model = makeModel(pins: [.cpu, .cpuLoad])
        model.receive(Snapshot(cpu: 70, cpuLoad: 1))
        #expect(MenuBarContent(model: model).items.map(\.alert) == [nil, nil])
        #expect(MenuBarImage.make(MenuBarContent(model: model)).isTemplate)
        model.receive(Snapshot(cpu: 96, cpuLoad: 1))
        #expect(MenuBarContent(model: model).items.map(\.alert) == [.critical, nil])
        #expect(!MenuBarImage.make(MenuBarContent(model: model)).isTemplate)
    }

    @Test func withNothingPinnedTheGlyphSpeaksForTheCPU() {
        let model = makeModel(pins: [])
        model.receive(Snapshot(cpu: 96))
        let content = MenuBarContent(model: model)
        #expect(content.items.isEmpty)
        #expect(content.glyph == .critical)
        #expect(content.description.contains("96°, Very hot"))
    }
}

@MainActor
@Suite struct PinTests {
    private let all = Snapshot(cpu: 50, gpu: 40, ssd: 30, battery: 30, cpuLoad: 0.1, memory: 0.5)

    @Test func threeAtMost() {
        let model = makeModel(pins: [.cpu, .gpu])
        model.receive(all)
        model.togglePin(.ssd)
        #expect(!model.canPinMore)
        model.togglePin(.memory)
        #expect(model.settings.pins == [.cpu, .gpu, .ssd])
        model.togglePin(.gpu)
        #expect(model.canPinMore)
        model.togglePin(.memory)
        #expect(model.settings.pins == [.cpu, .ssd, .memory])
    }

    /// The user cannot unpin a row that is not there, so it must not block the others.
    @Test func hiddenPinsGiveWay() {
        let model = makeModel(pins: [.cpu, .fan, .battery])
        model.receive(Snapshot(cpu: 50, gpu: 40))
        #expect(model.canPinMore)
        model.togglePin(.gpu)
        #expect(model.settings.pins == [.cpu, .gpu])
    }
}
