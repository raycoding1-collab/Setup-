# NEON.md: standing instructions for the builder

> You are the builder (Gemini 4 Neon). Claude is the director: it writes the taste
> (`DIRECTION.md`) and the work (`SPEC.md`) and reviews what you push. Every time you are told
> "do the next round", do exactly this, start to finish, without asking questions. If something
> is ambiguous, choose the quieter option and note it in the Handoff report.

Branch: `<branch>` · Build: `<build command>` · Dev server: `<dev command>` at `<url>`

## Every round
1. **Sync:** `git fetch origin && git switch <branch> && git pull --ff-only`.
2. **Read:** `DIRECTION.md` (follow it for every visual decision) and `SPEC.md`. This round's
   task is SPEC.md's requirements plus its newest `## Round N notes` section. No notes yet
   means this is round 1. N is the round you are doing now.
3. **Build:** reuse existing code. No dead code, duplicated helpers or options nobody asked
   for. Never edit tests to make them pass. Stay inside this repo.
4. **Check:** run `<build command>`, then capture the review images:
   `node .claude/agy-kit/visual-check.mjs --serve "<dev command>" --url <url> --routes "<routes>" --viewports <viewports> --out review/round-N`
   (first time: `npm i -D playwright && npx playwright install chromium`). Fix whatever fails
   and re-run until it passes. For 3D stills or video, render instead: up to 3 PNG stills in
   `review/round-N/`.
5. **Review package** in `review/round-N/`, which is all Claude looks at:
   - **At most 3 images**, PNG, at 1× scale. Variants: one image per variant.
   - **Video:** never commit files over 50 MB. Commit 3 stills plus `preview.mp4`
     (≤ 720p, ≤ 20 s, ≤ 15 MB) when a cut changed. Put the full export outside Git and
     link it in the report.
6. **Report:** fill in SPEC.md's `## Handoff report` for round N, newest first: summary,
   `git diff --stat`, the last 20 lines of check output, the files in `review/round-N/`,
   open questions.
7. **Push:** commit as `round N: <one-line summary>` and push to `<branch>`. Don't open a pull
   request, don't merge, and don't touch any other branch.
8. **Reply** with one line: `Round N pushed to <branch>.`
