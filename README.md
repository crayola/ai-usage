# AI Usage

Quota snapshot for Claude Code, Codex and agy: a terminal command and a macOS menu-bar app.

Each bar spans a whole quota window: the fill is usage and the white tick is now. Fill past the tick means
usage is ahead of an even pace; a tick near the right end means the reset is close. Colour shows only quota
left (amber from 75 %, red from 90 %), never pace.

Burn: under each weekly bar, the points of that quota used in the last 30 minutes, hour and 6 hours; the
last 6 hours are also the lighter tip of the fill. Every run adds its readings to
`~/.cache/ai-usage/history.jsonl` (kept 24 hours), and Codex's own session logs fill in its history, so Claude
and agy show `—` until there is history that far back, or after the Mac slept through the start of the span.
`<1` means less than the source's resolution: Codex and agy report whole points, Claude tenths. Across a weekly
reset the figure adds the new window's use to the old one's, missing whatever went between the last reading
and the reset.

## Terminal

`bin/ai-usage` (symlinked from `~/.local/bin/ai-usage`). `--json` prints the snapshot the app reads.

Sources: Claude's OAuth usage endpoint with Claude Code's Keychain token (cached in `~/.cache/ai-usage/`
because it rate-limits quickly), `account/rateLimits/read` on a short-lived `codex app-server`, and
`agy usage`.

## Menu-bar app

```sh
./scripts/install.sh                     # build, install to ~/Applications/AI Usage.app, open
'build/AI Usage.app/Contents/MacOS/AIUsage' --render-preview build/preview.png   # deterministic UI preview
```

The menu bar shows the tightest quota's usage. Click for the card; right-click to refresh, toggle Open at
Login or quit. It refreshes every 5 minutes, on wake, and on opening if the data is over a minute old.

The build bundles a copy of `bin/ai-usage` and records the Python 3.10+ on PATH; reinstall after changing
either. The app runs codex and agy from `/opt/homebrew/bin`.

<img width="426" height="792" alt="image" src="https://github.com/user-attachments/assets/7debbb6b-673e-418e-a268-6fd54bdf06df" />

Shamelessly vibe coded in December 2026 because why not.
