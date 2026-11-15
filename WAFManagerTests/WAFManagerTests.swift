//
//  WAFManagerTests.swift
//  WAFManagerTests
//
//  Created by Blaine Wilson on 11/15/26.
//

import Testing
@testable import WAFManager

struct WAFManagerTests {

    @MainActor
    @Test func firstConnectionBecomesActiveAutomatically() {
        let manager = APIConnectionManager()

        let connection = manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")

        #expect(manager.activeConnectionID == connection.id)
    }

    @MainActor
    @Test func addingAdditionalConnectionsPreservesActiveSelection() {
        let manager = APIConnectionManager()

        let first = manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        _ = manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")

        #expect(manager.activeConnectionID == first.id)
    }

    @MainActor
    @Test func deletingActiveConnectionWithOneRemainingActivatesRemainingConnection() {
        let manager = APIConnectionManager()

        let first = manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let second = manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")

        manager.deleteConnection(id: first.id)

        #expect(manager.activeConnectionID == second.id)
    }

    @MainActor
    @Test func deletingActiveConnectionWithMultipleRemainingClearsActiveSelection() {
        let manager = APIConnectionManager()

        let first = manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        _ = manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")
        _ = manager.addConnection(name: "Tertiary", apiID: "id-3", apiKey: "key-3")

        manager.setActiveConnection(first.id)
        manager.deleteConnection(id: first.id)

        #expect(manager.activeConnectionID == nil)
    }

    @MainActor
    @Test func deletingFinalConnectionClearsActiveSelection() {
        let manager = APIConnectionManager()

        let connection = manager.addConnection(name: "Only", apiID: "id-1", apiKey: "key-1")

        manager.deleteConnection(id: connection.id)

        #expect(manager.activeConnectionID == nil)
    }

    @MainActor
    @Test func deletingInactiveConnectionDoesNotChangeActiveSelection() {
        let manager = APIConnectionManager()

        let first = manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let second = manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")

        manager.deleteConnection(id: second.id)

        #expect(manager.activeConnectionID == first.id)
    }

    @MainActor
    @Test func switchingActiveConnectionResetsAccountSessionToken() {
        let manager = APIConnectionManager()

        let first = manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let second = manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")
        let initialToken = manager.accountSessionToken

        manager.setActiveConnection(second.id)

        #expect(manager.accountSessionToken != initialToken)
        #expect(manager.activeConnectionID == second.id)

        manager.setActiveConnection(first.id)
        #expect(manager.activeConnectionID == first.id)
    }

}
