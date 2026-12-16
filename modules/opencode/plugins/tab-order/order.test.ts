import assert from "node:assert/strict";
import { test } from "node:test";
import { EMPTY, plan, rank, type State, type Tab } from "./order.ts";

const tab = (sessionID: string, state: Partial<Tab> = {}): Tab => ({
    sessionID,
    active: false,
    busy: false,
    attention: false,
    ...state,
});

const ids = (tabs: readonly Tab[]) => tabs.map((t) => t.sessionID);

function apply(order: string[], moves: { sessionID: string; index: number }[]) {
    for (const move of moves) {
        order.splice(order.indexOf(move.sessionID), 1);
        order.splice(move.index, 0, move.sessionID);
    }
    return order;
}

// Applies a plan the way the TUI does, then plans again, which must be a no-op
function run(tabs: Tab[], state: State = EMPTY) {
    const result = plan(tabs, state);
    const order = apply(ids(tabs), result.moves);
    const byID = new Map(tabs.map((t) => [t.sessionID, t]));
    const again = plan(
        order.map((id) => byID.get(id)!),
        result.state,
    );
    assert.deepEqual(again.moves, [], "a second pass moves nothing");
    return { order, state: again.state };
}

// The same tabs in another order, with the given states
const reorder = (order: string[], states: Record<string, Partial<Tab>> = {}) =>
    order.map((id) => tab(id, states[id]));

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

test("tabs keep their home order within each class", () => {
    const first = run(reorder(["a", "b", "c", "d"]));
    // d, then b get prompts: busy keeps the home order, b before d
    const second = run(
        reorder(first.order, { d: { busy: true } }),
        first.state,
    );
    assert.deepEqual(second.order, ["d", "a", "b", "c"]);
    const third = run(
        reorder(second.order, { b: { busy: true }, d: { busy: true } }),
        second.state,
    );
    assert.deepEqual(third.order, ["b", "d", "a", "c"]);
    // b finishes idle: back between a and c
    const fourth = run(
        reorder(third.order, { d: { busy: true } }),
        third.state,
    );
    assert.deepEqual(fourth.order, ["d", "a", "b", "c"]);
    // d finishes unread, then is read: back to the end, where it started
    const fifth = run(
        reorder(fourth.order, { d: { unread: "activity" } }),
        fourth.state,
    );
    assert.deepEqual(fifth.order, ["d", "a", "b", "c"]);
    const sixth = run(reorder(fifth.order), fifth.state);
    assert.deepEqual(sixth.order, ["a", "b", "c", "d"]);
});

test("switching between tabs moves nothing", () => {
    const first = run(reorder(["a", "b", "c"], { c: { unread: "activity" } }));
    assert.deepEqual(first.order, ["c", "a", "b"]);
    // Opening c marks it read: it stays while open
    const second = run(
        reorder(first.order, { c: { active: true } }),
        first.state,
    );
    assert.deepEqual(second.order, ["c", "a", "b"]);
    // Leaving it for b puts it back at the end of idle, its home
    const third = run(
        reorder(second.order, { b: { active: true } }),
        second.state,
    );
    assert.deepEqual(third.order, ["a", "b", "c"]);
    let state = third.state;
    for (const active of ["a", "c", "b", "a"]) {
        const next = run(
            reorder(["a", "b", "c"], { [active]: { active: true } }),
            state,
        );
        assert.deepEqual(next.order, ["a", "b", "c"]);
        state = next.state;
    }
});

test("the active tab moves up at once but drops only after it's left", () => {
    const first = run([tab("a", { busy: true }), tab("b", { active: true })]);
    assert.deepEqual(first.order, ["a", "b"]);
    const second = run(
        [tab("a"), tab("b", { active: true, busy: true })],
        first.state,
    );
    assert.deepEqual(second.order, ["b", "a"]);
    // b finishes while it's open: it stays first
    const third = run([tab("b", { active: true }), tab("a")], second.state);
    assert.deepEqual(third.order, ["b", "a"]);
    // Leaving it lets it drop back to its home, after a
    const fourth = run([tab("b"), tab("a", { active: true })], third.state);
    assert.deepEqual(fourth.order, ["a", "b"]);
});

test("a manual move becomes the home order", () => {
    const first = run(reorder(["a", "b", "c"]));
    // The user drags c to the top
    const second = run(reorder(["c", "a", "b"]), first.state);
    assert.deepEqual(second.order, ["c", "a", "b"]);
    // c gets busy and finishes: it returns to the top, not the end
    const third = run(
        reorder(second.order, { b: { busy: true } }),
        second.state,
    );
    assert.deepEqual(third.order, ["b", "c", "a"]);
    const fourth = run(reorder(third.order), third.state);
    assert.deepEqual(fourth.order, ["c", "a", "b"]);
});

test("orders in between the plugin's own moves aren't manual moves", () => {
    const first = run(reorder(["a", "b", "c", "d"]));
    const tabs = reorder(first.order, {
        c: { busy: true },
        d: { attention: true },
    });
    const result = plan(tabs, first.state);
    assert.equal(result.moves.length, 2);
    // OpenCode applies the first move and the list updates before the second
    const between = apply(ids(tabs), result.moves.slice(0, 1));
    const states = { c: { busy: true }, d: { attention: true } };
    const again = plan(reorder(between, states), result.state);
    assert.deepEqual(apply(between, again.moves), ["d", "c", "a", "b"]);
    // Once all of it has landed, the home order is still the original one
    const done = run(reorder(["d", "c", "a", "b"], states), again.state);
    const idle = run(reorder(done.order), done.state);
    assert.deepEqual(idle.order, ["a", "b", "c", "d"]);
});

test("new and closed tabs", () => {
    const first = run([tab("a", { busy: true }), tab("b")]);
    // A new busy tab opened at the end joins busy after a
    const second = run(
        [tab("a", { busy: true }), tab("b"), tab("c", { busy: true })],
        first.state,
    );
    assert.deepEqual(second.order, ["a", "c", "b"]);
    // Closed tabs are forgotten
    const third = run([tab("c", { busy: true }), tab("b")], second.state);
    assert.deepEqual(third.order, ["c", "b"]);
    assert.deepEqual([...third.state.ranks.keys()].sort(), ["b", "c"]);
    assert.deepEqual([...third.state.home].sort(), ["b", "c"]);
});
