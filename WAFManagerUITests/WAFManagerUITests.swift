//
//  WAFManagerUITests.swift
//  WAFManagerUITests
//
//  Created by Blaine Wilson on 11/15/26.
//

import XCTest

final class WAFManagerUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    private func launchApp(suiteID: String, resetFixtures: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["WAFM_TEST_SUITE_ID"] = suiteID
        app.launchEnvironment["WAFM_RESET_FIXTURES"] = resetFixtures ? "1" : "0"
        app.launch()
        return app
    }

    private func addConnection(
        app: XCUIApplication,
        name: String,
        apiID: String,
        apiKey: String
    ) {
        app.buttons["apiKeys.add"].tap()
        let nameField = app.textFields["add.name"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 2))
        nameField.tap()
        nameField.typeText(name)

        let idField = app.textFields["add.apiID"]
        idField.tap()
        idField.typeText(apiID)

        let keyField = app.secureTextFields["add.apiKey"]
        keyField.tap()
        keyField.typeText(apiKey)

        app.buttons["add.test"].tap()
        XCTAssertTrue(app.staticTexts["Connection successful."].waitForExistence(timeout: 3))

        app.buttons["add.save"].tap()
    }

    @MainActor
    func testExample() throws {
        let suiteID = "ui.example.\(UUID().uuidString)"
        let app = launchApp(suiteID: suiteID)

        addConnection(app: app, name: "Primary", apiID: "id-primary", apiKey: "key-primary")

        XCTAssertTrue(app.staticTexts["API ID: id-primary"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.staticTexts["key-primary"].exists)
        XCTAssertTrue(app.staticTexts["Active"].exists)

        app.buttons["Manage"].tap()
        XCTAssertTrue(app.buttons["manage.save"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.secureTextFields["API Key"].exists)

        app.buttons["manage.replace"].tap()
        XCTAssertTrue(app.secureTextFields["replace.apiKey"].waitForExistence(timeout: 2))
        app.secureTextFields["replace.apiKey"].tap()
        app.secureTextFields["replace.apiKey"].typeText("replacement-key")
        app.buttons["replace.cancel"].tap()
        XCTAssertTrue(app.buttons["manage.save"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testActivationEditingDeletionAndNavigation() throws {
        let suiteID = "ui.activation.\(UUID().uuidString)"
        let app = launchApp(suiteID: suiteID)

        addConnection(app: app, name: "Primary", apiID: "id-1", apiKey: "key-1")
        addConnection(app: app, name: "Secondary", apiID: "id-2", apiKey: "key-2")

        XCTAssertTrue(app.buttons["Make Active"].waitForExistence(timeout: 2))
        app.buttons["Make Active"].tap()
        app.buttons["nav.wafManager"].tap()
        XCTAssertTrue(app.staticTexts["Secondary"].waitForExistence(timeout: 3))
        app.buttons["nav.apiKeys"].tap()

        app.buttons["Manage"].firstMatch.tap()
        let manageName = app.textFields["manage.name"]
        XCTAssertTrue(manageName.waitForExistence(timeout: 2))
        manageName.tap()
        manageName.clearAndEnterText(text: "Primary Renamed")
        app.buttons["manage.save"].tap()
        XCTAssertTrue(app.staticTexts["Primary Renamed"].waitForExistence(timeout: 2))

        app.buttons["Manage"].firstMatch.tap()
        app.buttons["manage.delete"].tap()
        app.alerts["Delete API Key"].buttons["Delete"].tap()
        XCTAssertFalse(app.staticTexts["Primary Renamed"].exists)

        app.buttons["nav.wafManager"].tap()
        XCTAssertTrue(app.staticTexts["No Active Connection"].waitForExistence(timeout: 2) || app.staticTexts["Secondary"].waitForExistence(timeout: 2))

        app.buttons["nav.apiKeys"].tap()
        XCTAssertTrue(app.buttons["apiKeys.add"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testActiveConnectionRestoresAfterRelaunch() throws {
        let suiteID = "ui.restore.\(UUID().uuidString)"
        var app = launchApp(suiteID: suiteID)

        addConnection(app: app, name: "Primary", apiID: "id-1", apiKey: "key-1")
        addConnection(app: app, name: "Secondary", apiID: "id-2", apiKey: "key-2")

        XCTAssertTrue(app.buttons["Make Active"].waitForExistence(timeout: 2))
        app.buttons["Make Active"].tap()
        app.buttons["nav.wafManager"].tap()
        XCTAssertTrue(app.staticTexts["Secondary"].waitForExistence(timeout: 2))

        app.terminate()

        app = launchApp(suiteID: suiteID, resetFixtures: false)
        XCTAssertTrue(app.staticTexts["Secondary"].waitForExistence(timeout: 2))
    }

    @MainActor
    func testAccountOpensFixtureSitesList() throws {
        let suiteID = "ui.sites.\(UUID().uuidString)"
        let app = launchApp(suiteID: suiteID)

        addConnection(app: app, name: "Primary", apiID: "id-sites", apiKey: "key-sites")
        app.buttons["nav.wafManager"].tap()

        let accountButton = app.buttons["accounts.open.1000"]
        XCTAssertTrue(accountButton.waitForExistence(timeout: 3))
        accountButton.tap()

        XCTAssertTrue(app.staticTexts["alpha.example.test"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["2 sites"].exists)
    }

    @MainActor
    func testSiteManagementDataCenterNavigationPreservesSitesSearch() throws {
        let suiteID = "ui.data-centers.\(UUID().uuidString)"
        let app = launchApp(suiteID: suiteID)

        addConnection(app: app, name: "Primary", apiID: "id-sites", apiKey: "key-sites")
        app.buttons["nav.wafManager"].tap()
        let accountButton = app.buttons["accounts.open.1000"]
        XCTAssertTrue(accountButton.waitForExistence(timeout: 3))
        accountButton.tap()

        let searchField = app.textFields["sites.search"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 3))
        searchField.tap()
        searchField.typeText("alpha")
        app.buttons["Return"].tap()
        let siteRow = app.buttons["sites.row.5001"]
        XCTAssertTrue(siteRow.waitForExistence(timeout: 3))
        siteRow.tap()

        XCTAssertTrue(app.staticTexts["siteManagement.siteID"].waitForExistence(timeout: 3))
        app.buttons["siteManagement.DataCenter"].tap()
        XCTAssertTrue(app.staticTexts["dataCenter.heading"].waitForExistence(timeout: 3))
        app.swipeUp()
        app.swipeUp()
        app.swipeUp()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "198.51.100.20")).firstMatch.exists)

        app.buttons["alpha.example.test"].tap()
        XCTAssertTrue(app.buttons["siteManagement.DataCenter"].waitForExistence(timeout: 3))
        app.buttons["Primary Account"].tap()
        XCTAssertTrue(searchField.waitForExistence(timeout: 3))
        XCTAssertEqual(searchField.value as? String, "alpha")
        XCTAssertTrue(app.buttons["sites.row.5001"].exists)
        XCTAssertFalse(app.buttons["sites.row.5002"].exists)
    }

    @MainActor
    func testLaunchPerformance() throws {
        // This measures how long it takes to launch your application.
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}

private extension XCUIElement {
    func clearAndEnterText(text: String) {
        guard let stringValue = value as? String else {
            tap()
            typeText(text)
            return
        }

        tap()
        let deleteString = String(repeating: XCUIKeyboardKey.delete.rawValue, count: stringValue.count)
        typeText(deleteString)
        typeText(text)
    }
}
