import { Plugin } from "@opencode/plugin/tui";
import { createEffect, createRoot } from "solid-js";
import { EMPTY, plan } from "./order.ts";

export default Plugin.define({
    id: "ooo.tab-order",
    setup(context) {
        let state = EMPTY;

        return createRoot((dispose) => {
            // Each move changes the list and runs this again, which then finds
            // nothing left to move
            createEffect(() => {
                if (!context.ui.tabs.enabled()) return;
                const result = plan(context.ui.tabs.list(), state);
                state = result.state;
                for (const move of result.moves)
                    context.ui.tabs.move(move.sessionID, move.index);
            });
            return dispose;
        });
    },
});
