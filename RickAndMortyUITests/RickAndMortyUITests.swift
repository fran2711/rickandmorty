//
//  RickAndMortyUITests.swift
//  RickAndMortyUITests
//
//  Created by Francisco Lucena on 23/4/24.
//

import XCTest

/// Black-box UI tests. The app is launched with `-ui-testing`, which swaps the network
/// for a bundled fixture (see `UITestingHTTPClient`), so these tests never depend on the real API.
/// UI tests still require XCTest (Swift Testing does not drive XCUIApplication).
final class RickAndMortyUITests: XCTestCase {
    /// Must match `UITestingHTTPClient.launchArgument` in the app target.
    private static let uiTestingArgument = "-ui-testing"
    private static let timeout: TimeInterval = 5

    private var app: XCUIApplication!

    @MainActor
    override func setUp() async throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = [Self.uiTestingArgument]
        app.launch()
    }

    @MainActor
    func testLaunchShowsSearchField() {
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: Self.timeout))
    }

    @MainActor
    func testSearchShowsOnlyMatchingCharacters() {
        search("Smith")

        XCTAssertTrue(app.staticTexts["Morty Smith"].waitForExistence(timeout: Self.timeout))
        XCTAssertTrue(app.staticTexts["Summer Smith"].exists)
        XCTAssertFalse(app.staticTexts["Rick Sanchez"].exists)
    }

    /// The fixture serves pages of 2, so "i" (4 matches) needs a second page.
    @MainActor
    func testReachingTheEndOfTheListLoadsTheNextPage() {
        search("i")

        XCTAssertTrue(app.staticTexts["Rick Sanchez"].waitForExistence(timeout: Self.timeout))
        XCTAssertTrue(app.staticTexts["Adjudicator Rick"].waitForExistence(timeout: Self.timeout))
        XCTAssertTrue(app.staticTexts["Summer Smith"].exists)
    }

    /// Typing over existing results must not swap the list for a spinner on every keystroke.
    @MainActor
    func testTypingOverResultsKeepsTheListOnScreen() {
        search("S")
        XCTAssertTrue(app.staticTexts["Summer Smith"].waitForExistence(timeout: Self.timeout))

        for letter in ["m", "i", "t", "h"] {
            app.searchFields.firstMatch.typeText(letter)
            XCTAssertGreaterThan(app.cells.count, 0, "The list disappeared after typing '\(letter)'")
        }

        XCTAssertTrue(app.staticTexts["Morty Smith"].waitForExistence(timeout: Self.timeout))
        XCTAssertFalse(app.staticTexts["Rick Sanchez"].exists)
    }

    @MainActor
    func testSelectingACharacterOpensItsDetail() {
        search("Rick")

        let rickRow = app.cells.containing(.staticText, identifier: "Rick Sanchez").firstMatch
        XCTAssertTrue(rickRow.waitForExistence(timeout: Self.timeout))
        rickRow.tap()

        assertDetailField("detail.species", contains: "Human")
        assertDetailField("detail.gender", contains: "Male")
        assertDetailField("detail.origin", contains: "Earth (C-137)")
        assertDetailField("detail.location", contains: "Citadel of Ricks")
        // 3 episodes only exists in the fixture (the real API returns 51): proves no network was used.
        assertDetailField("detail.episodes", contains: "3")
    }

    @MainActor
    func testSearchWithoutMatchesShowsNoResults() {
        search("zzzz")

        let emptyState = app.staticTexts.containing(NSPredicate(format: "label CONTAINS[c] %@", "zzzz")).firstMatch
        XCTAssertTrue(emptyState.waitForExistence(timeout: Self.timeout))
        XCTAssertEqual(app.cells.count, 0)
    }

    /// A `LabeledContent` row is exposed as one accessibility element; its text may live
    /// in the label or the value depending on the OS version, so both are checked.
    @MainActor
    private func assertDetailField(_ identifier: String, contains expected: String, file: StaticString = #filePath, line: UInt = #line) {
        let field = app.descendants(matching: .any)[identifier].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: Self.timeout), "Missing \(identifier)", file: file, line: line)
        let text = "\(field.label) \(field.value as? String ?? "")"
        XCTAssertTrue(text.contains(expected), "\(identifier) is '\(text)', expected '\(expected)'", file: file, line: line)
    }

    @MainActor
    private func search(_ text: String) {
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: Self.timeout))
        searchField.tap()
        searchField.typeText(text)
    }
}
