# Claude directs, agy builds

Setup kit for a quota-stretching workflow: **Claude Code (Claude Pro)** writes specs, sets
architecture and visual direction, debugs the hard parts and reviews. **Antigravity CLI `agy`
(Google AI Pro, Gemini 4 Neon)** does the heavy building. The bridge is the community plugin
[`yuting0624/antigravity-for-claude-code`](https://github.com/yuting0624/antigravity-for-claude-code)
(v0.31.3, tracks agy up to 1.5.16).

## Where to run it

On **your own machine**: macOS, Linux or **WSL**. Claude Code on the web runs in a cloud
container where `agy` and your Google sign-in don't exist. From there, use the SPEC.md flow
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

## What `setup.sh` does

| Step | Change | Where |
|---|---|---|
| 1. Audit | OS/shell; agy on PATH, version (warns below 1.5.7), `agy models` sign-in, **Neon and Hydrogen present?** | read-only |
| 2. Plugin | `claude plugin marketplace add` + `install`; options `default_tier=pro` (Neon) and `usage_log` | `~/.claude/settings.json` |
| | Auto-allow only `agy-job status/result/list` and `agy-doctor`. Launching a delegation still asks once | `~/.claude/settings.json` |
| 3. agy permissions | `write_file(<real absolute project path>)`; with `--test-rule`, also `command(npm test)` or the like. Warns about leftover `<placeholder>` or empty rules | `~/.gemini/antigravity-cli/settings.json` |
| 4. Contract | Delegation rules between markers, plus the SPEC template. Asks **global** (all local projects) or **repo** (commit it so Claude Code on the web sees it too) | `~/.claude/CLAUDE.md` or `<repo>/CLAUDE.md` |
| 5. Smoke test | `agy-delegate --tier pro --read-only --digest` in your project. Checks the digest came back, `AGY_USAGE.model` is Neon, and `git status` didn't change | read-only |

Every edited file is first copied to `<file>.bak.<timestamp>`, and only when something changes.
Flags: `--project <dir>` (repeatable), `--claude-md global|repo|skip`, `--test-rule`,
`--skip-plugin`, `--skip-smoke`, `--spec-only`, `--yes`, `--dry-run`.

## Daily cheat sheet (inside Claude Code)

| You want | Command |
|---|---|
| A test-covered feature built on Neon | `git switch -c feat/x`, then `/antigravity:handoff --tier pro --background <requirement>` |
| A batch of edits / bulk work | `/antigravity:delegate --tier pro --mode accept-edits <whole batch>` (use `--tier flash` for routine work) |
| A question about the repo, cheaply | `/antigravity:delegate --tier flash --read-only --digest <question>` |
| Check or collect a long run | `/antigravity:status` · `/antigravity:result <id>` · `/antigravity:cancel <id>` |
| A second opinion on agy's diff | `git diff --stat`, then `/antigravity:review` |

## SPEC.md flow (two terminals, or cloud Claude + local agy over GitHub)

1. Claude writes `SPEC.md` from the template on a feature branch, commits, pushes, and stops.
2. You: `git switch feat/<slug> && agy`, then type *"Implement SPEC.md exactly and finish with its
   Handoff report."* agy commits and pushes.
3. Claude pulls, reads only the Handoff report, reviews `git diff main...HEAD`, and runs the gate.

Because both sides push to the same GitHub, step 1 can happen in a Claude Code web session
and step 2 on your laptop.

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
- `templates/SPEC.template.md`: the handoff template for the manual flow.
