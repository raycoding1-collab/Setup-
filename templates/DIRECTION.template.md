# DIRECTION: <project name>

> Written once by Claude (the taste), read by agy on every task (the reps). Every rule must
> be concrete enough to check on a screenshot, a render or a video. Delete sections that
> don't apply. Update this file when the taste changes; don't restate it in each SPEC.md.

## Intent
<One sentence: the feeling a viewer should have. e.g. "Quiet luxury: slow, warm, tactile.">

## References
| Reference (link or path) | Take from it | Don't take |
|---|---|---|
| <url / refs/hero.jpg> | <lighting falloff, type pairing> | <its colour palette> |

## Never
- <The defaults to avoid, e.g. purple-blue gradients, glassmorphism cards, bouncy easing,
  centred-everything layouts, stock "tech" iconography, pure #000 / #fff.>

## Web
- **Palette:** <tokens with hex values and roles: bg, surface, text, muted, accent (accent ≤ 5% of a screen)>
- **Type:** <families, scale (e.g. 14/16/20/28/44/72), weights, line-heights, tracking on headings>
- **Layout:** <grid, max width, spacing scale (e.g. 4/8/16/24/40/64/104), density>
- **Motion:** <durations (e.g. 180 ms UI, 600–900 ms reveals), easing (e.g. cubic-bezier(.2,.7,0,1)),
  what moves and what never does, scroll-linked rules, prefers-reduced-motion behaviour>
- **Interaction:** <hover/focus states, cursor, sound, loading and empty states>

## 3D
- **Lighting:** <HDRI or rig, key:fill ratio, colour temperature, shadow softness, contact shadows>
- **Materials:** <PBR ranges (e.g. roughness 0.35–0.6, no pure-black albedo), imperfections such as
  edge wear, fingerprints, micro-roughness maps>
- **Camera:** <focal length (e.g. 50–85 mm look), DOF, framing rules, motion (no snap moves)>
- **Post:** <tone mapping (AgX / ACES), exposure, bloom limit, grain, vignette, colour grade>
- **Budget:** <target fps on <device>, max draw calls, triangles, texture size, glTF + Draco/Meshopt, KTX2>

## Video
- **Format:** <resolution, aspect ratios, fps, codec / export preset>
- **Pacing:** <average shot length, cut rhythm, holds on key moments, total duration>
- **Look:** <grade, contrast, skin tones, typography and subtitle style, safe areas>
- **Audio:** <music mood and BPM, loudness target (e.g. −14 LUFS), SFX density>

## Review checklist (Claude, on screenshots, renders or `/antigravity:media` digests)
1. Does it match the Intent at first glance?
2. Hierarchy: is one thing clearly first?
3. Spacing, alignment and type rhythm on the scale above?
4. Light, materials and colour inside the ranges above? Anything plastic, flat or "CG"?
5. Motion: right durations and easing, nothing janky, nothing moving that shouldn't?
6. Anything from **Never**?
