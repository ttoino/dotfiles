import type { Rpc } from "@opencode/plugin/rpc";
import type { Row } from "./rows.ts";

// Not built with Rpc.define, which would load effect into the TUI part
const session = {
    type: "object",
    properties: { sessionID: { type: "string" } },
    required: ["sessionID"],
    additionalProperties: false,
} as const;

const rows = {
    type: "object",
    properties: { links: { type: "array", items: { type: "object" } } },
    required: ["links"],
} as const;

const invalid = {
    type: "object",
    properties: {},
} as const;

export const Links = {
    id: "links",
    methods: {
        get: { input: session, output: rows },
        link: {
            input: {
                ...session,
                properties: { ...session.properties, ref: { type: "string" } },
                required: ["sessionID", "ref"],
            },
            output: rows,
            errors: { invalid },
        },
        unlink: {
            input: {
                ...session,
                properties: { ...session.properties, key: { type: "string" } },
                required: ["sessionID", "key"],
            },
            output: rows,
            errors: { invalid },
        },
    },
    events: {
        changed: {
            schema: {
                type: "object",
                properties: {
                    sessionID: { type: "string" },
                    links: rows.properties.links,
                },
                required: ["sessionID", "links"],
            },
        },
    },
} as const satisfies Rpc.PortableDefinition;

export interface Rows {
    readonly links: readonly Row[];
}

export interface Changed extends Rows {
    readonly sessionID: string;
}
