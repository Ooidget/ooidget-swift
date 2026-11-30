// What swift-types.mjs writes for Tests/types (KitSampleTypes.swift): the JSON a state says, the commands read.
import OoidgetKit
import Testing

@Suite struct KitSampleTypesTests {
    private func state(current: String?, rows: [KitSampleState.RowsItem]) -> KitSampleState {
        KitSampleState(
            title: "T", current: current, page: 2, size: 1.5, dirty: true, view: .list, rows: rows, marks: [1, nil],
            picked: nil, free: ["a": 1], either: "x", repeat: false, await: 3, Double: 4, type: .a)
    }

    @Test func aStateSaysEveryMember() {
        let row = KitSampleState.RowsItem(id: "r", note: nil, kind: .default, cells: [[1, 2]])
        #expect(
            state(current: nil, rows: [row]).json == [
                "title": "T", "current": nil, "page": 2, "size": 1.5, "dirty": true, "view": "list",
                "rows": [["id": "r", "note": nil, "kind": "default", "cells": [[1, 2]]]], "marks": [1, nil],
                "picked": nil, "free": ["a": 1], "either": "x", "repeat": false, "await": 3, "Double": 4, "type": "a",
            ])
        #expect(state(current: "c", rows: []).json["current"] == "c")
    }

    @Test func aMemberNotRequiredIsLeftOut() {
        let row = KitSampleState.RowsItem(id: "r", note: "n")
        #expect(row.json == ["id": "r", "note": "n"])
        #expect(KitSampleState.Picked(members: "m").json == ["members": "m"])
    }

    @Test func commandsAreReadWithTheirParameters() {
        #expect(KitSampleCommand("select", ["id": "a", "at": 3]) == .select(id: "a", at: 3))
        #expect(KitSampleCommand("select", ["id": "a", "at": 3.5]) == .select(id: "a", at: nil))
        #expect(KitSampleCommand("mode", ["params": "grid"]) == .mode(params: .grid, extra: nil))
        #expect(KitSampleCommand("seek", 0.5) == .seek(0.5))
        #expect(KitSampleCommand("save", [:]) == .save)
        #expect(KitSampleCommand("default", [:]) == .default)
        #expect(KitSampleCommand("row.remove", [:]) == .rowRemove)
    }

    @Test func aRequiredParameterMayBeNullOnlyWhenItsSchemaSaysSo() {
        #expect(KitSampleCommand("goto", ["page": 2, "mark": nil]) == .goto(page: 2, mark: nil))
        #expect(KitSampleCommand("goto", ["page": 2, "mark": "m"]) == .goto(page: 2, mark: "m"))
        #expect(KitSampleCommand("goto", ["page": 2]) == nil)
        #expect(KitSampleCommand("goto", ["page": 2, "mark": 1]) == nil)
        #expect(KitSampleCommand("goto", ["page": nil, "mark": nil]) == nil)
        #expect(KitSampleCommand("count", 7) == .count(7))
        #expect(KitSampleCommand("count", 7.5) == nil)
    }

    @Test func anUndeclaredOrIncompleteCommandIsNone() {
        #expect(KitSampleCommand("sav", [:]) == nil)
        #expect(KitSampleCommand("window.close", [:]) == nil)
        #expect(KitSampleCommand("select", [:]) == nil)
        #expect(KitSampleCommand("mode", ["params": "table"]) == nil)
        #expect(KitSampleCommand("seek", "x") == nil)
    }
}
