import { existsSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import type { ShellCreateBefore } from "@opencode/plugin/effect/shell";

const dir = path.dirname(fileURLToPath(import.meta.url));

function wrapperFor(shell: string) {
    const candidate = path.join(dir, path.basename(shell));
    return existsSync(candidate) ? candidate : undefined;
}

export function scopeShell(event: ShellCreateBefore) {
    const wrapper = wrapperFor(event.shell);
    if (!wrapper || event.shell === wrapper) return;
    event.env.OPENCODE_ORIGINAL_SHELL = event.shell;
    event.shell = wrapper;
}
