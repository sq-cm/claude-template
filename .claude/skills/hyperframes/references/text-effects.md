# Text Effects — Reference

The effect names below come from Pixel Point's `animate-text` catalog (github.com/pixel-point/animate-text). That skill is not installed in this vault and its files are not vendored here. Use the names as a shared vocabulary for text motion, and implement each effect in GSAP, using [motion-principles.md](motion-principles.md) and [techniques.md](techniques.md).

## Simple text animations

If a beat's text animation is simple enough to describe in prose ("headline fades up word-by-word, 80ms stagger"), implement it inline using the GSAP knowledge already in this skill ([motion-principles.md](motion-principles.md), [beat-direction.md](beat-direction.md), [techniques.md](techniques.md) — see entry #4 "Per-Word Kinetic Typography"). Name an effect from the list below when you want the same text motion across several beats, so they read as one design system.

## Effect names — vocabulary

The catalog names 24 effects. Use the IDs in the beat plan; the ID describes the intent (e.g., `typewriter` = per-character stepped reveal with no interpolation), and you implement it in GSAP.

- **Per-character (7):** soft-blur-in, per-character-rise, typewriter, bottom-up-letters, top-down-letters, stagger-from-center, stagger-from-edges
- **Per-word (8):** per-word-crossfade, spring-scale-in, shared-axis-y, blur-out-up, kinetic-center-build, short-slide-right, short-slide-down, depth-parallax-words
- **Per-line (2):** mask-reveal-up, line-by-line-slide
- **Whole element (7):** micro-scale-fade, shimmer-sweep, fade-through, shared-axis-z, scale-down-fade, focus-blur-resolve, shared-axis-x

## In the storyboard

Every text element in every beat can name an effect by ID, e.g.:

```markdown
**Text Animations:**

- Main headline: `kinetic-center-build`
- Eyebrow label: `soft-blur-in`
- Body copy 3 lines: `mask-reveal-up`
```

Implement each named effect from its ID and the beat's description, using [motion-principles.md](motion-principles.md) and [techniques.md](techniques.md).
