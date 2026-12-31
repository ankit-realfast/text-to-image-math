# Photorealism checklist

`generate_image.py` turns a text prompt into an image made only of math: Claude writes the formulas, and plain code draws them. This checklist compares its photo mode with the ideas in four research papers and with common photography practice. Each idea appears in one step only.

**Status:** ✅ have it · 🟡 partly · ❌ missing (as of 31 December 2026)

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
| 🟡 | Light chosen for the scene: time of day, direction, flash (step 1) | Photography |
| 🟡 | Light bouncing between surfaces (ours is approximate) | CEVR, Infinigen |
| 🟡 | Distance haze from a real visibility formula | CEVR |

## 5. Camera and finish

The model picks the camera settings for each scene, and the code keeps each number within a safe range. Work is planned in two steps. **Step 1** adds prompt questions and simple numbers that start at "no change". **Step 2** adds real blur, which takes longer to draw.

| Status | Control | Source | Plan |
|---|---|---|---|
| 🟡 | Framing: position, height (1.5–1.7 m for a person), tilt, crop | CEVR | Step 1 |
| ❌ | Lens length: wide or telephoto | CEVR | Step 1 |
| ❌ | Reflections: polarizer | Photography | Step 1 |
| ❌ | Focus: distance and background blur | CEVR | Step 2 |
| ❌ | Motion: shutter speed | Photography | Step 2 |
| ❌ | Overall brightness: exposure | CEVR | Step 1 |
| ❌ | Overall color cast: white balance | CEVR | Step 1 |
| 🟡 | Contrast: blacks and highlights (ours is one fixed, film-like curve) | CEVR | Step 1 |
| 🟡 | Color style: saturation (done) and color grading | CEVR, photography | Step 1 |
| 🟡 | Local brightness: dark corners (done), dodge and burn, graduated filter | CEVR, photography | Step 1 |
| 🟡 | Lens flaws: softness, glow and color fringing (done), flare | CEVR, photography | Step 1 |
| ❌ | Texture: sharpening and clarity | CEVR, photography | Step 1 |
| ✅ | Grain | CEVR | Done |
| 🟡 | JPEG compression (ours is much lighter) | CEVR | Not planned |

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

## Left out on purpose

Training our own model (ShaderArt), Blender, animation, animals, 2D touch-ups, and scoring with other AI models.

## How strong is the evidence?

- **No single part explains CEVR's gain.** On its main realism measure (KD, lower is better), the full system scored 0.396. Removing the critic gave 0.448, and removing the parts and scene kits gave 0.417. Its basic materials were not tested separately.
- **More rounds helped InfiniDream more.** Its ImageReward score (higher is better) went from -1.42 with no rounds to -0.82 with 3 and -0.58 with 6. That test covered single plants and animals, not whole scenes.
- **Planning helped InfiniDream.** Without its planner, the same score fell from -0.58 to -1.02.
- **JPEG compression was a large measured gain in CEVR** (KD fell by 0.22–0.25). The comparison photos were JPEGs too, so the gain may be less visible to the eye.
- **Medium effort is not proven best.** CEVR used it but did not compare it with other levels.
- **A gap remains.** CEVR's authors say the distance to real photos "remains wide".

## Our first tests

These are early results from one scene, a snowy mountain lake, ranked by one person.

- **The critic rescued a bad draft.** One round fixed broken mountains, a tiled lake bed and a forest that looked like rows of icons. That image went from last place to first of the three we ranked.
- **First drafts vary a lot.** The same request gave one decent lake and one badly broken one.
- **Still visible after the critic:** snow that is too smooth and puffy, and rocks that are too shiny.
- **Not tested yet:** any other scene in photo mode.

## What to build first

This order is our judgment, not a result from the papers.

1. Camera controls, step 1. These are quick to add and barely change drawing time.
2. Rock, snow and tree formulas, with natural spacing. These were the most visible flaws in our test images.
3. A fuller plan, real sizes and wear. These only change the prompt.
4. A separate critic that gives exact fixes. This adds one more model call per round.
5. Camera controls, step 2: focus blur and motion blur, tested on a close-up and a waterfall.

## Papers

- **CEVR:** [Image to Code to Image: Bridging the Photorealism Gap with Coding Agent Harness](https://arxiv.org/abs/2612.27210) (2026)
- **InfiniDream:** [Open-Ended Photorealistic 3D Worlds Through Procedural Generation](https://arxiv.org/abs/2610.26853) (2026)
- **ShaderArt:** [Image-Conditioned Shader Code Generation with Vision-Language Models](https://arxiv.org/abs/2612.47350) (2026)
- **Infinigen:** [Infinite Photorealistic Worlds using Procedural Generation](https://arxiv.org/abs/2306.09310) (2023)
