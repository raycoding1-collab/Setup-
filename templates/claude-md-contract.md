## Claude ↔ agy delegation contract (stretch Claude Pro + Google AI Pro)

**Roles.** You (Claude) direct and review: specs, architecture, visual/aesthetic direction, tricky debugging, final review. `agy` (Gemini 4 Neon) builds: scaffolding, multi-file implementation, test loops, long builds/renders.

**Chunk size.** Delegate whole features or test-covered tasks, never file by file (measured 1.3–1.7× *more* costly than doing it yourself).
- Feature whose tests define "done" (~200+ lines): `/antigravity:handoff --tier pro <requirement>`. Handoff ignores `default_tier`, so always pass `--tier pro` for builds.
- Batched edits without a test gate: `/antigravity:delegate --tier pro --mode accept-edits --dir . <the whole batch; edit files only, no shell>`. Needs tests/shell: `--yolo`, on a branch.
- Reads, inventories, routine bulk (renames, boilerplate, docs): `--tier flash` (Gemini 4 Hydrogen). Hardest reasoning: add `--effort xhigh`.
- Small edits (< ~100 lines) or judgement calls: do them yourself; delegation loses below break-even.

**Context discipline.** Pass `--dir`, never paste files into a delegation. Add `--digest` to every read/analysis. After a build, review `git diff --stat`, then only the diffs that matter, or the rendered artifact. Never read raw agy logs or re-read files agy touched just to "check".

**Verify.** Never trust agy's "done": run the tests/build yourself, and `git status` after every write delegation, including failed or timed-out ones.

**Safety.** Write delegations run on a feature branch or worktree with a clean tree. `agy-handoff` and `--yolo` skip all agy permission prompts machine-wide: never on the default branch, never with secrets in the workspace.

**Long runs.** Anything that may pass ~8 min (Bash caps at 10): `/antigravity:handoff --background …` or `agy-job start …`, keep working, then `/antigravity:status` and `/antigravity:result <id>`. Don't poll in a loop.

**Quota signals.** Exit 10 or `AGY_SIGNAL … QUOTA_EXHAUSTED` means the Google quota is spent: retry that task on `--tier flash` or park it as a SPEC.md. Ask before redoing a build on Claude.

**Creative work: you have the taste, Neon does the reps.**
- Once per project, write `DIRECTION.md` at the repo root from `{{KIT}}/DIRECTION.template.md`: concrete, checkable rules, not adjectives. Specs link it; never restate taste per task.
- Gate visual specs on `node {{KIT}}/visual-check.mjs --serve "<dev cmd>" --url <url> --routes "<routes>"` and pass that as the handoff's `--verify`.
- Judge output, not code: view at most 3 images from `review/round-N/` (or `shots/`), desktop first. For video/audio, use `/antigravity:media <file> "<what to check>"` and read only its digest.
- Undecided look: ask Neon for 2–3 variants (`/?v=1..3`, presets or alternate cuts), view them, pick one, and have Neon delete the rest.
- Feedback is a numbered taste list appended to SPEC.md as `## Round N notes`, then hand it back to Neon. Fix things yourself only when it's a one-liner.
- Renders, exports and asset pipelines always run in the background (`agy-job start …`).

**Paste mode (app / cloud, or no plugin).** When the `/antigravity:*` commands are unavailable: keep `NEON.md` (from `{{KIT}}/NEON.template.md`, every `<...>` filled), `DIRECTION.md` and `SPEC.md` at the repo root, push, and give the user one unchanging line to paste into Antigravity: *"Read NEON.md on branch `<branch>` and do the next round."* When they say "round N is done": pull, read only SPEC.md's Handoff report and at most 3 images in `review/round-N/`, append `## Round N+1 notes`, push, and tell them to paste the same line again.
