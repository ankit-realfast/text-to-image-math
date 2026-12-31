# Photorealism checklist

What `generate_image.py` has and lacks in photo mode, compared with four research papers, common photography practice and advice from creative directors.

✅ have it · 🟡 partly · ❌ missing · ➖ not planned (31 December 2026)

## 1. Plan the scene

| Status | Idea | Source |
|---|---|---|
| ✅ | Ask for a photo, not a drawing | CEVR |
| ❌ | Idea: what the photo is about, who took it and why | Creatives |
| ❌ | Three to five colors, and which objects carry them | Creatives |
| ❌ | Visible choices instead of mood words like "cinematic" | Creatives |
| 🟡 | No clichés without a reason: golden light, haze, blurry backgrounds, perfect symmetry, spotless surfaces | CEVR, creatives |
| 🟡 | Detailed plan before any code (ours is 2–3 sentences) | InfiniDream |
| ❌ | Nature's rules, like fewer trees on mountains | Infinigen |
| ❌ | A reference picture to aim for | InfiniDream |

## 2. Build the objects

| Status | Idea | Source |
|---|---|---|
| ❌ | Materials: the model works out how each one handles light, for each scene | Our idea |
| ➖ | Ready-made parts and materials (we keep only general noise) | CEVR |
| ➖ | Rocks: angular blocks with pushed-out faces and cracks | Infinigen |
| ➖ | Snow: fine grain, with light soaking in | Infinigen |
| ➖ | Trees: grown branch by branch | Infinigen |
| 🟡 | Mountains: layered noise, warping, erosion | Infinigen |
| 🟡 | Water: correct reflections, ripples, murkiness | Infinigen |
| ❌ | Wear, dirt and clutter that suit the place | CEVR, creatives |
| ❌ | Real sizes in meters for every main object | CEVR |
| ✅ | Detail that fades with distance | Infinigen |

## 3. Place the objects

| Status | Idea | Source |
|---|---|---|
| ✅ | Foreground, middle and background | CEVR |
| 🟡 | Random spacing with a minimum gap, plus random size and rotation | Infinigen |
| ❌ | Objects properly touching the ground | InfiniDream |
| ❌ | The model sets the rules, code works out exact positions | InfiniDream |

## 4. Light and air

| Status | Idea | Source |
|---|---|---|
| 🟡 | Physically based sky and sun | CEVR, Infinigen |
| 🟡 | One main light: source, direction, hardness and its effect on surfaces | Photography, creatives |
| 🟡 | Light bouncing between surfaces (ours is approximate) | CEVR, Infinigen |
| 🟡 | Distance haze from a real visibility formula | CEVR |

## 5. Camera and finish

| Status | Control | Source |
|---|---|---|
| ✅ | Framing: position, height, tilt, crop | CEVR |
| ✅ | Lens length: wide or telephoto | CEVR |
| ✅ | Reflections: polarizer | Photography |
| ❌ | Focus: distance and background blur | CEVR |
| ❌ | Motion: shutter speed | Photography |
| ✅ | Overall brightness: exposure | CEVR |
| ✅ | Overall color cast: white balance | CEVR |
| ✅ | Contrast: blacks and highlights | CEVR |
| ✅ | Color style: saturation and color grading | CEVR, photography |
| ✅ | Local brightness: dark corners, dodge and burn, graduated filter | CEVR, photography |
| ✅ | Lens flaws: softness, glow, color fringing, flare | CEVR, photography |
| ✅ | Texture: sharpening and clarity | CEVR, photography |
| ✅ | Grain | CEVR |
| 🟡 | JPEG compression (ours is much lighter) | CEVR |
| ❌ | Full HD or 4K redraw from saved formulas | Our idea |
| ❌ | Camera effects that scale with image size | Our idea |

## 6. Check and improve

| Status | Idea | Source |
|---|---|---|
| ✅ | Send code errors back to be fixed | CEVR, InfiniDream |
| 🟡 | Send back unusable pictures (ours catches flat ones, not too dark or too bright) | Our idea |
| ❌ | Always close the hidden browser, even if stopped halfway | Our idea |
| ❌ | Fix only the worst one or two flaws per round | Creatives |
| ✅ | The model sees its picture and fixes it | CEVR, InfiniDream |
| 🟡 | More rounds (ours does 1 by default; they allow up to 6) | CEVR, InfiniDream |
| ❌ | Separate critic that didn't write the code | CEVR |
| 🟡 | Each fix names the exact line and new value | CEVR |
| ❌ | Measurements for the model: brightness, how much each object fills | CEVR |
| ❌ | Stop early when nothing looks fake | CEVR, InfiniDream |
| 🟡 | Keep the best version (ours saves all, and a person picks) | CEVR, InfiniDream |

## Evidence from the papers

| Paper | Measure | Result |
|---|---|---|
| CEVR | KD, lower is better | Full system 0.396, without the critic 0.448, without parts and scene kits 0.417 |
| CEVR | KD | Saving as JPEG lowers it by 0.22–0.25 |
| InfiniDream | ImageReward, higher is better | No critic rounds -1.42, 3 rounds -0.82, 6 rounds -0.58 |
| InfiniDream | ImageReward | Without the planner -1.02, with it -0.58 |

InfiniDream's scores cover single plants and animals, not whole scenes.

## Our tests

One critic round each. These are our own opinions of three images, not measurements.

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

The lakes used earlier versions of the script, with fewer camera controls.

## Build next

| Step | What | How we check it |
|---|---|---|
| 1 | Prompt: idea, light, colors, camera reasons, sizes, materials, wear, visible choices, clichés | Old and new prompts, two drafts each, picked blind |
| 2 | Code: catch too dark or too bright, always close the browser | Small code tests |
| 3 | Critic: fewer fixes per round, then a separate critic | Same starting photo, old critic against new |
| 4 | Finish: larger redraws, then focus and motion blur | Compared by eye |

Not planned: ready-made formulas, camera brand names, "8K" or "masterpiece", stopping slow drawings early, training a model, Blender, animation, animals, 2D touch-ups, scoring with other AI models.

## Papers

- **CEVR:** [Image to Code to Image: Bridging the Photorealism Gap with Coding Agent Harness](https://arxiv.org/abs/2612.27210) (2026)
- **InfiniDream:** [Open-Ended Photorealistic 3D Worlds Through Procedural Generation](https://arxiv.org/abs/2610.26853) (2026)
- **ShaderArt:** [Image-Conditioned Shader Code Generation with Vision-Language Models](https://arxiv.org/abs/2612.47350) (2026)
- **Infinigen:** [Infinite Photorealistic Worlds using Procedural Generation](https://arxiv.org/abs/2306.09310) (2023)

## Advice from creatives

This is experience, not controlled tests, and it was written for image models rather than formulas.

- [How to direct AI art](https://www.overs.studio/guides/how-to-art-direct-ai-images), Overs (2026)
- [Creative direction](https://adobe.design/ideas/creative-direction-the-secret-to-great-ai-images), Adobe Design (2026)
- [The Anatomy of an Image](https://figureitoutwithfia.substack.com/p/why-your-ai-images-look-like-ai-and), Fia Houston-Hamilton (2026)
- [The usual AI defaults to avoid](https://www.yasserashour.com/directors-notes/master-guide/cinematography/the-usual-ai-defaults-to-avoid), Yasser Ashour
- [Prompting for photorealism](https://www.raydance.ai/blog/photorealism-prompting-camera-and-light), Raydance (2026)
- [How to prompt Gemini 2.5 Flash Image](https://developers.googleblog.com/en/how-to-prompt-gemini-2-5-flash-image-generation-for-the-best-results/), Google (2025)
