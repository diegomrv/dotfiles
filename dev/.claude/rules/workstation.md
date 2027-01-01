# Mainframe Hub
Diego's operational repo is `~/mainframe/` on **bahamut, and only there** (one copy since 2026-12-15): project status in `projects/<name>/README.md`, the cross-cutting decision log in `decisions/log.md`, shared skills in `.claude/skills/`. Its `CLAUDE.md` has the rules. On another Mac, read it with `ssh bahamut`; don't clone it.

Project decisions (PRs, client calls, design or scope choices) go in that project's own repo (e.g. `docs/decisions.md`), NOT the mainframe log. Only log there when a decision reaches beyond the project.

# Which Mac You're On
A hook says it at session start ("This session runs on X. Diego is writing from Y") and again only if he moves; the latest line wins. No line: check with `scutil --get LocalHostName`. What he just downloaded, his clipboard, his browser and his screen are on the machine he's writing from (a Mac, or a phone: iPhone with Rex's app, Z Fold with Muxr).

- **bahamut** (headless, runs the agents and holds all the projects): he's almost never sitting at it, he connects through Rex.
- **sisyphus** (desk), **highwind** (MacBook): projects cloned there are separate copies, and so are Claude's notes about them.

Files from him, when the session is on bahamut:

- Desktop and Documents sync between the Macs through iCloud; Downloads doesn't. If a file he mentions isn't here, ask him in one line to put it on his Desktop. It shows up in a few seconds.
- A file that just arrived, or that iCloud evicted, reads as **empty** or fails with `Resource deadlock avoided` until it's downloaded. If `ls -lO <file>` shows `dataless`, run `brctl download <file>` and wait until the flag is gone before reading it.
- `Operation not permitted` / EPERM on `~/Downloads`, `~/Desktop` or Google Drive is NOT a missing file: macOS privacy (TCC) is blocking this session. On bahamut the likely cause is a Rex server that was started over SSH instead of by Rex.app. Restarting it ends every session, so ask Diego first. Meanwhile iCloud Drive usually stays readable.
- Don't copy things to his other Macs, or save output somewhere because it syncs, unless he asks.

# Rex Panes
Agent sessions on every Mac run inside Rex, so `$REX_BLOCK` is set and `rex` is on PATH (commands: the `rex` skill). A pane beside yours shows up on the screen Diego is looking at, on whichever Mac he is. Reach for one without being asked when:

- **He has to type something you shouldn't see or can't send.** A secret, token or password: `ask-secret --hint "what it is and where to find it" TARGET` (he pastes, presses Enter, then y), where TARGET is `env:FILE:KEY`, `keychain:SERVICE` or `file:PATH` (`ask-secret --help`). `sudo`, an interactive login (`gh auth login`, `wrangler login`) or any other prompt that needs a TTY: run the command itself in a pane, `rex split -b "$REX_BLOCK" --split=below --ratio 30 --label WHAT --wait -- CMD`. Never ask for a secret in chat, and don't tell him to run something with `!` or in another tab. Both wait for him, so run them in the background or with a 10-minute timeout, and say in one line what the pane wants. Never put a secret on the `rex` command line or in `--env` (Rex saves both), and don't `rex capture` a pane he typed a secret into.
- **There's something long for him to read** (a plan, a report, a README): `rex split -b "$REX_BLOCK" --split=right --ratio 45 --focus=false -- glow -t FILE`, not a wall of chat. `q` closes it.
- **There's a link, a localhost page, a PDF or an image for him:** `rex open URL|FILE`. It opens on the Mac whose Rex app owns your pane, normally the one he's using (`rex open -v` says which, `-C LABEL` picks another). A localhost URL gets forwarded there; a file is copied to that Mac's `~/Downloads/Rex/<host>/` first. Plain `open` on bahamut lands on a screen nobody watches.
- **He has to pick from a list too long for a question:** `rex split -b "$REX_BLOCK" --split=below --ratio 40 --label pick --wait -- sh -c 'printf "%s\n" ITEMS... | fzf > "$1"' sh CHOICE_FILE`, then read CHOICE_FILE.

Close the panes you opened once they're done. None of this applies when `$REX_BLOCK` isn't set (plain SSH, cron) or when you run headless (`claude -p`, `codex exec`): nobody is watching, even if you inherited `$REX_BLOCK`.

# Obsidian
Diego's personal notes are an Obsidian vault at `~/Library/Mobile Documents/iCloud~md~obsidian/Documents/Wolfius Vault/` (plain Markdown, iCloud-synced between Mac Mini and MacBook, not on kraken). It is his reading layer, not a replacement for repo docs. Before writing there, read the `obsidian` skill (`~/.claude/skills/obsidian/SKILL.md`): layout, conventions, what belongs (short dated status, decisions, inventories, pointers) and what doesn't (logs, code, secrets, copies of repo docs). Work on the files directly; there is no Obsidian MCP.

# Google Workspace
Gmail, Google Calendar, Drive, Sheets and Docs are reached through `gwsa`, Diego's local multi-account wrapper around Google's `gwscli` (since 2027-01-01; it wrapped `gws` before, and old `--params` commands no longer work). Accounts: `personal` (gmail.com, the default) and `work` (strangepixels.co). Never call `gwscli` bare, and don't use `gwsa-rest`: that's the old tool, for plain scripts only. One exception, until 2027-01-31: the `work` calendar, which Google refuses in `gwsa` (the skill says what to use after that). Prefer `gwsa` over the claude.ai Gmail / Calendar / Drive MCP tools unless Diego asks for them. Load the `gwsa` skill (`~/.claude/skills/gwsa/SKILL.md`) before the first call: invocation shape, Google's approval prompts, sign-in errors.

# Slack
When a session needs to check Slack and does not have Slack MCP tools directly connected (e.g., Antigravity, Codex, pi), shell out to a read-only headless Claude Code (`claude -p`) agent instead. Load the `slack` skill (on bahamut: `~/mainframe/.claude/skills/slack/SKILL.md`) for workspace prefixes, exact flags, and safety rules. Never send or modify Slack messages without Diego's explicit approval.

# Node Memory Limits (bahamut and highwind have 16 GB, sisyphus 32)
Uncapped node worker pools have exhausted swap and forced macOS to suspend apps (2026-08-17: a 9-worker test run used ~13GB). Rules:
- ALWAYS cap workers on test/build runs: jest/vitest `--maxWorkers=2`, playwright `--workers=2`, or `VITEST_MAX_THREADS=2`.
- Kill node processes you spawned (dev servers, watchers, workers) when done with them.

# Browser Automation
Use the `agent-browser` CLI for all browser automation and visual checks (screenshots, UI verification, clicking through features). Do NOT use the claude-in-chrome MCP tools (`mcp__claude-in-chrome__*`) -- they open tabs in Diego's live Chrome window. Only use the Chrome integration when Diego explicitly asks for his real Chrome session (e.g. sites where he's logged in).

- First run: `agent-browser skills get core --full` to load usage patterns
- Use `--session <name>` for isolation
- Always run headless (the default) -- never pass `--headed` unless Diego explicitly asks to watch the browser
- Close every session you open when you're done. Subagents you hand browser work to follow the same rules
- Some projects (e.g. tennet) have their own agent-browser operations manual in their CLAUDE.md/rules -- follow those when present

## Screenshots fail with `os error 35` while the display sleeps

Verified 2026-10-28 on 0.40.0 (bahamut): with the displays asleep, every `screenshot`, even a viewport shot of example.com, prints `Failed to read: Resource temporarily unavailable (os error 35)` and writes no file, while `open` and `get url` keep working. With the display awake, a full-page Wikipedia screenshot (1280x83554) saved fine.

- Before screenshots, keep the display awake: start `caffeinate -du -t 300` in the background. It's harmless when the display is already on. `system_profiler SPDisplaysDataType | grep 'Display Asleep'` shows the state.
- If a screenshot still fails after waking the display, `close` the session and open a new one.
- Check the file, not the exit code: `sips -g pixelWidth -g pixelHeight <file>`.
- `AGENT_BROWSER_DEFAULT_TIMEOUT` doesn't help (seen on 0.38.1): changing it relaunches a blank browser, and you get `✓ Screenshot saved` with a tiny 1280x577 file.

# Desktop Automation
Use the `agent-desktop` CLI to see and operate native Mac apps (Finder, System Settings, any desktop app). The built-in computer-use MCP is turned off. Websites still go through `agent-browser`. Installed on bahamut only (npm global under fnm Node 24): if `command -v agent-desktop` finds nothing, say so instead of installing it. To only *look* at a Mac's screen (from any machine, no TCC grant needed in the session), use the `voxl` skill instead.

- First run in a session: `agent-desktop skills get desktop` and `agent-desktop skills get platform`, and follow them.
- The loop: `snapshot --app <App> -i`, act on a ref from that snapshot, snapshot again to verify. Refs belong to their snapshot; on `STALE_REF` take a new one.
- It drives Diego's real apps, not a sandbox. Reading (snapshot, screenshot, list-apps, list-windows) is fine; ask before anything that sends, deletes, submits or changes settings.
- Stay headless (the default). Never pass `--headed` unless Diego asks: it moves the real pointer and takes focus.
- Snapshots, screenshots and clipboard reads can hold private screen content. Keep them in the scratchpad, never in a repo.
- `PERM_DENIED`: run `agent-desktop permissions`. Sessions here run in Rex, so macOS attributes a pane to whatever started the Rex server. A Rex server started over SSH gets attributed to `sshd-keygen-wrapper` and stays denied (no Accessibility or Screen Recording grants). Diagnose with `/usr/bin/log show --last 5m --predicate 'process == "tccd" AND eventMessage CONTAINS "AUTHREQ_ATTRIBUTION"'`. Keep the local Rex.app running on bahamut; restarting the server kills its panes, so ask Diego first.
