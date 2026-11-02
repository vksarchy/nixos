# howcopy

Terminal drill game: an LLM drill instructor (TOC ACTUAL) feeds you everyday
civilian situations — dead coffee makers, traffic jams, surprise-party
logistics — and you send them back as tight tactical radio traffic, SEAL Team
style. Every transmission is graded on a 20-point rubric and coached with a
model version.

```
[LEVEL 1 — SCENARIO 1]  (logistics)

You're driving to meet Bravo 2 for lunch. Highway traffic is
stopped dead — accident two miles ahead. You'll be about 15
minutes late.

Transmit to: Bravo 2
Mission: Report the delay and give a new ETA.

Bravo 1 > Bravo 2, this is Bravo 1. Be advised, currently static
on the highway due to an accident. ETA delayed 15 mikes. Over.

📡 TRANSMISSION REVIEW — SCORE: 19/20  Solid copy, operator-level.
```

## Demo

One full exchange, unedited, graded by the `deepseek` backend:

```
[LEVEL 1 — SCENARIO 1]  (health)

You're at the gym. You tweaked your lower back on the second set. Nothing serious, but you're cutting the workout short and heading home.

Transmit to: Bravo 2
Mission: Report the minor injury and your intention to return to base.

Send your transmission, Bravo 1. TOC standing by. Over.
Bravo 1 > bravo 2, this is bravo 1, tweaked muscle at pt, momentum down, rtb now. over.

──────────────────────────────────────────────────────────────
📡 TRANSMISSION REVIEW — You're at the gym

SCORE: 16/20  Good traffic, minor discipline issues.
  Radio Procedure        4/5  ████░
  Brevity                5/5  █████
  Terminology            3/5  ███░░
  Clarity & Mission Fit  4/5  ████░

✅ WHAT WORKED
  • Clean bookends: "bravo 2, this is bravo 1" opens, "over" closes. That handshake is textbook and you nailed it on the first try.
  • Ruthless brevity — fourteen words, nothing wasted. Every element earns its slot: who, what, status, intent.
  • Correct RTB usage: "rtb now" tells Bravo 2 your intention and your timing in one shot.

⚠️  WHAT NEEDS WORK
  • "tweaked muscle" is a little vague, Bravo 1 — and it leaves out location. Try "Be advised: lower back strain, sustained at PT" so Bravo 2 knows what hurts and where without a follow-up question.
  • "momentum down" is creative but a hair ambiguous. Recommend "cutting PT short" or "standing down from PT" — those parse instantly.
  • No "Be advised" to flag the report. A one-word buffer tells the receiver to pay attention before the SITREP lands: "Be advised, minor lower back strain."

🎯 MODEL VERSION
  "Bravo 2, this is Bravo 1. Be advised: minor lower back strain at PT, cutting the workout short. No medevac needed, RTB now — ETA 20 mikes. How copy? Over."

📖 WHY IT WORKS
  It follows the four-line skeleton: ADDRESS ("Bravo 2, this is Bravo 1"), REPORT ("Be advised: minor lower back strain at PT") names the injury and location; ACTION ("cutting the workout short," "RTB now — ETA 20 mikes") gives condition and timing; CLOSE ("How copy? Over") hands the traffic back. It also preempts the obvious question — is this serious? — with "No medevac needed," which is exactly the proportionate tone for a tweaked back.

  — TOC: Good traffic, Bravo 1 — tight, fast, and home in fourteen words. Polish the injury report and you're running clean. Drink water, stretch that back.
──────────────────────────────────────────────────────────────
```

Grading is generated fresh each time, so your coaching will differ.

## Run it

```sh
nix run github:vksarchy/howcopy
```

Or from a clone: `nix run .` — or anywhere with Python:

```sh
pip install . && howcopy
```

On Windows (Python 3.10+), same install, from PowerShell or cmd:

```powershell
py -m pip install .
howcopy
```

Windows Terminal or VS Code's terminal are recommended — the game enables
ANSI colors and UTF-8 output for legacy cmd.exe automatically at startup,
but emoji still need a modern font.

## Grading backends

Auto-detected in this order (force with `--backend`):

| Backend | Needs | Notes |
|---|---|---|
| `deepseek` | A DeepSeek key (see below) | Full experience: levels 1–5 including dynamic net traffic. Talks to DeepSeek's Anthropic-compatible endpoint (`https://api.deepseek.com/anthropic`) via the `anthropic` SDK. Model via `HOWCOPY_DEEPSEEK_MODEL` (default `deepseek-v4-flash`; `deepseek-v4-pro` works too but its tool-call arguments come back empty ~40% of the time — retried automatically, but flash doesn't need the retry). |
| `anthropic` | `ANTHROPIC_API_KEY` (or an `ant auth login` profile) | Full experience: levels 1–5 including dynamic net traffic where TOC and Bravo 2 talk back. Model via `HOWCOPY_MODEL` (default `claude-sonnet-5-5`; set `HOWCOPY_MODEL=claude-opus-5-5` for Opus). |
| `ollama` | Local Ollama server (`OLLAMA_HOST`, default `localhost:11434`) | Free, local. Model via `HOWCOPY_OLLAMA_MODEL` (default `llama3.1`). |
| `offline` | Nothing | Heuristic pattern grading, levels 1–3 only. |

### DeepSeek key

Resolved in order, first match wins — none of these should ever be a value
committed to the repo:

1. `HOWCOPY_DEEPSEEK_API_KEY` — raw key in the environment.
2. `HOWCOPY_DEEPSEEK_API_KEY_FILE` — path to a file holding the key, e.g. an
   agenix-decrypted secret at `/run/agenix/deepseek-key`. This is the
   recommended path for a NixOS setup: keep the key as an agenix secret in
   your system flake, point this var at the decrypted path, and the raw key
   never touches the shell environment or a public repo.
3. `DEEPSEEK_API_KEY` — plain fallback if something else already exports it.

Legacy `PLAINSPEAK_*` environment variables still work as a deprecated
fallback (with a warning) — the project was renamed from `plainspeak`.

## Gameplay

- **Difficulty ladder** — climbs every 3 scenarios: basic SITREP → report with
  options → multi-phase plans → dynamic back-and-forth traffic → full
  multi-station net discipline with garbled transmissions.
- **Rubric** — Radio Procedure, Brevity, Terminology, Clarity & Mission Fit,
  each /5.
- **Commands**
  - `SITREP` — your running stats
  - `AUDIBLE` — swap the current scenario
  - `STAND DOWN` — end the session with a final debrief
- Performance summary every 5 scenarios.

## Packaging note

The flake overrides nixpkgs' `anthropic` package with `doCheck = false`: its
check phase depends on `inline-snapshot`, which currently has 3 failing tests
in nixpkgs-unstable. Runtime behavior is unaffected; drop the override once
upstream is fixed.

Fictional and lighthearted — a language-style game about daily life, not
tactical instruction.
