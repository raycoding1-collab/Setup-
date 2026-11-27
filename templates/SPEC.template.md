# SPEC: <feature title>

> **Executor (agy):** implement this spec end to end on the current branch, inside this repo only.
> Follow `DIRECTION.md` for every visual decision; where it is silent, choose the quieter option.
> Do not edit the tests listed under "Done when" to make them pass. Reuse existing code; add no
> dead code, duplicated helpers or options nobody asked for. When finished, fill in
> **Handoff report** below, commit on this branch, and push if a remote exists.
>
> **Human, terminal 2:** `git checkout <branch> && agy`, then type:
> `Implement SPEC.md exactly and finish with its Handoff report.`

Branch: `feat/<slug>` · Base: `main` · Model: Gemini 4 Neon (High) · Direction: `DIRECTION.md`

## Goal
<1–3 sentences: the user-visible outcome.>

## Context
- <Architecture, conventions, modules to reuse: names and paths only, no pasted code.>

## Requirements (observable behaviour)
1. <What must be true afterwards: what the viewer sees, hears, can do.>

## Constraints
- New dependencies allowed: <none | list>.
- Performance budget: <e.g. 60 fps on <device>, LCP < 2.5 s, bundle < 300 KB gz, scene < 500k tris>.

## Variants (optional: use when the look isn't decided yet)
Build <2–3> variants of <the hero / lighting preset / opening cut>, differing in <what>.
Expose them as <routes `/?v=1`, `/?v=2`, `/?v=3` | presets | alternate renders `out/cut-a.mp4`, `out/cut-b.mp4`>.
Claude picks one; the executor then deletes the others.

## Done when
- [ ] `<build command>` passes.
- [ ] Web: `node {{KIT}}/visual-check.mjs --serve "<dev command>" --url <url> --routes "<routes>"`
      passes (no console/page errors or failed requests; screenshots in `shots/`).
- [ ] 3D / video: <render or export exists at `<path>`, <duration / resolution / fps>, no dropped frames>.
- [ ] These tests pass unmodified: `<paths, if any>`.

## Out of scope
- <Things the executor must not touch.>

---

## Round notes (Claude appends a numbered taste list after each review)
<!-- ## Round 2 notes
1. Shadows too soft under the product: contact shadow opacity up, radius down.
2. Hero reveal: 900 ms with the DIRECTION ease-out, not linear. -->

## Handoff report (executor fills in, newest round first)
- **Summary:**
- **`git diff --stat`:**
- **Verify output (last 20 lines):**
- **Screenshots / renders:** <paths only>
- **Open questions / known gaps:**
