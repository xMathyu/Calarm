//
//  EngagementPlannerTests.swift
//  CalarmTests
//
//  Los avisos de «Eventos próximos y consejos» solo pueden llegar a quien lleva
//  tiempo sin abrir la app, como mucho uno por día, y la víspera de lo que
//  anuncian.
//

import Foundation
import Testing
@testable import Calarm

struct EngagementPlannerTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Lima")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        // Diciembre de 2026: el 21 es lunes.
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func event(_ id: String, at start: Date) -> EngagementPlanner.Event {
        .init(id: id, start: start, title: "Mañana: \(id)", body: "", route: .calendar)
    }

    private func tip(_ id: String) -> EngagementPlanner.Tip {
        .init(id: id, title: id, body: "", route: .alarms)
    }

    private func plan(
        now: Date,
        lastActive: Date? = nil,
        events: [EngagementPlanner.Event] = [],
        tips: [EngagementPlanner.Tip] = []
    ) -> [PlannedNudge] {
        EngagementPlanner.plan(
            now: now, lastActive: lastActive ?? now, events: events, tips: tips, calendar: calendar
        )
    }

    @Test func eventNudgeGoesOutTheEveningBefore() {
        let nudges = plan(now: date(21, 9), events: [event("dentista", at: date(23, 10))])
        #expect(nudges.map(\.id) == ["event.dentista"])
        #expect(nudges.first?.fireDate == date(22, 20))
    }

    /// Abrió la app esta mañana: la víspera de esta noche llega demasiado pronto.
    @Test func noNudgeRightAfterUsingTheApp() {
        let nudges = plan(now: date(21, 9), events: [event("mañana", at: date(22, 10))])
        #expect(nudges.isEmpty)
    }

    @Test func atMostOneNudgePerDay() {
        let nudges = plan(
            now: date(21, 9),
            events: [event("a", at: date(23, 9)), event("b", at: date(23, 17))],
            tips: [tip("siri")]
        )
        #expect(nudges.filter { calendar.isDate($0.fireDate, inSameDayAs: date(22, 0)) }.count == 1)
        #expect(nudges.first?.id == "event.a")
    }

    @Test func tipsFollowDaysWithoutOpeningTheApp() {
        let nudges = plan(now: date(21, 9), tips: [tip("uno"), tip("dos"), tip("tres"), tip("cuatro")])
        #expect(nudges.map(\.id) == ["tip.uno", "tip.dos", "tip.tres"])
        #expect(nudges.map(\.fireDate) == [date(24, 19), date(28, 19), calendar.date(byAdding: .day, value: 14, to: date(21, 19))!])
    }

    /// Un evento ocupa el día: la idea de ese día no sale.
    @Test func eventWinsOverTipOnTheSameDay() {
        let nudges = plan(now: date(21, 9), events: [event("cine", at: date(25, 21))], tips: [tip("siri")])
        #expect(nudges.map(\.id) == ["event.cine", "tip.siri"])
        #expect(nudges.last?.fireDate == date(28, 19))
    }

    @Test func capsTotalAndEventNudges() {
        let events = (22...31).map { event("e\($0)", at: date($0, 12)) }
        let nudges = plan(now: date(20, 9), events: events, tips: [tip("a"), tip("b"), tip("c")])
        #expect(nudges.filter { $0.kind == .event }.count == EngagementPlanner.maxEventNudges)
        #expect(nudges.count <= EngagementPlanner.maxNudges)
    }

    @Test func pastAndFarEventsAreIgnored() {
        let nudges = plan(
            now: date(21, 9),
            events: [event("ayer", at: date(20, 10)), event("lejos", at: calendar.date(byAdding: .day, value: 40, to: date(21, 9))!)]
        )
        #expect(nudges.isEmpty)
    }

    /// La reprogramación en segundo plano no cuenta como uso: lo que vale es la
    /// última vez que la persona abrió la app.
    @Test func quietPeriodCountsFromLastActive() {
        let nudges = plan(now: date(22, 5), lastActive: date(21, 9), events: [event("x", at: date(23, 10))])
        #expect(nudges.map(\.fireDate) == [date(22, 20)])
    }

    @Test func shownTipsAreSkippedUntilAllWereShown() {
        let tips = [tip("a"), tip("b")]
        #expect(EngagementPlanner.pendingTips(tips, shown: ["a"]).map(\.id) == ["b"])
        #expect(EngagementPlanner.pendingTips(tips, shown: ["a", "b"]).map(\.id) == ["a", "b"])
    }
}
