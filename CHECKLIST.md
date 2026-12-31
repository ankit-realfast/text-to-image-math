# Photorealism checklist

Photo mode of `generate_image.py`, as of 31 December 2026.

## To do

**1. Prompt.** Test: old against new, two drafts each, picked blind.
- [ ] Idea: what the photo is about, who took it and why
- [ ] Light: one main source, its direction, hardness and effect on surfaces
- [ ] Colors: three to five, and which objects carry them
- [ ] Camera position and lens: a reason for each
- [ ] Sizes in meters for every main object
- [ ] Materials: how each one handles light, worked out for each scene
- [ ] Wear and clutter that suit the place
- [ ] Placement: things only where they would really be, unevenly spaced, touching the ground with contact shadows
- [ ] Visible choices, not mood words like "cinematic"
- [ ] Golden light, haze, blurry backgrounds, symmetry and spotless surfaces only with a reason

**2. Code.** Test: small code tests.
- [ ] Send back pictures that are too dark or too bright
- [ ] Always close the hidden browser

**3. Critic.** Test: same starting photo, one change at a time.
- [ ] Fix only the worst one or two flaws per round
- [ ] Separate critic that didn't write the code
- [ ] More rounds, stopping when nothing looks fake

**4. Finish.** Test: by eye.
- [ ] Full HD or 4K redraw from saved formulas, with camera effects that scale
- [ ] Focus blur
- [ ] Motion blur

## Done

- [x] Shot plan before any code: light, framing, lens, polarizer
- [x] 21 camera values chosen per scene, within fixed limits: exposure, color, contrast, texture, local brightness, lens flaws, grain
- [x] Code errors and flat pictures sent back, up to 3 tries
- [x] Critic sees the photo, shot plan, formulas and camera values
- [x] Every version saved with its prompt and formulas

## Not planned

Ready-made formulas for specific things, reference pictures, camera brand names, "8K" or "masterpiece", stopping slow drawings early, training a model, Blender, animation.

## Tests

One critic round each. Opinions, not measurements. The lakes used earlier versions of the script.

### Street

Request: `a rainy city street at night`

| Before the critic ([prompt](images/street-before-critic.txt), [formulas](images/street-before-critic.glsl)) | After the critic ([prompt](images/street-after-critic.txt), [formulas](images/street-after-critic.glsl)) |
|---|---|
| ![Street, before the critic](images/street-before-critic.jpg) | ![Street, after the critic](images/street-after-critic.jpg) |

Better: cars, person, readable signs, crosswalk, shop interiors. Still fake: simple faces and repeated shop names.

### Lake 1

Request: `a snowy mountain lake at blue hour, 100% calm water`

| Before the critic ([prompt](images/lake-1-before-critic.txt), [formulas](images/lake-1-before-critic.glsl)) | After the critic ([prompt](images/lake-1-after-critic.txt), [formulas](images/lake-1-after-critic.glsl)) |
|---|---|
| ![Lake 1, before the critic](images/lake-1-before-critic.jpg) | ![Lake 1, after the critic](images/lake-1-after-critic.jpg) |

Mixed: better rocks and lake bed, but an odd spike on the mountain and trees that look stamped.

### Lake 2

Request: `a snowy mountain lake at blue hour, 100% calm water`

| Before the critic ([prompt](images/lake-2-before-critic.txt), [formulas](images/lake-2-before-critic.glsl)) | After the critic ([prompt](images/lake-2-after-critic.txt), [formulas](images/lake-2-after-critic.glsl)) |
|---|---|
| ![Lake 2, before the critic](images/lake-2-before-critic.jpg) | ![Lake 2, after the critic](images/lake-2-after-critic.jpg) |

Much better: broken mountains, tiled lake bed and icon-like trees all fixed. Still fake: puffy snow and shiny rocks.

## Evidence

- CEVR (KD, lower is better): full system 0.396, without parts and scene kits 0.417, without the critic 0.448.
- InfiniDream (ImageReward, higher is better; single plants and animals): no critic rounds -1.42, 3 rounds -0.82, 6 rounds -0.58, 6 rounds without the planner -1.02.
- The advice from creatives is experience, not tests, and was written for image models.

## Sources

Papers:
- **CEVR:** [Image to Code to Image: Bridging the Photorealism Gap with Coding Agent Harness](https://arxiv.org/abs/2612.27210) (2026)
- **InfiniDream:** [Open-Ended Photorealistic 3D Worlds Through Procedural Generation](https://arxiv.org/abs/2610.26853) (2026)
- **ShaderArt:** [Image-Conditioned Shader Code Generation with Vision-Language Models](https://arxiv.org/abs/2612.47350) (2026)
- **Infinigen:** [Infinite Photorealistic Worlds using Procedural Generation](https://arxiv.org/abs/2306.09310) (2023)

Advice:
- [How to direct AI art](https://www.overs.studio/guides/how-to-art-direct-ai-images), Overs (2026)
- [Creative direction](https://adobe.design/ideas/creative-direction-the-secret-to-great-ai-images), Adobe Design (2026)
- [The Anatomy of an Image](https://figureitoutwithfia.substack.com/p/why-your-ai-images-look-like-ai-and), Fia Houston-Hamilton (2026)
- [The usual AI defaults to avoid](https://www.yasserashour.com/directors-notes/master-guide/cinematography/the-usual-ai-defaults-to-avoid), Yasser Ashour
- [Prompting for photorealism](https://www.raydance.ai/blog/photorealism-prompting-camera-and-light), Raydance (2026)
- [How to prompt Gemini 2.5 Flash Image](https://developers.googleblog.com/en/how-to-prompt-gemini-2-5-flash-image-generation-for-the-best-results/), Google (2025)
