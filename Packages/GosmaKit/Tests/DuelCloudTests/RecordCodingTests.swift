import CloudKit
import DuelCore
import Foundation
import Testing
@testable import DuelCloud

struct RecordCodingTests {
    let rules = DuelRules()

    func decode(_ json: String) throws -> Fighter {
        let record = CKRecord(recordType: "Fighter")
        record["payload"] = Data(json.utf8)
        return try RecordCoding.fighter(from: record, rules: rules)
    }

    @Test func `a fighter survives the round trip`() throws {
        let fighter = Fighter(
            name: "Zé da Gosma", look: SlimeLook(color: .sky, hat: .wizard, eyewear: .monocle, neckwear: .bell),
            hits: [Hit(id: "2026-1-2.abc.1", date: .now, damage: 10)], isTracking: true, forfeitedAt: .now, rematch: "GSM23456"
        )
        let record = try RecordCoding.newFighter(fighter, code: "ABCDEF", side: .guest)
        #expect(record.recordID.recordName == "ABCDEF-guest")
        #expect(record.allKeys() == ["payload"])
        #expect(try RecordCoding.fighter(from: record, rules: rules) == fighter)
    }

    @Test func `only the id is essential`() throws {
        let id = UUID()
        let bare = try decode(#"{"id":"\#(id)"}"#)
        #expect(bare == Fighter(id: id, name: "Rival", look: SlimeLook()))
        let wrongTypes = try decode(#"{"id":"\#(id)","name":7,"look":"x","hits":{},"isTracking":"sim","forfeitedAt":[],"rematch":7}"#)
        #expect(wrongTypes == bare)
    }

    @Test(arguments: ["", "[]", "{}", #"{"id":"nope"}"#])
    func `garbage is an error, not a crash`(json: String) {
        #expect(throws: DuelServiceError.self) { try decode(json) }
    }

    @Test func `a record without payload is an error`() {
        #expect(throws: DuelServiceError.self) {
            try RecordCoding.fighter(from: CKRecord(recordType: "Fighter"), rules: rules)
        }
    }

    @Test func `unknown fields and accessories from newer versions are tolerated`() throws {
        let fighter = try decode(#"""
        {"id":"\#(UUID())","name":"Bia","aura":"fogo","look":{"color":"lime","hat":"jetpack","shoes":"boots"}}
        """#)
        #expect(fighter.look == SlimeLook(color: .lime))
    }

    @Test func `bad hits drop out, and the rest are made sane`() throws {
        let fighter = try decode(#"""
        {"id":"\#(UUID())","name":"Bia","hits":[
          {"id":"late","date":20,"damage":10}, {"id":"early","date":10,"damage":-50},
          {"id":"early","date":11,"damage":10}, {"id":"huge","date":30,"damage":99999},
          {"id":"\#(String(repeating: "x", count: 65))","date":1,"damage":10},
          {"id":"no date","damage":10}, 42, null
        ]}
        """#)
        #expect(fighter.hits.map(\.id) == ["early", "late", "huge"])
        #expect(fighter.hits.map(\.damage) == [1, 10, 100])
    }

    @Test(arguments: [
        ("gsm2-3456", "GSM23456"), ("", nil), ("GSM2345", nil), ("GSM2345O", nil), ("GSM23456/../X", nil),
    ] as [(String, String?)])
    func `a rematch is a code that could be real, or nothing`(raw: String, code: String?) throws {
        #expect(try decode(#"{"id":"\#(UUID())","rematch":"\#(raw)"}"#).rematch == code)
    }

    @Test(arguments: ["1e300", "-1e300"])
    func `impossible dates are brought back to ones that can be shown`(date: String) throws {
        let fighter = try decode(#"{"id":"\#(UUID())","forfeitedAt":\#(date),"hits":[{"id":"a","date":\#(date),"damage":10}]}"#)
        for found in [fighter.forfeitedAt, fighter.hits.first?.date] {
            #expect(RecordCoding.plausible.contains(try #require(found)))
        }
    }

    @Test func `a record far bigger than any duel is refused`() {
        let name = String(repeating: "a", count: RecordCoding.maxPayload)
        #expect(throws: DuelServiceError.self) { try decode(#"{"id":"\#(UUID())","name":"\#(name)"}"#) }
    }

    @Test func `the number of hits is capped, keeping the earliest`() throws {
        let hits = (0..<500).reversed().map { #"{"id":"\#($0)","date":\#($0),"damage":1}"# }.joined(separator: ",")
        let fighter = try decode(#"{"id":"\#(UUID())","hits":[\#(hits)]}"#)
        #expect(fighter.hits.count == RecordCoding.maxHits)
        #expect(fighter.hits.first?.id == "0")
    }

    @Test(arguments: [
        ("  Bia  ", "Bia"), ("Bi\u{0}a\n", "Bia"), ("\u{202E}aiB", "aiB"), ("", "Rival"), (" \n ", "Rival"),
        ("Maria Antonieta das Neves", "Maria Antonieta das "), ("👨‍👩‍👧‍👦 família", "👨‍👩‍👧‍👦 família"),
        ("z" + String(repeating: "\u{0301}", count: 5000), "Rival"),
    ])
    func `names are clamped`(raw: String, clean: String) {
        #expect(RecordCoding.cleanName(raw) == clean)
    }

    @Test func `impossible rules are brought back to what the app offers`() throws {
        let duel = CKRecord(recordType: "Duel"), code = "ABCDEF"
        duel["payload"] = Data(#"{"rules":{"maxHealth":999999,"minutesPerHit":0,"damagePerHit":-3},"createdAt":0}"#.utf8)
        let host = try RecordCoding.newFighter(Fighter(name: "Ana", look: SlimeLook()), code: code, side: .host)
        let decoded = try RecordCoding.duel(code: code, duel: duel, host: host, guest: nil)
        #expect(decoded.rules == DuelRules(maxHealth: 200, minutesPerHit: 5, damagePerHit: 10, cooldownMinutes: 30))
        #expect(decoded.rules.hitsToKnockout == 20)
    }
}
