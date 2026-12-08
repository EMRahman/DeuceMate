// MatchExporterScoreColumnsTests.swift — the raw-point table's score columns.
//
// The AI coaching export used to give only a server-first point score, so a
// model had to count 0–0 resets to know the games score and could misplace a
// break by a game. The table now carries "Games in Set (Me–Opp)" from Core's
// reconciled `PointMatchScore` (blank when the recorded points can't establish
// it) and a Me–Opp "Point Score". Both stay in the recorder's frame in the
// opponent's export, like the Server and Winner columns. The derivation itself
// is covered by Core's PointGamesScoreTests; these pin the export's wiring and
// wording with synthetic fixtures.
import Foundation
import DeuceMateCore
import Testing
@testable import DeuceMate

struct MatchExporterScoreColumnsTests {

    // MARK: - Fixtures

    /// One game's points in order, each with its server-first pre-point snapshot.
    private func game(
        server: Player,
        winners: [Player],
        setIndex: Int = 0,
        isTiebreak: Bool = false
    ) -> [PointStat] {
        var serverPoints = 0
        var returnerPoints = 0
        return winners.map { winner in
            let point = PointStat(
                setIndex: setIndex,
                server: server,
                winner: winner,
                outcome: .uncategorized,
                gameScoreAtStart: GameScoreSnapshot(
                    server: serverPoints, returner: returnerPoints, isTiebreak: isTiebreak
                )
            )
            if winner == server { serverPoints += 1 } else { returnerPoints += 1 }
            return point
        }
    }

    private func hold(_ server: Player, setIndex: Int = 0) -> [PointStat] {
        game(server: server, winners: Array(repeating: server, count: 4), setIndex: setIndex)
    }

    private func record(setScores: [SetScore], stats: [PointStat],
                        format: MatchFormat = .standard) -> MatchRecord {
        MatchRecord(
            startTime: Date(timeIntervalSince1970: 1_000),
            setScores: setScores,
            stats: stats,
            matchFormat: format
        )
    }

    /// Six holds to 3–3 (the recorder serves the odd games), then the recorder
    /// leads 30–0 on serve in game 7 and is broken, then one point of game 8.
    /// Points 25–30 are game 7; point 27 is played at 30–0; point 31 opens
    /// game 8 at 3–4.
    private func brokenAtThreeAll() -> MatchRecord {
        var stats: [PointStat] = []
        for gameIndex in 0..<6 {
            stats += hold(gameIndex.isMultiple(of: 2) ? .me : .opponent)
        }
        stats += game(server: .me, winners: [.me, .me, .opponent, .opponent, .opponent, .opponent])
        stats += game(server: .opponent, winners: [.opponent])
        return record(setScores: [SetScore(gamesMe: 3, gamesOpponent: 4)], stats: stats)
    }

    /// The raw-point table's rows as cells: [#, Set, Games, Point Score, Server, Winner, …].
    private func rows(_ export: String) -> [[String]] {
        export.split(separator: "\n")
            .filter { $0.range(of: #"^\| \d+ \|"#, options: .regularExpression) != nil }
            .map { line in
                line.split(separator: "|", omittingEmptySubsequences: false)
                    .dropFirst()
                    .dropLast()
                    .map { $0.trimmingCharacters(in: .whitespaces) }
            }
    }

    private func games(_ row: [String]) -> String { row[2] }
    private func pointScore(_ row: [String]) -> String { row[3] }
    private func server(_ row: [String]) -> String { row[4] }

    // MARK: - Recorder's export

    @Test func headerNamesBothScoreColumnsInMeOppOrder() {
        let export = MatchExporter.fullExport(for: brokenAtThreeAll())
        #expect(export.contains("| # | Set | Games in Set (Me–Opp) | Point Score (Me–Opp) | Server | Winner |"))
        #expect(!export.contains("Game Score"))
        #expect(export.contains("Both read Me–Opp, whoever is serving."))
    }

    @Test func breakAtThreeAllShowsTheRunningGamesScore() throws {
        let record = brokenAtThreeAll()
        for export in [MatchExporter.fullExport(for: record), MatchExporter.aiPromptExport(for: record)] {
            let table = rows(export)
            try #require(table.count == 31)

            #expect(games(table[0]) == "0–0")
            #expect(games(table[4]) == "1–0")   // first point of game 2
            for row in table[24...29] {         // game 7, all six points
                #expect(games(row) == "3–3")
            }
            #expect(pointScore(table[26]) == "30–0")
            #expect(server(table[26]) == "Me")
            #expect(games(table[30]) == "3–4")  // first point after the break
            #expect(pointScore(table[30]) == "0–0")
        }
    }

    @Test func pointScoreReadsMeOppWhenTheOpponentServes() throws {
        let table = rows(MatchExporter.fullExport(for: brokenAtThreeAll()))
        try #require(table.count == 31)
        // Game 2: the opponent serves and leads 15–0, which is 0–15 Me–Opp.
        #expect(server(table[5]) == "Opp")
        #expect(pointScore(table[5]) == "0–15")
        // Game 7 at 30–40 down on the recorder's serve.
        #expect(pointScore(table[29]) == "30–40")
    }

    // MARK: - Unestablished games

    @Test func recordingResumedAtAGameBoundaryLeavesGamesBlank() throws {
        // Entered manually at 2–2 and resumed on the Watch: the first recorded
        // point really is a 0–0 game score, so a naive count would print 0–0
        // here instead of 2–2. The recorded points add up to 1–0, not the
        // stored 3–2, so the set can't be established and the column is blank.
        let stats = hold(.me) + game(server: .opponent, winners: [.me])
        let record = record(setScores: [SetScore(gamesMe: 3, gamesOpponent: 2)], stats: stats)

        let table = rows(MatchExporter.fullExport(for: record))
        try #require(table.count == 5)
        for row in table {
            #expect(games(row) == "")
        }
        #expect(pointScore(table[0]) == "0–0")
        #expect(pointScore(table[4]) == "0–0")
    }

    // MARK: - Tiebreaks

    @Test func tiebreakPointsKeepTheGamesScoreAndAreMarked() throws {
        var stats: [PointStat] = []
        for gameIndex in 0..<12 {
            stats += hold(gameIndex.isMultiple(of: 2) ? .me : .opponent)
        }
        stats += game(server: .me, winners: [.me], isTiebreak: true)
        // Second tiebreak point: the opponent serves at 0–1 server-first.
        stats.append(PointStat(
            setIndex: 0, server: .opponent, winner: .me, outcome: .uncategorized,
            gameScoreAtStart: GameScoreSnapshot(server: 0, returner: 1, isTiebreak: true)
        ))
        let record = record(
            setScores: [SetScore(gamesMe: 6, gamesOpponent: 6, isTieBreak: true,
                                 tieBreakPointsMe: 2, tieBreakPointsOpponent: 0)],
            stats: stats
        )

        let table = rows(MatchExporter.fullExport(for: record))
        try #require(table.count == 50)
        #expect(games(table[48]) == "6–6")
        #expect(pointScore(table[48]) == "0–0 TB")
        #expect(games(table[49]) == "6–6")
        #expect(pointScore(table[49]) == "1–0 TB")
    }

    @Test func decidingSuperTiebreakHasNoGamesButIsMarked() throws {
        let stats = [PointStat(
            setIndex: 2, server: .opponent, winner: .opponent, outcome: .uncategorized,
            gameScoreAtStart: GameScoreSnapshot(server: 3, returner: 1, isTiebreak: true)
        )]
        let record = record(
            setScores: [SetScore(gamesMe: 6, gamesOpponent: 4), SetScore(gamesMe: 4, gamesOpponent: 6),
                        SetScore(isTieBreak: true, tieBreakPointsMe: 1, tieBreakPointsOpponent: 4)],
            stats: stats
        )

        let table = rows(MatchExporter.fullExport(for: record))
        try #require(table.count == 1)
        #expect(games(table[0]) == "")
        #expect(pointScore(table[0]) == "1–3 TB")
    }

    // MARK: - Opponent's export

    @Test func opponentExportKeepsBothScoresInTheRecordersFrame() throws {
        let record = brokenAtThreeAll()
        for export in [MatchExporter.fullExport(for: record, focal: .opponent),
                       MatchExporter.aiPromptExport(for: record, focal: .opponent)] {
            let table = rows(export)
            try #require(table.count == 31)
            #expect(games(table[30]) == "3–4")       // not silently flipped to 4–3
            #expect(pointScore(table[26]) == "30–0") // the recorder still leads
            #expect(server(table[26]) == "Me")
            #expect(export.contains("| Games in Set (Me–Opp) | Point Score (Me–Opp) |"))
            // The note names the score columns and the reader-framed set scores.
            #expect(export.contains("including Games in Set and Point Score, which therefore list your opponent's score first."))
            #expect(export.contains("Set-by-Set Scores above list yours first."))
        }
    }

    @Test func opponentSetBySetScoresStayReaderFramed() {
        // The deliberate contrast the opponent note explains: the set score
        // reads from the reader's side (4–3) while the table reads 3–4.
        let export = MatchExporter.fullExport(for: brokenAtThreeAll(), focal: .opponent)
        let setLine = export.split(separator: "\n").first { $0.hasPrefix("Set 1:") }
        #expect(setLine?.hasSuffix("4–3") == true)
    }
}
