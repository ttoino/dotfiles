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

// Tabs that changed class go to the end of their new class; the others keep
// their order. The active tab doesn't drop to a lower class until it's left,
// so it doesn't move away while it's being read
export function plan(
    tabs: readonly Tab[],
    previous: ReadonlyMap<string, number>,
): { moves: Move[]; ranks: Map<string, number> } {
    const ranks = new Map<string, number>();
    const changed = new Set<string>();
    for (const tab of tabs) {
        const before = previous.get(tab.sessionID);
        let now = rank(tab);
        if (tab.active && before !== undefined && now > before) now = before;
        ranks.set(tab.sessionID, now);
        if (now !== before) changed.add(tab.sessionID);
    }

    const target: string[] = [];
    for (let r = 0; r < CLASSES.length; r++) {
        const members = tabs.filter((tab) => ranks.get(tab.sessionID) === r);
        for (const tab of members)
            if (!changed.has(tab.sessionID)) target.push(tab.sessionID);
        for (const tab of members)
            if (changed.has(tab.sessionID)) target.push(tab.sessionID);
    }

    const order = tabs.map((tab) => tab.sessionID);
    const moves: Move[] = [];
    target.forEach((sessionID, index) => {
        if (order[index] === sessionID) return;
        order.splice(order.indexOf(sessionID), 1);
        order.splice(index, 0, sessionID);
        moves.push({ sessionID, index });
    });
    return { moves, ranks };
}
