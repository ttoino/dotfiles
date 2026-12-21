import { spawn } from "node:child_process";
import { Plugin } from "@opencode/plugin/tui";
import type { MouseEvent, RGBA, TextRenderable } from "@opentui/core";
import {
    createEffect,
    createMemo,
    createSignal,
    For,
    type JSX,
    on,
    onCleanup,
    Show,
} from "solid-js";
import type { Row, Tone } from "./rows.ts";
import { Links, type Changed, type Rows } from "./rpc.ts";

type Context = Plugin.Context;

const COLLAPSIBLE = 2;
const RETRIES = 5;
const RETRY_DELAY = 2_000;
const MARQUEE_DELAY = 600;
const MARQUEE_INTERVAL = 80;
const MARQUEE_GAP = " · ";

// The session's folder, so the call reaches the plugin instance that keeps its links
const options = (context: Context, sessionID: string) => {
    const directory = context.data.session.get(sessionID)?.location.directory;
    return directory ? { location: { directory } } : undefined;
};

const reason = (error: unknown) =>
    error instanceof Error ? error.message : String(error);

function color(context: Context, tone: Tone) {
    const theme = context.theme;
    if (tone === "error") return theme.text.feedback.error.base;
    if (tone === "warning") return theme.text.feedback.warning.base;
    if (tone === "success") return theme.text.feedback.success.base;
    return theme.text.muted;
}

// Modified clicks are left to the terminal, which opens the hyperlink itself
function open(url: string, event: MouseEvent) {
    const { ctrl, alt, shift } = event.modifiers;
    if (ctrl || alt || shift) return;
    spawn("xdg-open", [url], { detached: true, stdio: "ignore" })
        .on("error", () => undefined)
        .unref();
}

function count(rows: readonly Row[]) {
    const failing = rows.filter((row) => row.tone === "error").length;
    const open = rows.filter((row) => row.tone !== "muted").length;
    return failing ? `${open} open, ${failing} failing` : `${open} open`;
}

// Like the session tabs: a line wider than the sidebar scrolls through itself
// once while hovered
function Marquee(props: {
    scrolling: boolean;
    fg: RGBA;
    gapColor: RGBA;
    paddingLeft?: number;
    onMouseUp?: (event: MouseEvent) => void;
    content: () => JSX.Element;
}) {
    let text: TextRenderable | undefined;
    const [offset, setOffset] = createSignal(0);
    let delay: ReturnType<typeof setTimeout> | undefined;
    let interval: ReturnType<typeof setInterval> | undefined;

    const stop = () => {
        clearTimeout(delay);
        clearInterval(interval);
        delay = interval = undefined;
        setOffset(0);
    };

    createEffect(
        on(
            () => props.scrolling,
            (scrolling) => {
                stop();
                if (!scrolling || !text || text.maxScrollX <= 0) return;
                // The second copy is back where the first started
                const cycle = text.scrollWidth + MARQUEE_GAP.length;
                delay = setTimeout(() => {
                    setOffset(1);
                    interval = setInterval(() => {
                        if (offset() + 1 < cycle) setOffset(offset() + 1);
                        else stop();
                    }, MARQUEE_INTERVAL);
                }, MARQUEE_DELAY);
            },
        ),
    );
    createEffect(() => {
        if (text) text.scrollX = offset();
    });
    onCleanup(stop);

    return (
        <text
            ref={(renderable: TextRenderable) => (text = renderable)}
            fg={props.fg}
            wrapMode="none"
            flexShrink={1}
            minWidth={0}
            paddingLeft={props.paddingLeft}
            onMouseUp={props.onMouseUp}
        >
            {props.content()}
            <Show when={offset() > 0}>
                <span style={{ fg: props.gapColor }}>{MARQUEE_GAP}</span>
                {props.content()}
            </Show>
        </text>
    );
}

// A fetch on session change or reconnect, since changes published meanwhile
// were missed, and the changed events in between
function createLinks(context: Context, sessionID: () => string) {
    const [rows, setRows] = createSignal<readonly Row[]>([]);
    const rpc = context.client.rpc(Links);
    let turn = 0;
    // The plugin loads with the session's folder, which can be after the first fetch
    const load = (id: string, attempt = 0) => {
        const current = ++turn;
        void rpc.get({ sessionID: id }, options(context, id)).then(
            (result) => {
                if (current === turn && sessionID() === id)
                    setRows((result as Rows).links);
            },
            () => {
                if (attempt < RETRIES && current === turn && sessionID() === id)
                    setTimeout(() => load(id, attempt + 1), RETRY_DELAY);
            },
        );
    };
    onCleanup(
        rpc.events.on("changed", (event) => {
            const data = event.data as unknown as Changed;
            if (data.sessionID !== sessionID()) return;
            turn++;
            setRows(data.links);
        }),
    );
    onCleanup(context.data.on("server.connected", () => load(sessionID())));
    createEffect(on(sessionID, (id) => load(id)));
    return rows;
}

async function link(context: Context, sessionID: string, input?: string) {
    const ref =
        input?.trim() ||
        (await context.ui.dialog.prompt({
            title: "Link an issue, MR or PR",
            description:
                "A URL, project!12 or project#12, or !12 and #12 in this session's repository",
            placeholder: "https://…",
        }));
    if (!ref?.trim()) return;
    try {
        await context.client
            .rpc(Links)
            .link({ sessionID, ref: ref.trim() }, options(context, sessionID));
        context.ui.toast.show({
            message: `Linked ${ref.trim()}`,
            variant: "success",
        });
    } catch (error) {
        context.ui.toast.show({
            title: "Can't link it",
            message: reason(error),
            variant: "error",
        });
    }
}

async function unlink(context: Context, sessionID: string, row: Row) {
    try {
        await context.client
            .rpc(Links)
            .unlink({ sessionID, key: row.key }, options(context, sessionID));
        context.ui.toast.show({
            message: `Unlinked ${row.label}`,
            variant: "success",
        });
    } catch (error) {
        context.ui.toast.show({
            title: "Can't unlink it",
            message: reason(error),
            variant: "error",
        });
    }
}

async function pickUnlink(context: Context, sessionID: string) {
    const result = (await context.client
        .rpc(Links)
        .get({ sessionID }, options(context, sessionID))
        .catch(() => ({ links: [] }))) as Rows;
    if (!result.links.length) {
        context.ui.toast.show({ message: "Nothing is linked to this session" });
        return;
    }
    const row = await context.ui.dialog.select({
        title: "Unlink",
        options: result.links.map((row) => ({
            title: row.label,
            description: row.title,
            value: row,
        })),
    });
    if (row) await unlink(context, sessionID, row);
}

function SidebarLinks(props: { context: Context; sessionID: string }) {
    const context = props.context;
    const theme = context.theme;
    const [view, updateView] = context.storage.store("view", {
        initial: { open: true },
    });
    const rows = createLinks(context, () => props.sessionID);
    const collapsible = createMemo(() => rows().length > COLLAPSIBLE);

    // Moving between a row's lines fires out before over, so leaving waits a tick
    const [hovered, setHovered] = createSignal<string>();
    let leaving: ReturnType<typeof setTimeout> | undefined;
    const enter = (key: string) => {
        clearTimeout(leaving);
        setHovered(key);
    };
    const leave = (key: string) => {
        clearTimeout(leaving);
        leaving = setTimeout(() => {
            if (hovered() === key) setHovered(undefined);
        });
    };
    onCleanup(() => clearTimeout(leaving));

    const confirmUnlink = async (row: Row) => {
        const confirmed = await context.ui.dialog.confirm({
            title: "Unlink",
            message: `Stop following ${row.label}?`,
            label: { confirm: "Unlink" },
        });
        if (confirmed) await unlink(context, props.sessionID, row);
    };

    return (
        <Show when={rows().length > 0}>
            <box>
                <box
                    flexDirection="row"
                    gap={1}
                    onMouseDown={() => {
                        if (!collapsible()) return;
                        void updateView((draft) => {
                            draft.open = !draft.open;
                        }).catch(() => undefined);
                    }}
                >
                    <Show when={collapsible()}>
                        <text fg={theme.text.base}>
                            {view.open ? "▼" : "▶"}
                        </text>
                    </Show>
                    <text fg={theme.text.base}>
                        <b>Links</b>
                        <Show when={collapsible() && !view.open}>
                            <span style={{ fg: theme.text.muted }}>
                                {" "}
                                ({count(rows())})
                            </span>
                        </Show>
                    </text>
                </box>
                <Show when={!collapsible() || view.open}>
                    <For each={rows()}>
                        {(row) => (
                            <box
                                onMouseOver={() => enter(row.key)}
                                onMouseOut={() => leave(row.key)}
                            >
                                <box flexDirection="row" gap={1} minWidth={0}>
                                    <text
                                        flexShrink={0}
                                        fg={color(context, row.tone)}
                                        onMouseUp={() =>
                                            void confirmUnlink(row)
                                        }
                                    >
                                        •
                                    </text>
                                    <Marquee
                                        scrolling={hovered() === row.key}
                                        fg={theme.text.base}
                                        gapColor={theme.text.muted}
                                        onMouseUp={(event) =>
                                            row.url && open(row.url, event)
                                        }
                                        content={() => (
                                            <>
                                                <Show
                                                    when={row.url}
                                                    fallback={row.label}
                                                >
                                                    {(url) => (
                                                        <a href={url()}>
                                                            {row.label}
                                                        </a>
                                                    )}
                                                </Show>
                                                <Show when={row.title}>
                                                    {(title) => (
                                                        <span
                                                            style={{
                                                                fg: theme.text
                                                                    .muted,
                                                            }}
                                                        >
                                                            {" "}
                                                            {title()}
                                                        </span>
                                                    )}
                                                </Show>
                                            </>
                                        )}
                                    />
                                </box>
                                <Marquee
                                    scrolling={hovered() === row.key}
                                    fg={theme.text.muted}
                                    gapColor={theme.text.muted}
                                    paddingLeft={2}
                                    content={() => row.detail}
                                />
                            </box>
                        )}
                    </For>
                </Show>
            </box>
        </Show>
    );
}

export default Plugin.define({
    id: "links.tui",
    setup(context) {
        const session = () => {
            const route = context.ui.router.current();
            return route.type === "session" ? route.sessionID : undefined;
        };

        context.keymap.layer(() => ({
            commands: [
                {
                    id: "links.link",
                    title: "Link an issue, MR or PR",
                    group: "Session",
                    palette: true,
                    slash: { name: "link", arguments: true },
                    enabled: () => session() !== undefined,
                    run: (input) => {
                        const id = session();
                        if (id) return link(context, id, input);
                    },
                },
                {
                    id: "links.unlink",
                    title: "Unlink an issue, MR or PR",
                    group: "Session",
                    palette: true,
                    slash: { name: "unlink" },
                    enabled: () => session() !== undefined,
                    run: () => {
                        const id = session();
                        if (id) return pickUnlink(context, id);
                    },
                },
            ],
        }));

        context.ui.slot({
            append: "sidebar.content",
            render: (props) => (
                <SidebarLinks context={context} sessionID={props.sessionID} />
            ),
        });
    },
});
