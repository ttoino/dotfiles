export type ForgeKind = "github" | "gitlab" | "jira";

export interface Forge {
    readonly domain: string;
    readonly forge: "github" | "gitlab";
}

// GitHub numbers issues and pull requests together, so "number" is either
export type ItemKind = "mr" | "issue" | "number" | "ticket";

export interface Item {
    readonly forge: ForgeKind;
    readonly host: string;
    readonly project: string;
    readonly kind: ItemKind;
    readonly number: number;
}

export function key(item: Item): string {
    if (item.kind === "ticket")
        return `jira:${item.host}/${item.project}-${item.number}`;
    const sigil = item.kind === "mr" ? "!" : "#";
    return `${item.forge}:${item.host}/${item.project}${sigil}${item.number}`;
}

export function fromKey(value: string): Item | undefined {
    const ticket = /^jira:([^/]+)\/([A-Z][A-Z0-9_]*)-(\d+)$/.exec(value);
    if (ticket) {
        const [, host, project, number] = ticket;
        return {
            forge: "jira",
            host,
            project,
            kind: "ticket",
            number: Number(number),
        };
    }
    const match = /^(github|gitlab):([^/]+)\/(.+)([!#])(\d+)$/.exec(value);
    if (!match) return undefined;
    const [, forge, host, project, sigil, number] = match;
    return {
        forge: forge as ForgeKind,
        host,
        project,
        kind: sigil === "!" ? "mr" : forge === "github" ? "number" : "issue",
        number: Number(number),
    };
}

// The short name shown to the agent: owner/repo#12, group/project!34 or KEY-56
export function label(item: Item): string {
    return key(item).replace(/^[a-z]+:[^/]+\//, "");
}

// Accepts a forge URL, project!12, project#12, or !12 and #12 in the
// project given as `here`, and Jira URLs and keys when `jira` is its host
export function parse(
    ref: string,
    forges: readonly Forge[],
    here?: { readonly host: string; readonly project: string },
    jira?: string,
): Item | string {
    const text = ref.trim();
    const ticket =
        /^(?:https?:\/\/([^/]+)\/browse\/)?([A-Z][A-Z0-9_]*)-(\d+)\/?$/.exec(
            text,
        );
    if (ticket) {
        const [, host, project, number] = ticket;
        if (!jira) return "Jira isn't set up for the links plugin";
        if (host && host !== jira) return `${host} isn't the Jira at ${jira}`;
        return {
            forge: "jira",
            host: jira,
            project,
            kind: "ticket",
            number: Number(number),
        };
    }
    const url =
        /^https?:\/\/([^/]+)\/(.+?)\/(?:-\/)?(merge_requests|issues|work_items|pull)\/(\d+)/.exec(
            text,
        );
    if (url) {
        const [, host, project, type, number] = url;
        const forge = forges.find((f) => f.domain === host);
        if (!forge)
            return `${host} isn't one of the forges in ooo.projects.hosts`;
        const kind: ItemKind =
            type === "merge_requests"
                ? "mr"
                : forge.forge === "github"
                  ? "number"
                  : "issue";
        return {
            forge: forge.forge,
            host,
            project,
            kind,
            number: Number(number),
        };
    }

    const short = /^(?:([\w.-]+(?:\/[\w.-]+)+))?([!#])(\d+)$/.exec(text);
    if (short) {
        const [, project, sigil, number] = short;
        if (!here)
            return "no project here to resolve a short reference; use a URL";
        const forge = forges.find((f) => f.domain === here.host);
        if (!forge)
            return `${here.host} isn't one of the forges in ooo.projects.hosts`;
        if (sigil === "!" && forge.forge === "github")
            return "GitHub has no merge requests; use #";
        const kind: ItemKind =
            sigil === "!"
                ? "mr"
                : forge.forge === "github"
                  ? "number"
                  : "issue";
        return {
            forge: forge.forge,
            host: here.host,
            project: project ?? here.project,
            kind,
            number: Number(number),
        };
    }

    return `can't read ${JSON.stringify(ref)}: use a URL, project!12, project#12, !12, #12 or a Jira key`;
}

// The host and project of a git remote URL, in SSH or HTTPS form
export function remote(
    url: string,
): { host: string; project: string } | undefined {
    const match =
        /^(?:ssh:\/\/)?[\w.-]+@([^:/]+)(?::\d+)?[:/](.+?)(?:\.git)?\/?$/.exec(
            url.trim(),
        ) ??
        /^https?:\/\/(?:[^@/]+@)?([^/]+)\/(.+?)(?:\.git)?\/?$/.exec(url.trim());
    return match ? { host: match[1], project: match[2] } : undefined;
}
