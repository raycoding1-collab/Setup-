# Claude directs, agy builds

Setup kit for a quota-stretching workflow: **Claude Code (Claude Pro)** writes specs, sets
architecture and visual direction, debugs the hard parts and reviews. **Antigravity CLI `agy`
(Google AI Pro, Gemini 4 Neon)** does the heavy building. The bridge is the community plugin
[`yuting0624/antigravity-for-claude-code`](https://github.com/yuting0624/antigravity-for-claude-code)
(v0.31.3, tracks agy up to 1.5.16).

## Where to run it

On **your own machine**: macOS, Linux or **WSL**. Claude Code on the web runs in a cloud
container where `agy` and your Google sign-in don't exist. From there, use paste mode
below; the contract tells cloud Claude to do that automatically.

On **native Windows**, headless `agy -p` can hang with a 0-byte log (no ConPTY, plugin
issue #6). Use WSL, keeping repos under `~` rather than `/mnt/c`. Without WSL, the script
falls back to SPEC.md-only mode.

## Quick start

```bash
# 1. One-time: install agy and sign in (docs: https://antigravity.google/docs/cli/install)
curl -fsSL https://antigravity.google/cli/install.sh | bash   # -> ~/.local/bin/agy
agy            # choose "1. Google OAuth", sign in with your personal AI Pro account, /quit
               #   (no browser / SSH: agy acp --login)
agy models     # "Gemini 4 Neon (...)" must be listed

# 2. Everything else, from inside the project agy should build in:
git clone https://github.com/raycoding1-collab/Setup- ~/agy-kit
cd ~/code/your-project
~/agy-kit/setup.sh --dry-run    # preview every change
~/agy-kit/setup.sh              # do it; re-run any time, it's idempotent
```

Then restart Claude Code and run `/antigravity:setup`.

## Director mode (the shortcut)

Start any project with:

> **Director mode: build a photoreal watch 3D viewer**

or `/director-mode <what to build>`. Claude then:

1. adds the kit to the repo if it's missing (`CLAUDE.md` rules + `.claude/agy-kit/`), and commits it
2. picks the build mode: **auto** on your laptop (it starts Neon itself) or **SPEC** in the
   app (it pushes the project files and you paste one line into Antigravity)
3. asks up to 3 taste questions and writes `DIRECTION.md`
4. writes the round 1 `SPEC.md` on a feature branch, with 2–3 variants if the look is open
5. writes `NEON.md`, Neon's standing instructions for every round
6. gives you the line to paste, then reviews each round when you say *"round N is done"*

The playbook is [`skills/director-mode/SKILL.md`](skills/director-mode/SKILL.md). On the laptop,
`setup.sh` installs a small loader skill in `~/.claude/skills/director-mode/` that points at
your clone of this repo, so `git pull` keeps it current. In the cloud, the environment's setup
script clones this repo to `/opt/agy-kit` and installs the same loader in every session.

## What `setup.sh` does

| Step | Change | Where |
|---|---|---|
| 1. Audit | OS/shell; agy on PATH, version (warns below 1.5.7), `agy models` sign-in, **Neon and Hydrogen present?** | read-only |
| 2. Plugin | `claude plugin marketplace add` + `install`; options `default_tier=pro` (Neon) and `usage_log` | `~/.claude/settings.json` |
| | Auto-allow only `agy-job status/result/list` and `agy-doctor`. Launching a delegation still asks once | `~/.claude/settings.json` |
| 3. agy permissions | `write_file(<real absolute project path>)`; with `--test-rule`, also `command(npm test)` or the like. Warns about leftover `<placeholder>` or empty rules | `~/.gemini/antigravity-cli/settings.json` |
| 4. Contract | Delegation rules between markers, plus the kit files (SPEC + DIRECTION templates, `visual-check.mjs`). Asks **global** (all local projects) or **repo** (commit it so Claude Code on the web sees it too) | `~/.claude/CLAUDE.md` + `~/.claude/agy-kit/`, or `<repo>/CLAUDE.md` + `<repo>/.claude/agy-kit/` |
| 5. Smoke test | `agy-delegate --tier pro --read-only --digest` in your project. Checks the digest came back, `AGY_USAGE.model` is Neon, and `git status` didn't change | read-only |

Every edited file is first copied to `<file>.bak.<timestamp>`, and only when something changes.
It also installs the Director mode skill. Flags: `--project <dir>` (repeatable),
`--claude-md global|repo|skip`, `--test-rule`, `--skip-plugin`, `--skip-smoke`, `--spec-only`,
`--repo-kit` (kit files only, no agy checks: what Director mode runs in the cloud), `--yes`,
`--dry-run`.

## Daily cheat sheet (inside Claude Code)

| You want | Command |
|---|---|
| A test-covered feature built on Neon | `git switch -c feat/x`, then `/antigravity:handoff --tier pro --background <requirement>` |
| A batch of edits / bulk work | `/antigravity:delegate --tier pro --mode accept-edits <whole batch>` (use `--tier flash` for routine work) |
| A question about the repo, cheaply | `/antigravity:delegate --tier flash --read-only --digest <question>` |
| Check or collect a long run | `/antigravity:status` · `/antigravity:result <id>` · `/antigravity:cancel <id>` |
| A second opinion on agy's diff | `git diff --stat`, then `/antigravity:review` |
| Art direction for a new project | *"Write DIRECTION.md for this project"* |
| A review of a rendered video | `/antigravity:media <file> "<what to check>"` |

## Creative work: Claude has the taste, Neon does the reps

For 3D, interactive sites and video, taste only reaches Neon if it's written down, and
judging costs far fewer tokens than making:

1. **Once per project**, ask Claude to *"write DIRECTION.md"*: references, palette, type,
   motion, lighting and materials, video pacing, and a "Never" list, all concrete enough to
   check on a screenshot.
2. **Neon builds against it.** Visual specs are gated by `visual-check.mjs` instead of unit tests.
   It opens each route at desktop and mobile size, fails on console errors, page errors or
   failed requests, reports FPS, and saves small 1× screenshots to `shots/`:
   ```
   /antigravity:handoff --tier pro --background \
     --verify "node ~/.claude/agy-kit/visual-check.mjs --serve 'npm run dev' --url http://localhost:5173" <requirement>
   ```
   Each web project needs Playwright once: `npm i -D playwright && npx playwright install chromium`.
3. **Claude judges the output, not the code**: at most 3 screenshots, or for video
   `/antigravity:media out/cut.mp4 "pacing, glitches, audio"` (Gemini watches it, Claude reads
   the digest).
4. **Undecided look?** Neon builds 2–3 variants (`/?v=1..3`, lighting presets, alternate cuts) and
   Claude picks one.
5. **Taste notes** go into SPEC.md as `## Round N notes`, and Neon does the next round.

## Paste mode (the app, or any machine without the plugin)

The repo holds everything Neon needs: `NEON.md` (how to run a round, the same every time),
`DIRECTION.md` (taste) and `SPEC.md` (the work, plus Claude's round notes). Each round:

1. In Antigravity (for example a Remote Agent at antigravity.google, from any device), paste:
   **Read NEON.md on branch `<branch>` and do the next round.**
2. Neon builds, runs the checks, saves at most 3 images (or stills plus a small preview video)
   to `review/round-N/`, fills in the Handoff report, and pushes.
3. You tell Claude *"round N is done"*. Claude pulls, reviews only the report and those images,
   pushes `## Round N+1 notes` to SPEC.md, and you paste the same line again.

No laptop or extra network access is needed on the Claude side.

## Corrections to the original research prompt (checked against the plugin source)

- **The plugin's default tier is `flash` (Hydrogen), not Neon.** `setup.sh` sets `default_tier=pro`.
- **`agy-handoff` ignores `default_tier`.** It's hardcoded to `flash`, so always pass `--tier pro`
  for Neon builds. The contract says so.
- **`agy-handoff` always runs agy with `--dangerously-skip-permissions`**, so `permissions.allow`
  doesn't constrain it. Run handoffs on a branch or worktree only.
- **Gemini 4 needs a personal Google account on the consumer sign-in.** Google Workspace
  accounts get starter models only. If Neon is missing, the plugin silently falls back to
  Carbon, then Argon, then 3.1 Pro; the audit and smoke test make that visible.
- **Effort levels** are `low|medium|high|xhigh|max`; `max` is capped to `xhigh` on Neon.

## Files

- `setup.sh`: the installer described above.
- `templates/claude-md-contract.md`: the delegation contract inserted into CLAUDE.md. Edit it, then re-run.
- `templates/SPEC.template.md`: the handoff template, with visual gates, variants and taste rounds.
- `templates/DIRECTION.template.md`: the once-per-project art direction brief (web, 3D, video).
- `templates/visual-check.mjs`: the screenshot and console-error gate for visual work.
- `skills/director-mode/SKILL.md`: the Director mode playbook.
- `templates/NEON.template.md`: Neon's standing per-round instructions (sync, build, check, review package, push).
- `templates/director-loader.md`: the small loader skill installed on the laptop and in cloud sessions.
