# Photorealism checklist

What `generate_image.py` has and lacks in photo mode, compared with four research papers and common photography practice.

✅ have it · 🟡 partly · ❌ missing (31 December 2026)

## 1. Plan the scene

| Status | Idea | Paper |
|---|---|---|
| ✅ | Ask for a photo, not a drawing | CEVR |
| 🟡 | Don't beautify: uneven light, imperfect framing | CEVR |
| 🟡 | Detailed plan before any code (ours is 2–3 sentences) | InfiniDream |
| ❌ | Nature's rules, like fewer trees on mountains | Infinigen |
| ❌ | A reference picture to aim for | InfiniDream |

## 2. Build the objects

| Status | Idea | Paper |
|---|---|---|
| 🟡 | Ready-made tools (ours has only noise; CEVR has 30 materials) | CEVR |
| ❌ | Rocks: angular blocks with pushed-out faces and cracks | Infinigen |
| ❌ | Snow: fine grain, with light soaking in | Infinigen |
| ❌ | Trees: grown branch by branch | Infinigen |
| 🟡 | Mountains: layered noise, warping, erosion | Infinigen |
| 🟡 | Water: correct reflections, ripples, murkiness | Infinigen |
| ❌ | Wear, dirt and clutter | CEVR |
| ❌ | Real sizes in meters | CEVR |
| ✅ | Detail that fades with distance | Infinigen |

## 3. Place the objects

| Status | Idea | Paper |
|---|---|---|
| ✅ | Foreground, middle and background | CEVR |
| 🟡 | Random spacing with a minimum gap, plus random size and rotation | Infinigen |
| ❌ | Objects properly touching the ground | InfiniDream |
| ❌ | The model sets the rules, code works out exact positions | InfiniDream |

## 4. Light and air

| Status | Idea | Paper |
|---|---|---|
| 🟡 | Physically based sky and sun | CEVR, Infinigen |
| ✅ | Light chosen for the scene: time of day, direction, flash | Photography |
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

## 6. Check and improve

| Status | Idea | Paper |
|---|---|---|
| ✅ | Send code errors back to be fixed | CEVR, InfiniDream |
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

1. Rock, snow and tree formulas, with natural spacing
2. Fuller plan, real sizes and wear
3. Separate critic that gives exact fixes
4. Focus and motion blur

Not planned: training a model, Blender, animation, animals, 2D touch-ups, scoring with other AI models.

## Papers

- **CEVR:** [Image to Code to Image: Bridging the Photorealism Gap with Coding Agent Harness](https://arxiv.org/abs/2612.27210) (2026)
- **InfiniDream:** [Open-Ended Photorealistic 3D Worlds Through Procedural Generation](https://arxiv.org/abs/2610.26853) (2026)
- **ShaderArt:** [Image-Conditioned Shader Code Generation with Vision-Language Models](https://arxiv.org/abs/2612.47350) (2026)
- **Infinigen:** [Infinite Photorealistic Worlds using Procedural Generation](https://arxiv.org/abs/2306.09310) (2023)
