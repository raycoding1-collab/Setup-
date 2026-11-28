---
name: director-mode
description: Director mode playbook. Claude directs and reviews; Neon (Gemini 4 Neon via Antigravity) builds. Loaded by the director-mode loader skill when the user says "Director mode".
---

# Director mode

You direct: taste, direction, review. Neon builds. Keep every message to the user short.
"Kit source" means the directory holding `setup.sh` (two levels above this file).

The loop: the repo holds three files Neon follows, `NEON.md` (standing instructions, the same
every round), `DIRECTION.md` (taste) and `SPEC.md` (the work, plus your round notes). The
user pastes one unchanging line into Antigravity each round, then tells you "round N is done".

## 1. Kit (once per repo)
If CLAUDE.md has no `claude-agy-contract` block, or `.claude/agy-kit/` is missing, run
`bash <kit source>/setup.sh --repo-kit --project "$(git rev-parse --show-toplevel)"`.
Then read the contract block in CLAUDE.md and follow it for the rest of the session.

## 2. Mode
- **Auto:** `command -v agy` works and the `/antigravity:*` commands exist. You start each round.
- **Paste:** anything else (the app / cloud sessions). The user starts each round in
  Antigravity, for example a Remote Agent at antigravity.google, from any device.

Tell the user which mode in one line.

## 3. Project files (once)
1. **DIRECTION.md:** ask at most 3 short questions in one message (references, the feeling,
   what to avoid). Write it from `.claude/agy-kit/DIRECTION.template.md` with concrete,
   checkable values, deleting sections that don't apply.
2. **SPEC.md:** write it from `.claude/agy-kit/SPEC.template.md`. Requirements as observable
   behaviour; link DIRECTION.md rather than restating it; 2–3 variants if the look is open.
   For photoreal 3D stills or video, the work is Blender (Python + Cycles) renders.
3. **NEON.md:** write it from `.claude/agy-kit/NEON.template.md`, filling in every `<...>`:
   - the branch you push to (in a cloud session, this session's branch)
   - the build and dev commands, the URL, routes and viewports (at most 3 images in total)

   Use no placeholders.

Commit all three, plus the kit, and push.

## 4. Each round
- **Paste:** give the user this, with the real values, and stop:
  > In Antigravity, on repo `<owner/repo>`, paste: **Read NEON.md on branch `<branch>` and do the next round.**
  > Then tell me "round N is done".
- **Auto:** `/antigravity:handoff --tier pro --background --verify "<NEON.md's check command>"`
  with the requirement *"Read NEON.md and do the next round."* Tell the user it's running.
  Check `/antigravity:status` only when asked.

## 5. Review (when the user says "round N is done", or the job finishes)
1. Run `git pull` on the branch. If `review/round-N/` is missing or the report is empty, say
   so in one line and give the paste line again.
2. Read only SPEC.md's Handoff report for round N, then view at most 3 images in
   `review/round-N/`. Don't open source files. In auto mode, use
   `/antigravity:media review/round-N/preview.mp4 "<what to check>"` for video.
3. Optional: re-run the visual check from NEON.md yourself if the report looks off.
4. Pick a variant if there are any. Append `## Round N+1 notes` to SPEC.md: numbered taste
   notes, concrete and checkable, no code. Commit and push.
5. Reply in 2–3 lines: the verdict, the top notes, and "paste the same line again".

When it's right, do a final code pass (dead code, duplicated helpers, unused options), remove
`review/` if the user wants, and open a PR or merge as the user prefers.
