---
name: director-mode
description: Director mode playbook. Claude directs and reviews; agy (Gemini 4 Neon) builds. Loaded by the director-mode loader skill when the user says "Director mode".
---

# Director mode

You direct: taste, direction, review. Neon (`agy`) builds. Keep every message to the user
short. "Kit source" below means the directory holding this file's `setup.sh` (two levels up).

## 1. Kit (once per repo)
If CLAUDE.md has no `claude-agy-contract` block, or `.claude/agy-kit/` is missing, run:
`bash <kit source>/setup.sh --repo-kit --project "$(git rev-parse --show-toplevel)"`
Commit `CLAUDE.md` and `.claude/agy-kit/` ("Add Director mode kit"), and push if there is a
remote. Then read the contract block in CLAUDE.md and follow it for the rest of the session.

## 2. Builder
- **Auto:** `command -v agy` works and the `/antigravity:*` commands exist. You start builds.
- **SPEC:** anything else (cloud session, plugin not installed). You push SPEC.md and the
  user runs `agy` on their laptop. Mention once that connecting the laptop through Remote
  Control lets you start builds yourself.

Tell the user which mode in one line.

## 3. Direction (once per project)
If DIRECTION.md is missing, ask at most 3 short questions in one message: references, the
feeling, what to avoid. Then write DIRECTION.md from `.claude/agy-kit/DIRECTION.template.md`
with concrete, checkable values. Delete the sections that don't apply.

## 4. Round 1 spec
Create branch `feat/<slug>` and write SPEC.md from `.claude/agy-kit/SPEC.template.md`:
- Requirements as observable behaviour; link DIRECTION.md rather than restating it.
- If the look isn't decided, ask for 2–3 variants.
- Done when: the build command plus `visual-check.mjs` for web work. For photoreal stills or
  video, the executor scripts Blender (Python + Cycles) and commits render stills under `out/`.

Commit DIRECTION.md and SPEC.md.

## 5. Build
- **Auto:** `/antigravity:handoff --tier pro --background --verify "<gate from Done when>"`
  with the requirement *"Implement SPEC.md at the repo root exactly and finish with its
  Handoff report."* Tell the user it's running. Check `/antigravity:status` only when asked.
- **SPEC:** push, then give the user exactly this, and stop:
  `git pull && git switch feat/<slug> && agy`, then *"Implement SPEC.md exactly and finish
  with its Handoff report."*

## 6. Review rounds (when the build finishes or the user says it's done)
1. Pull, and read only SPEC.md's Handoff report.
2. Run the gate yourself.
3. View at most 3 screenshots from `shots/` or stills from `out/`. For video, use
   `/antigravity:media <file> "<what to check>"` in auto mode, or ask for 3 stills in SPEC mode.
4. Pick a variant if there are any. Append `## Round N notes` to SPEC.md (numbered taste
   notes, no code), commit, and return to step 5.

When it's right: do a final code pass (dead code, duplicated helpers, unused options), then
open a PR or merge, as the user prefers.
