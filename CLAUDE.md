# CLAUDE.md

Guidance for Claude Code when working in this repository. For the human overview (packages, machines, setup), read `README.md` first.

## Layout

GNU Stow, one package per role. Each top-level folder except `machines/` is a package that mirrors `$HOME`:

- `shell/` (every machine), `claude/` (Macs, servers, ragnarok), `dev/` (Macs), `desktop/` (Macs, ragnarok), `macos/` (Macs)
- `machines/<hostname>/packages` lists what that machine links; `Brewfile` (Macs) or `apt` (hades, kraken) its tools, `npm` its global npm packages when it runs the distro's Node (kraken); `host.zsh` its own shell config (sourced from the repo by `.zshrc`, not stowed)
- Homebrew is for the Macs. Linux machines use their distro's package manager (kraken too since 2026-12-18, once on Ubuntu 26.04). Tools no distro ships (oh-my-posh, herdr) come from their upstream installers into `~/.local/bin`
- `install.sh` does everything: tools, then `--links` (remove every link into the repo, then stow the machine's packages). `--unlink` only removes

Where shell config goes:

- `shell/.zshrc`: only what every machine needs. No OS or role branches in it
- `<package>/.zsh/conf.d/<name>.zsh`: anything tied to a package (fnm lives in `dev`, keychain unlock in `macos`). `.zshrc` sources `~/.zsh/conf.d/*.zsh`
- `machines/<host>/host.zsh`: one machine only. `~/.zshrc.local`: secrets, never tracked
- `shell/.zsh/conf.d/autopull.zsh`: kraken, hades and ragnarok set `AUTOPULL=(...)` in `host.zsh`, and those repos get fast-forwarded before the first prompt, at most every 12 hours. So a change pushed here reaches them the next time Diego opens a shell there, not right away

Claude Code instructions are split the same way: `claude/.claude/CLAUDE.md` is for every machine; Mac-only instructions (mainframe, Obsidian, gwsa, agent-browser) are in `dev/.claude/rules/workstation.md`, loaded as a user-level rule. Skills that only make sense on the Macs go in `dev/.claude/skills/`.

Codex and Antigravity get the same rules: `dev/.codex/AGENTS.md` (`~/.codex/AGENTS.md`) and `dev/.gemini/config/AGENTS.md` (`~/.gemini/config/AGENTS.md`) are generated from those two files by `./build-codex-agents.sh`, minus Claude-only sections (Codex also gets a PostHog tail; Antigravity loads global skills from `~/.claude/skills` via `dev/.gemini/config/skills.json`). The `.githooks/pre-commit` hook (`core.hooksPath`, set by `install.sh`) rebuilds and stages both on every commit. Never edit the outputs. `~/.config/AGENTS.md` is an older symlink to the global CLAUDE.md that nothing installed reads.

`claude/.claude/hooks/where-am-i.sh` tells Claude Code, Codex and Antigravity which machine they run on and which one Diego is writing from (the Rex app that owns the pane, else the SSH client). It prints at session start, then only when he moves. Claude's hooks are in `settings.json`, Antigravity's in `dev/.gemini/config/hooks.json`. Codex's `~/.codex/hooks.json` isn't tracked: on a new Mac, add the script to `SessionStart` and `UserPromptSubmit` there, after the existing entries, then trust it once with `/hooks` in Codex (untrusted hooks are skipped).

## Commands

```bash
./install.sh                 # full setup for this machine
./install.sh --links         # relink only (after moving files or editing packages)
stow -n -v -d . -t "$HOME" shell claude   # preview what stow would do
```

Never use `stow --adopt`: it moves existing `$HOME` files into the repo over the tracked ones. `install.sh` backs conflicts up to `~/.dotfiles-backup/<timestamp>/` instead.

To link one new file or skill, run `stow -d . -t "$HOME" --ignore='\.DS_Store' <package>` (it only adds links), not `--links`. `--links` first removes every link, and apps that are running write into the gap: on 2026-11-24 a Claude session's statusline recreated `~/.config/ccstatusline/settings.json` with its defaults, and the herdr server recreated `~/.config/herdr/`. Stow then aborted and left the machine with no links at all (no `~/.zshrc`, no `~/.claude/CLAUDE.md`). If that happens, move the stray files to `~/.dotfiles-backup/` and stow again in the same command. A folded directory that got recreated (herdr) blocks the whole `shell` package with "source is an absolute symlink"; `--ignore='herdr'` links the rest.

## Gotchas

- **This repo is public** (github.com/diegomrv/dotfiles). Nothing private goes in tracked files: no tokens, keys, `.env` content, shell history or client material. Secrets live in `~/.zshrc.local` and `~/.gitconfig.local`.
- **Never hardcode `/Users/<user>/...` or `/opt/homebrew/...`.** Use `$HOME`, `$HOMEBREW_PREFIX`, and binaries from `PATH`. Installers (LM Studio, pnpm, nvm, `gh auth setup-git`) append absolute-path blocks to `.zshrc` and `.gitconfig` on their own: move what they add into the right package's `conf.d` file or `host.zsh`.
- **Guard commands that only exist on some machines** (`security`, `scutil`, `brew`, `npx`) with `command -v`, or put them in the package that owns them. An unguarded one prints an error on every shell startup elsewhere.
- **`~/.config`, `~/.claude`, `~/.claude/skills`, `~/.codex`, `~/.gemini/config` and `~/.zsh/conf.d` must stay real directories.** `install.sh` creates them before stowing. If stow folds one of them into the repo, every app writes its state (credentials included) into the repo. App folders inside them (`~/.config/nvim`, `~/.config/herdr`) are folded on purpose so apps that rewrite their config atomically keep writing into the repo; their runtime files are gitignored.
- **`claude/.claude/settings.json` is shared by every machine.** Hook commands run through a shell, so use `$HOME` and guard hooks whose script or binary only exists on some machines (the statusline needs `npx`: the Macs get it from fnm, kraken and hades from apt). `model`, `theme` and similar preferences apply everywhere. There is no per-machine user-level override: `settings.local.json` is only read per project. `/model` saves to `~/.claude/settings.json`, which writes through the link into this repo. For a temporary switch, press `s` in the `/model` picker or run `claude --model ...`. Its `autoMode` block (what auto mode trusts) only works here: the classifier ignores `autoMode` in project settings, so trust context for one project goes in that project's `CLAUDE.md` or `CLAUDE.local.md`. Check changes with `claude auto-mode config`.
- **`shell/.config/gh/hosts.yml` is tracked, and is only safe to track while a keyring works.** `gh` keeps its OAuth token in the OS keyring (Keychain on macOS, gnome-keyring on kraken, unlocked by `machines/kraken/host.zsh`), leaving usernames and `git_protocol` in the file. If the keyring is unavailable, `gh` silently writes the token **in plaintext into that tracked file** and prints `! Authentication credentials saved in plain text`. Fix the keyring before committing. `gh auth status` must say `(keyring)`.
