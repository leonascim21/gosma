import Foundation
import Testing
@testable import SlimeSound

struct RecipeTests {
    /// The names the app plays, and how long each may last.
    static let contract: [String: ClosedRange<Double>] = [
        "poke-1": 0.12...0.25, "poke-2": 0.12...0.25, "poke-3": 0.12...0.25, "poke-4": 0.12...0.25,
        "snap-1": 0.3...0.4, "snap-2": 0.3...0.4,
        // The flight lasts 0.42 s, and the leap must be over by then.
        "leap": 0.3...0.41, "thump": 0.13...0.18,
        "splat-1": 0.6...0.8, "splat-2": 0.6...0.8, "splat-3": 0.6...0.8, "splat-big": 1.3...1.5,
        "plop": 0.18...0.25,
        "start": 0.5...0.7, "win": 0.9...1.4, "loss": 0.9...1.4, "draw": 0.9...1.4,
        "dress": 0.1...0.15, "dye": 0.18...0.23, "shuffle": 0.3...0.4, "cheer": 0.3...0.4,
        "click-1": 0.04...0.07, "click-2": 0.04...0.07, "click-3": 0.04...0.07, "tick": 0.03...0.05, "close": 0.05...0.08,
    ]

    private static let rendered = Dictionary(uniqueKeysWithValues: Recipe.all.map { ($0.name, $0.render()) })

    private func samples(_ name: String) throws -> [Double] { try #require(Self.rendered[name]) }

    @Test func `there is one recipe for each sound the app plays`() {
        #expect(Recipe.all.map(\.name).sorted() == Self.contract.keys.sorted())
    }

    @Test(arguments: contract) func `a sound lasts as long as its moment`(name: String, range: ClosedRange<Double>) throws {
        #expect(range.contains(try Double(samples(name).count) / Track.rate))
    }

    @Test(arguments: contract.keys) func `a sound never clips and has no offset`(name: String) throws {
        let samples = try samples(name)
        #expect(try #require(samples.map(abs).max()) <= pow(10, -1.0 / 20))
        #expect(abs(samples.reduce(0, +) / Double(samples.count)) < 0.001)
    }

    @Test(arguments: contract.keys) func `a sound starts and ends without a click`(name: String) throws {
        let samples = try samples(name), edge = Int(0.002 * Track.rate)
        #expect(abs(try #require(samples.first)) < 0.0001)
        #expect(abs(try #require(samples.last)) < 0.0001)
        func jump(_ part: ArraySlice<Double>) -> Double { zip(part, part.dropFirst()).map { abs($1 - $0) }.max() ?? 0 }
        // The onset may be brisk; the end must be silent.
        #expect(jump(samples.prefix(edge)) < 0.05)
        #expect(jump(samples.suffix(edge)) < 0.001)
    }

    @Test(arguments: ["click-1", "click-2", "click-3", "tick", "close"]) func `a button answers at once and stays under a poke`(name: String) throws {
        let samples = try samples(name), peak = try #require(samples.map(abs).max())
        #expect(samples.prefix(Int(0.005 * Track.rate)).contains { abs($0) > peak / 2 })
        #expect(try peak < #require(self.samples("poke-1").map(abs).max()))
    }

    /// The splat starts while the thump still rings, and the plop lands among the droplets.
    @Test(arguments: ["splat-1", "splat-2", "splat-3", "splat-big"]) func `a whole attack fits without clipping`(splat: String) throws {
        var scene = Track(seconds: 2.2)
        for (name, start) in [("leap", 0), ("thump", 0.42), (splat, 0.49), ("plop", 1.08)] {
            var part = Track(seconds: 0)
            part.samples = try samples(name)
            scene.add(part, at: start)
        }
        #expect(try #require(scene.samples.map(abs).max()) < 1)
    }

    @Test func `a sound renders the same every time`() {
        for recipe in Recipe.all { #expect(recipe.render() == Self.rendered[recipe.name]) }
    }

    /// Fails when a recipe changed and the files were not rendered again.
    @Test(arguments: contract.keys) func `the app ships what the recipe renders`(name: String) throws {
        let package = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = package.appending(path: "../../App/Resources/Sounds/\(name).wav").standardizedFileURL
        let shipped = try [UInt8](Data(contentsOf: file)), fresh = try [UInt8](WAV.encode(samples(name)))
        try #require(shipped.count == fresh.count)
        #expect(shipped.prefix(WAV.headerSize) == fresh.prefix(WAV.headerSize))
        func pcm(_ bytes: [UInt8], _ index: Int) -> Int { Int(Int16(truncatingIfNeeded: Int(bytes[index]) | Int(bytes[index + 1]) << 8)) }
        // Another system's math library may round the last bit differently.
        let drift = stride(from: WAV.headerSize, to: fresh.count, by: 2).map { abs(pcm(shipped, $0) - pcm(fresh, $0)) }
        #expect(try #require(drift.max()) <= 2)
    }
}
