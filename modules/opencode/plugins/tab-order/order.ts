export interface Tab {
    readonly sessionID: string;
    readonly active: boolean;
    readonly busy: boolean;
    readonly attention: boolean;
    readonly unread?: "activity" | "error";
}

export interface Move {
    readonly sessionID: string;
    readonly index: number;
}

export interface State {
    readonly ranks: ReadonlyMap<string, number>;
    // The order tabs keep within a class, whatever classes they move through
    readonly home: readonly string[];
    // The orders this plugin's own moves lead to, including the ones in
    // between: OpenCode applies moves one at a time, after writing each to
    // disk. Any other order was made by someone else.
    readonly expected: readonly (readonly string[])[];
}

export const EMPTY: State = { ranks: new Map(), home: [], expected: [] };

// Enough for the moves of several plans that overlap
const EXPECTED = 64;

// Top to bottom
export const CLASSES = ["attention", "error", "unread", "busy", "idle"];

export function rank(tab: Tab): number {
    const names = ["idle"];
    if (tab.busy) names.push("busy");
    // An error is also unread, so it falls back to unread without an error class
    if (tab.unread) names.push("unread");
    if (tab.unread === "error") names.push("error");
    if (tab.attention) names.push("attention");
    return Math.min(
        ...names
            .map((name) => CLASSES.indexOf(name))
            .filter((index) => index >= 0),
    );
}

// Equal orders, leaving out tabs opened or closed in between
function same(a: readonly string[], b: readonly string[]) {
    const inA = new Set(a);
    const inB = new Set(b);
    const left = a.filter((id) => inB.has(id));
    const right = b.filter((id) => inA.has(id));
    return left.every((id, i) => id === right[i]);
}

// The home order for the tabs open now. New tabs go after the tab before them
function homeOrder(observed: readonly string[], home: readonly string[]) {
    const open = new Set(observed);
    const result = home.filter((id) => open.has(id));
    observed.forEach((id, index) => {
        if (result.includes(id)) return;
        const previous = observed
            .slice(0, index)
            .reverse()
            .find((other) => result.includes(other));
        result.splice(previous ? result.indexOf(previous) + 1 : 0, 0, id);
    });
    return result;
}

// Tabs are grouped by class, and keep their home order within each. The
// active tab doesn't drop to a lower class until it's left, so it doesn't
// move away while it's being read
export function plan(
    tabs: readonly Tab[],
    state: State,
): { moves: Move[]; state: State } {
    const ranks = new Map<string, number>();
    for (const tab of tabs) {
        const before = state.ranks.get(tab.sessionID);
        let now = rank(tab);
        if (tab.active && before !== undefined && now > before) now = before;
        ranks.set(tab.sessionID, now);
    }

    const observed = tabs.map((tab) => tab.sessionID);
    // An order this plugin didn't lead to was made by the user, or by
    // OpenCode, and becomes the home order
    const ours =
        state.expected.length === 0 ||
        state.expected.some((order) => same(order, observed));
    const home = ours ? homeOrder(observed, state.home) : [...observed];
    const target = [...home].sort(
        (a, b) =>
            ranks.get(a)! - ranks.get(b)! || home.indexOf(a) - home.indexOf(b),
    );

    const order = [...observed];
    const moves: Move[] = [];
    const steps: string[][] = [];
    target.forEach((sessionID, index) => {
        if (order[index] === sessionID) return;
        order.splice(order.indexOf(sessionID), 1);
        order.splice(index, 0, sessionID);
        moves.push({ sessionID, index });
        steps.push([...order]);
    });
    const expected =
        moves.length === 0
            ? [target]
            : [...(ours ? state.expected : []), observed, ...steps].slice(
                  -EXPECTED,
              );
    return { moves, state: { ranks, home, expected } };
}
