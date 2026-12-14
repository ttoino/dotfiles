# OpenCode

OpenCode's `AGENTS.md` is text joined from several modules: the general guide in
`modules/opencode/context.md`, then sections ordered with `lib.mkOrder`, ending with
later layers' `lib.mkAfter` additions. Keep long content in `.md` files (with
`@placeholders@` filled by `builtins.replaceStrings`) so it is formatted and linted.
These files are named `context.md`, not `AGENTS.md`, because harnesses load any
`AGENTS.md` near the files they read as rules for this repository.
