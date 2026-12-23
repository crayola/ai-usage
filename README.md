# AI Usage

Quota snapshot for Claude Code, Codex and agy: a terminal command and a macOS menu-bar app.

Each bar spans a whole quota window: the fill is usage and the white tick is now. Fill past the tick means
usage is ahead of an even pace; a tick near the right end means the reset is close. Colour shows only quota
left (amber from 75 %, red from 90 %), never pace.

Weekly fills are shaded by age: the brighter a stretch, the more recently it was used (last 30 minutes, hour,
6 hours, then day by day back to 6 days); hover a weekly bar in the app for the points behind each shade. Every
run adds its readings to `~/.cache/ai-usage/history.jsonl` (kept 7 days) and imports Codex's own session logs,
and a span the history only partly covers counts from its first reading, a minimum shown as `≥`; use of
unknown age shows in the darkest shade. Spans reaching back past the window's
start are exact without history: the window began at 0. Codex and agy report whole points, Claude tenths.

## Terminal

`bin/ai-usage` (symlinked from `~/.local/bin/ai-usage`). `--json` prints the snapshot the app reads.

Sources: Claude's OAuth usage endpoint with Claude Code's Keychain token (cached in `~/.cache/ai-usage/`
because it rate-limits quickly), `account/rateLimits/read` on a short-lived `codex app-server`, and
`agy usage`.

<img width="646" height="171" alt="image" src="https://github.com/user-attachments/assets/e97f1912-daf8-40f3-9d7f-625dd3b3def1" />


## Menu-bar app

```sh
./scripts/install.sh                     # build, install to ~/Applications/AI Usage.app, open
'build/AI Usage.app/Contents/MacOS/AIUsage' --render-preview build/preview.png   # deterministic UI preview
```

The menu bar shows the tightest quota's usage. Click for the card; right-click to refresh, toggle Open at
Login or quit. It refreshes every 5 minutes, on wake, and on opening if the data is over a minute old.

The build bundles a copy of `bin/ai-usage` and records the Python 3.10+ on PATH; reinstall after changing
either. The app runs codex and agy from `/opt/homebrew/bin`.

<img width="398" height="635" alt="image" src="https://github.com/user-attachments/assets/98bef02e-a05a-4c2a-85bc-b9c8ec3aa944" />


Shamelessly vibe coded in December 2026 because why not.
