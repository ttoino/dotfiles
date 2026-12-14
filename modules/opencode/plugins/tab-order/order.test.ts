import assert from "node:assert/strict";
import { test } from "node:test";
import { plan, rank, type Tab } from "./order.ts";

const tab = (sessionID: string, state: Partial<Tab> = {}): Tab => ({
    sessionID,
    active: false,
    busy: false,
    attention: false,
    ...state,
});

// Applies a plan the way the TUI does, then plans again, which must be a no-op
function run(tabs: Tab[], previous = new Map<string, number>()) {
    const result = plan(tabs, previous);
    const order = tabs.map((t) => t.sessionID);
    for (const move of result.moves) {
        order.splice(order.indexOf(move.sessionID), 1);
        order.splice(move.index, 0, move.sessionID);
    }
    const byID = new Map(tabs.map((t) => [t.sessionID, t]));
    const again = plan(
        order.map((id) => byID.get(id)!),
        result.ranks,
    );
    assert.deepEqual(again.moves, [], "a second pass moves nothing");
    return { order, ranks: result.ranks };
}

test("ranks by the first matching class", () => {
    assert.equal(rank(tab("a")), 4);
    assert.equal(rank(tab("a", { busy: true })), 3);
    assert.equal(rank(tab("a", { unread: "activity" })), 2);
    assert.equal(rank(tab("a", { unread: "error" })), 1);
    assert.equal(rank(tab("a", { attention: true, busy: true })), 0);
});

test("startup groups by class and keeps the order within each", () => {
    const { order } = run([
        tab("a"),
        tab("b", { busy: true }),
        tab("c"),
        tab("d", { attention: true }),
        tab("e", { busy: true }),
    ]);
    assert.deepEqual(order, ["d", "b", "e", "a", "c"]);
});

test("a tab that changes class goes to the end of its new class", () => {
    const first = run([
        tab("a", { busy: true }),
        tab("b", { busy: true }),
        tab("c"),
        tab("d"),
    ]);
    assert.deepEqual(first.order, ["a", "b", "c", "d"]);
    // d gets a prompt: it joins busy after a and b
    const second = run(
        [
            tab("a", { busy: true }),
            tab("b", { busy: true }),
            tab("c"),
            tab("d", { busy: true }),
        ],
        first.ranks,
    );
    assert.deepEqual(second.order, ["a", "b", "d", "c"]);
    // a finishes unread: it moves up, alone in its class
    const third = run(
        [
            tab("a", { unread: "activity" }),
            tab("b", { busy: true }),
            tab("d", { busy: true }),
            tab("c"),
        ],
        second.ranks,
    );
    assert.deepEqual(third.order, ["a", "b", "d", "c"]);
    // b finishes idle: it goes after c, the end of idle
    const fourth = run(
        [
            tab("a", { unread: "activity" }),
            tab("b"),
            tab("d", { busy: true }),
            tab("c"),
        ],
        third.ranks,
    );
    assert.deepEqual(fourth.order, ["a", "d", "c", "b"]);
});

test("the active tab moves up at once but drops only after it's left", () => {
    const first = run([tab("a", { busy: true }), tab("b", { active: true })]);
    assert.deepEqual(first.order, ["a", "b"]);
    // A prompt in the active tab makes it busy: it moves up right away
    const second = run(
        [tab("a", { busy: true }), tab("b", { active: true, busy: true })],
        first.ranks,
    );
    assert.deepEqual(second.order, ["a", "b"]);
    const third = run(
        [tab("a"), tab("b", { active: true, busy: true })],
        second.ranks,
    );
    assert.deepEqual(third.order, ["b", "a"]);
    // b finishes while it's open: it stays first
    const fourth = run([tab("b", { active: true }), tab("a")], third.ranks);
    assert.deepEqual(fourth.order, ["b", "a"]);
    // Leaving it lets it drop to the end of idle
    const fifth = run([tab("b"), tab("a", { active: true })], fourth.ranks);
    assert.deepEqual(fifth.order, ["a", "b"]);
});

test("new and closed tabs", () => {
    const first = run([tab("a", { busy: true }), tab("b")]);
    // A new busy tab opened at the end joins busy; closed tabs are forgotten
    const second = run(
        [tab("a", { busy: true }), tab("b"), tab("c", { busy: true })],
        first.ranks,
    );
    assert.deepEqual(second.order, ["a", "c", "b"]);
    const third = run([tab("c", { busy: true }), tab("b")], second.ranks);
    assert.deepEqual(third.order, ["c", "b"]);
    assert.deepEqual([...third.ranks.keys()].sort(), ["b", "c"]);
});
