# station

Two small bash scripts over [tmux](https://github.com/tmux/tmux) for running
several coding agents and dev servers at the same time, without them getting in
each other's way.

- **`station`** opens the same working layout for whatever repo you're standing
  in. Detached sessions survive closing your terminal.
- **`wt`** creates a git worktree that actually runs: dependencies, env files
  and its own ports are wired up for you.

Stack: bash, tmux, git.

Nothing is installed system-wide. No daemon, no root, no dependencies beyond
tmux, bash and git.

## The problem

Two agents in one checkout overwrite each other's edits and fight over git's
index — and because both confidently report success, you often don't notice
until the diff is nonsense. The fix is a worktree per agent, but a bare
`git worktree add` gives you a checkout that doesn't run: no `node_modules`, no
`.env`, and a dev server that binds the port the main checkout is already using.

`wt` fills those gaps. `station` gives every project the same window layout so
the habit transfers instead of restarting with each repo.

## Install

```bash
git clone https://github.com/simas-g/station.git ~/projects/station
cd ~/projects/station
./install.sh --tmux-conf
```

`install.sh` symlinks `bin/station` and `bin/wt` into `~/.local/bin`, so
`git pull` updates them in place. `--tmux-conf` also links `tmux.conf` to
`~/.tmux.conf`, backing up any existing one to `~/.tmux.conf.bak`. Leave that
flag off to keep your own tmux config — the scripts work either way, you just
won't get the key bindings below.

`./install.sh --uninstall` removes the links.

## station

```bash
cd any-git-repo
station plan       # show what it would do; change nothing
station            # create the session, or attach if it already exists
station ls         # every session on the machine, marking the one you're in
station kill       # tear down this project's session
station --no-servers
```

Run it from anywhere inside a repo — it finds the root with `git rev-parse`.
The session is named after the repo directory.

Every project gets the same first three windows, so muscle memory carries over:

| Window | Holds |
|---|---|
| 1 `agents` | repo root, split into two panes — one agent per pane |
| 2 `git` | repo root, so a long `git log` never eats an agent's scrollback |
| 3 `shell` | repo root, scratch space |
| 4+ | one window per service |

### How services are found

`station` reads `package.json` at the repo root and one level down:

| Script it finds | What happens |
|---|---|
| `dev`, `start:dev`, `develop`, `serve` | started for you |
| `start`, `watch`, or a `docker-compose.yml` | window opens with the command **typed but not run** |
| a `.station` file at the repo root | that file wins; detection is skipped entirely |

The split matters: a dev server is safe to start, a test watcher or an Expo
bundler is not. Nothing heavy boots because you opened a terminal.

`node` is only invoked to parse `package.json`, and only when one exists — a
Python or Go repo just gets the three standard windows.

## Declaring services explicitly: `.station`

Detection reads scripts, not ports. Put a `.station` at your repo root when you
need control — one window per line, `name  dir  command...`, where `-` opens a
plain shell:

```
front   front   npm run dev -- -p $((3000 + STATION_PORT_OFFSET))
api     api     PORT=$((4000 + STATION_PORT_OFFSET)) npm run start:dev
mobile  mobile  -
```

See [`examples/station.example`](examples/station.example).

### The port offset

`$STATION_PORT_OFFSET` is exported into every pane: **0** in the main checkout,
**10, 20, 30 …** in each worktree. Do the arithmetic in `.station` and one
committed file serves every copy of the repo — the main checkout keeps whatever
ports you registered with outside services, and worktrees never collide.
Nothing has to be edited per worktree.

Commands in `.station` are passed through to the pane's shell verbatim, so the
`$(( ))` is evaluated there, at the moment the window opens — not baked in when
the file is read.

## wt

```bash
wt new feature/foo          # create and wire up a worktree
wt new feature/foo --up     # ...and open its station too
wt new feature/foo --from main
wt ls                       # this project's worktrees and their offsets
wt rm feature-foo           # remove it; the branch is kept
cd "$(wt cd feature-foo)"
```

Worktrees are created in a sibling directory, `<repo>-worktrees/<slug>`, and
their sessions are named `<project>-<slug>` so two projects can both have a
`fix-login` worktree. Run `wt` from anywhere inside the repo, including from
inside another worktree — it always measures from the main checkout.

### What it wires up

| Thing | How | Why |
|---|---|---|
| `node_modules` | hard-link clone (`cp -al`) | **A symlink breaks Turbopack** — it fails with `Next.js package not found`. Hard links are a real directory tree, cost no meaningful disk, and take about two seconds. |
| `.venv` | symlink | Its scripts contain absolute paths, so a copy would point at the wrong tree. |
| `.env`, `.env.development` | symlink | Gitignored, so a fresh worktree has none and nothing boots. Symlinked, so rotating a secret once covers every copy. |
| `.station`, `.station-init` | symlink if not committed | So a worktree gets them even before you commit them. |
| `.env.station` | generated | Records the offset and session name. Matches the usual `.env.*` gitignore rule, so it stays out of `git status`. |
| your `.station-init` | executed | Anything else this project needs. |

If `package.json` changes on a branch, run a real `npm install` in that
worktree — it breaks the hard links only for the files it replaces.

## Per-worktree setup: `.station-init`

Optional, at the repo root. `wt` runs it inside each new worktree with
`WT_PATH`, `WT_SLUG`, `WT_BRANCH`, `WT_INDEX`, `STATION_PORT_OFFSET` and
`MAIN_REPO` exported, working directory set to the worktree.

Typically it writes an env file telling the app its own address — a Next.js app
serving on `:3010` that still thinks it lives on `:3000` will hand out links to
the wrong instance halfway through a flow. See
[`examples/station-init.example`](examples/station-init.example).

### When station refuses to start anything

In a worktree with a non-zero offset and **no** `.station` file, `station` opens
the windows but starts nothing, and says why. Auto-detection can't know your
ports, so starting the detected commands would collide with the main checkout.
That refusal is the signal to add a `.station`.

## Key bindings

From `tmux.conf`, installed only if you pass `--tmux-conf`. The prefix is
`Ctrl-a` — press it, release, then press the command key.

| Keys | Does |
|---|---|
| `Alt-1` … `Alt-9` | jump to that window, no prefix |
| `Alt-arrows` | move between panes, no prefix |
| `prefix` `|` / `-` | split side by side / top and bottom |
| `prefix` `z` | zoom a pane fullscreen; press again to restore |
| `prefix` `d` | detach — everything keeps running |
| `prefix` `S` | tree of every session; `x` kills what's selected |
| `prefix` `/` | search the scrollback |
| `prefix` `e` | type into every pane at once (toggle) |
| `prefix` `r` | reload the config |
| `prefix` `?` | every binding tmux currently has |

Also on: mouse mode, 100,000 lines of scrollback per pane, vi copy mode
(`v` select, `y` yank to the system clipboard), and activity highlighting — a
window that printed something while you were looking elsewhere turns pink, which
is the point when several agents are running.

## Requirements and caveats

- bash, git, and tmux **3.2 or newer** (`prefix S` and some styling need it).
- `node` only for `package.json` detection, and only when one exists.
- Developed and used on **WSL2, Ubuntu 22.04**. It should be fine on any Linux
  and on macOS with a modern bash, but that isn't regularly exercised.
- Clipboard yanking relies on your terminal supporting OSC 52. Windows Terminal
  does.
- `station`'s argument parsing only inspects the first argument, so flags don't
  combine: `station plan --no-servers` silently ignores the second one.
- Hard-linking `node_modules` needs the worktree on the same filesystem as the
  main checkout, which the default `<repo>-worktrees` sibling always is.

## Things it deliberately does not do

- It does not manage your dotfiles, shell, or prompt.
- It does not wrap `git`. `wt` only calls `git worktree`.
- It does not try to detect Python, Go, or Rust services. Those repos get the
  three standard windows, and a `.station` file if you want more.

## Licence

MIT — see [LICENSE](LICENSE).
