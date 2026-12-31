"""Turn any text prompt into an image made only of math.

Claude writes the math, and the functions below turn it into pixels.
  Illustration mode: Claude writes shapes and colors, drawn right here in Python.
  Photo mode: Claude writes a GPU shader, run by a hidden Chrome window.

Run: python generate_image.py "a cat on a beach"
Choose the mode with PHOTOREALISTIC below.
Needs the Claude Code command line tool, logged in. Photo mode also needs Chrome or Edge.
"""
import base64
import json
import math
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
import time
import zlib
from pathlib import Path

# ---------- Settings: both modes ----------

PHOTOREALISTIC = False       # True for photo mode, False for illustration mode

MODEL = "opus"
EFFORT = "medium"            # low, medium, high, xhigh or max: more thinking, but slower
CLAUDE_TIMEOUT = 1200        # seconds
WIDTH, HEIGHT = 1200, 750    # image size in pixels

# ---------- Settings: photo mode only ----------

PHOTO_CRITIC_ROUNDS = 1      # times Claude looks at its photo and improves it; each adds a few minutes
PHOTO_CAMERA_EFFECTS = True  # make photos look taken by a real camera; Claude picks the values
PHOTO_JPEG_QUALITY = 0.88    # 0 to 1, used when camera effects are on
PHOTO_SAMPLES = 3            # 3 means 3x3 = 9 rays per pixel: smoother edges, but slower
PHOTO_TILE = 50              # drawn in small squares, so the graphics chip never stalls
PHOTO_ATTEMPTS = 3           # tries before giving up on broken formulas
PHOTO_TIMEOUT = 600          # seconds for drawing one photo


# ==================== Shared: live progress and asking Claude ====================

class Progress:
    """Shows one live status line, or a new line every 10 seconds when output goes to a file."""

    def __init__(self):
        self.start = time.time()
        self.live = sys.stdout.isatty()
        self.shown_at, self.step = 0, None

    def show(self, step, detail):
        now = time.time()
        if step == self.step and now - self.shown_at < (0.2 if self.live else 10):
            return
        self.shown_at, self.step = now, step
        minutes, seconds = divmod(int(now - self.start), 60)
        text = f"  {minutes}:{seconds:02d}  {step}... {detail}"
        print(f"\r{text:<78}" if self.live else text, end="" if self.live else "\n", flush=True)

    def done(self):
        if self.live and self.step:
            print()


def run_live(command, seconds, on_line, text_in="", output=None):
    """Run a program and pass each line it prints to on_line. Returns False if it took too long.

    With output set to a file, normal output goes there and on_line gets the log messages.
    """
    process = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=output or subprocess.PIPE,
                               stderr=subprocess.PIPE if output else subprocess.STDOUT,
                               text=True, encoding="utf-8", errors="replace")
    timed_out = threading.Event()
    timer = threading.Timer(seconds, lambda: (timed_out.set(), process.kill()))
    timer.start()
    try:
        process.stdin.write(text_in)
        process.stdin.close()
        for line in process.stderr if output else process.stdout:
            on_line(line)
        process.wait()
    finally:
        timer.cancel()
        process.kill()
    return not timed_out.is_set()


def find_claude():
    path = shutil.which("claude")
    if not path:
        sys.exit("Could not find the 'claude' command. Is Claude Code installed?")
    # On Windows, npm's claude.cmd garbles JSON arguments, so run the program it wraps
    program = Path(path).parent / "node_modules/@anthropic-ai/claude-code/bin/claude.exe"
    if path.lower().endswith(".cmd") and program.exists():
        return str(program)
    return path


def ask_claude(prompt, system_prompt, schema, picture=None):
    """Send a prompt, and a picture if given, and return an answer that matches the schema."""
    command = [find_claude(), "-p", "--safe-mode", "--tools", "", "--no-session-persistence",
               "--model", MODEL, "--effort", EFFORT, "--system-prompt", system_prompt,
               "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--include-partial-messages",
               "--json-schema", json.dumps(schema)]
    content = [{"type": "text", "text": prompt}]
    if picture:
        kind = "image/jpeg" if picture["ending"] == ".jpg" else "image/png"
        content.insert(0, {"type": "image", "source": {"type": "base64", "media_type": kind, "data": picture["image"]}})
    message_in = json.dumps({"type": "user", "message": {"role": "user", "content": content}}) + "\n"

    progress = Progress()
    reply, other_output = {}, []
    thought = written = 0

    def on_line(line):
        nonlocal reply, thought, written
        try:
            message = json.loads(line)
        except ValueError:
            other_output.append(line)
            return
        if message.get("type") == "result":
            reply = message
        elif message.get("subtype") == "thinking_tokens":
            thought += message.get("estimated_tokens_delta") or 0
            progress.show("Claude is thinking", f"about {thought:,} tokens")
        elif message.get("type") == "stream_event":
            delta = message["event"].get("delta", {})
            if delta.get("type") == "input_json_delta":
                written += len(delta["partial_json"])
                progress.show("Claude is writing", f"{written:,} characters")

    progress.show("Waiting for Claude", "")
    in_time = run_live(command, CLAUDE_TIMEOUT, on_line, text_in=message_in)
    progress.done()
    if not in_time:
        sys.exit(f"Claude took longer than {CLAUDE_TIMEOUT} seconds.")
    if not reply:
        sys.exit("Claude failed:\n" + "".join(other_output))
    # Missing structured_output means Claude declined or never matched the schema
    if reply.get("is_error") or "structured_output" not in reply:
        sys.exit(f"Claude returned no picture: {reply.get('result') or reply.get('errors') or reply.get('subtype')}")
    return reply["structured_output"]


def unused_name(request, prefix=""):
    """Make a file name from the request, without overwriting an earlier image."""
    base = prefix + (re.sub(r"[^a-z0-9]+", "-", request.lower()).strip("-")[:50] or "image")
    name, number = base, 2
    while any(Path(name + ending).exists() for ending in (".png", ".jpg", ".json", ".glsl")):
        name, number = f"{base}-{number}", number + 1
    return name


# ==================== Illustration mode ====================

# ---------- The shape Claude's answer must have (JSON Schema) ----------

def record(**properties):
    """An object where every field is required and no others are allowed."""
    return {"type": "object", "properties": properties,
            "required": list(properties), "additionalProperties": False}


NUMBER = {"type": "number"}
COLOR = {"type": "string", "description": "Hex color such as #ff8800"}
OPACITY = {"type": "number", "description": "0 is invisible, 1 is solid"}
POINTS = {"type": "array", "items": {"type": "array", "items": NUMBER},
          "description": "List of [x, y] pairs"}
PAINT = {"$ref": "#/$defs/paint"}

ILLUSTRATION_SCHEMA = record(
    composition={"type": "string", "description": "One or two sentences planning the layout, light and palette"},
    shapes={"type": "array", "items": {"$ref": "#/$defs/shape"}, "description": "Painted in order, later ones on top"},
)
ILLUSTRATION_SCHEMA["$defs"] = {
    "paint": {"anyOf": [
        record(type={"const": "flat"}, color=COLOR, opacity=OPACITY),
        record(type={"const": "linear"}, x1=NUMBER, y1=NUMBER, x2=NUMBER, y2=NUMBER,
               start_color=COLOR, start_opacity=OPACITY, end_color=COLOR, end_opacity=OPACITY),
        record(type={"const": "radial"}, cx=NUMBER, cy=NUMBER, radius=NUMBER,
               start_color=COLOR, start_opacity=OPACITY, end_color=COLOR, end_opacity=OPACITY),
    ]},
    "shape": {"anyOf": [
        record(op={"enum": ["polygon", "blob"]}, points=POINTS, paint=PAINT),
        record(op={"const": "ellipse"}, cx=NUMBER, cy=NUMBER, rx=NUMBER, ry=NUMBER, rotate=NUMBER, paint=PAINT),
        record(op={"enum": ["line", "curve"]}, points=POINTS, width=NUMBER, paint=PAINT),
    ]},
}


# ---------- The prompt ----------

ILLUSTRATION_ROLE = "You are an expert vector illustrator who builds pictures out of simple geometry."

ILLUSTRATION_PROMPT = """<context>
Your answer is drawn directly by a small program that only knows geometry. It cannot interpret
words such as "cat" or "sunset", so everything visible must come from the shapes you give it.
</context>

<canvas>
{width} wide and {height} high. (0, 0) is the top left corner, and y grows downward.
</canvas>

<shapes>
- polygon: filled, straight edges between the points
- blob: filled, a smooth closed outline passing through the points; good for organic forms
- ellipse: filled, center cx, cy and radii rx, ry, rotated clockwise by rotate degrees
- line: straight segments through the points, with round ends
- curve: a smooth open stroke through the points
</shapes>

<paint>
- flat: one color
- linear: blends from point (x1, y1) to point (x2, y2)
- radial: blends outward from (cx, cy), reaching the end color at radius
An end opacity of 0 makes a shape fade out, which suits glows, haze and soft shadows.
Gradient positions are canvas coordinates, the same as the shapes.
</paint>

<guidelines>
1. Start with a polygon covering the whole canvas, then work from the background to the foreground.
2. Make the subject large and recognizable, with believable proportions and its parts connected.
3. Pick one light direction, and use gradients, highlights and shadows that agree with it.
4. Add the small details that make the subject convincing. Around 60 to 150 shapes is typical.
5. Follow the mood and style the request asks for.
</guidelines>

<examples>
These show technique only. Take the subject, colors and layout from the request.
<example description="background that covers the canvas">
{{"op": "polygon", "points": [[0, 0], [{width}, 0], [{width}, {height}], [0, {height}]], "paint": {{"type": "linear", "x1": 0, "y1": 0, "x2": 0, "y2": {height}, "start_color": "#20304f", "start_opacity": 1, "end_color": "#8fa3b8", "end_opacity": 1}}}}
</example>
<example description="round object lit from the upper left">
{{"op": "ellipse", "cx": 300, "cy": 260, "rx": 40, "ry": 40, "rotate": 0, "paint": {{"type": "radial", "cx": 286, "cy": 244, "radius": 60, "start_color": "#f2f2f2", "start_opacity": 1, "end_color": "#6f7680", "end_opacity": 1}}}}
</example>
<example description="soft shadow that fades out">
{{"op": "ellipse", "cx": 310, "cy": 304, "rx": 60, "ry": 60, "rotate": 0, "paint": {{"type": "radial", "cx": 310, "cy": 304, "radius": 60, "start_color": "#000000", "start_opacity": 0.35, "end_color": "#000000", "end_opacity": 0}}}}
</example>
<example description="thin curved detail">
{{"op": "curve", "points": [[120, 200], [150, 188], [185, 196]], "width": 2.5, "paint": {{"type": "flat", "color": "#3a2a20", "opacity": 0.8}}}}
</example>
</examples>

<request>
{request}
</request>"""


# ---------- Turn each instruction into outlines ----------

def smooth(points, closed):
    """Add points between the given ones so they form a smooth curve (Catmull-Rom)."""
    n = len(points)
    if n < 3:
        return points
    result = []
    for i in range(n if closed else n - 1):
        if closed:
            p0, p1, p2, p3 = (points[(i + k) % n] for k in (-1, 0, 1, 2))
        else:
            p0, p1, p2, p3 = (points[min(max(i + k, 0), n - 1)] for k in (-1, 0, 1, 2))
        for step in range(12):
            t = step / 12
            result.append([
                0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3)
                for a, b, c, d in zip(p0, p1, p2, p3)
            ])
    return result if closed else result + [points[-1]]


def ellipse(center, radius, rotate=0):
    cos, sin = math.cos(math.radians(rotate)), math.sin(math.radians(rotate))
    outline = []
    for i in range(72):
        a = 2 * math.pi * i / 72
        x, y = radius[0] * math.cos(a), radius[1] * math.sin(a)
        outline.append([center[0] + x * cos - y * sin, center[1] + x * sin + y * cos])
    return outline


def stroke(points, width):
    """A thick line is a rectangle per segment plus a circle at every point."""
    r = width / 2
    outlines = [ellipse(p, [r, r]) for p in points]
    for (x1, y1), (x2, y2) in zip(points, points[1:]):
        length = math.hypot(x2 - x1, y2 - y1)
        if length:
            nx, ny = -(y2 - y1) / length * r, (x2 - x1) / length * r
            outlines.append([[x1 + nx, y1 + ny], [x2 + nx, y2 + ny], [x2 - nx, y2 - ny], [x1 - nx, y1 - ny]])
    return outlines


def outlines_for(shape):
    op = shape["op"]
    if op == "ellipse":
        return [ellipse([shape["cx"], shape["cy"]], [shape["rx"], shape["ry"]], shape["rotate"])]

    points = shape["points"]
    if any(len(point) != 2 for point in points):  # the schema can't enforce this
        raise ValueError("every point needs exactly an x and a y")
    if op == "polygon":
        return [points]
    elif op == "blob":
        return [smooth(points, closed=True)]
    elif op == "line":
        return stroke(points, shape["width"])
    elif op == "curve":
        return stroke(smooth(points, closed=False), shape["width"])
    raise ValueError(f"unknown op {op!r}")


# ---------- Color the pixels inside the outlines ----------

def rgba(color, opacity):
    """Turn "#ff8800" and an opacity into four numbers."""
    digits = color.lstrip("#")
    if len(digits) != 6:
        raise ValueError(f"bad color {color!r}")
    return tuple(int(digits[i:i + 2], 16) for i in (0, 2, 4)) + (opacity,)


def color_function(paint):
    """Return a function that gives the color at any x, y."""
    if paint["type"] == "flat":
        flat = rgba(paint["color"], paint["opacity"])
        return lambda x, y: flat

    first = rgba(paint["start_color"], paint["start_opacity"])
    last = rgba(paint["end_color"], paint["end_opacity"])
    if paint["type"] == "linear":
        x1, y1 = paint["x1"], paint["y1"]
        dx, dy = paint["x2"] - x1, paint["y2"] - y1
        size = dx * dx + dy * dy or 1
        position = lambda x, y: ((x - x1) * dx + (y - y1) * dy) / size
    else:
        cx, cy, radius = paint["cx"], paint["cy"], paint["radius"] or 1
        position = lambda x, y: math.hypot(x - cx, y - cy) / radius

    def at(x, y):
        t = min(max(position(x, y), 0), 1)
        return tuple(a + (b - a) * t for a, b in zip(first, last))
    return at


def fill(canvas, outlines, color_at):
    """Paint everything inside the outlines, with soft edges."""
    edges = []
    for points in outlines:
        pairs = list(zip(points, points[1:] + points[:1]))
        # Make all outlines run the same way round, so overlaps add up
        area = sum(x1 * y2 - x2 * y1 for (x1, y1), (x2, y2) in pairs)
        flip = 1 if area >= 0 else -1
        for (x1, y1), (x2, y2) in pairs:
            if y1 < y2:
                edges.append((y1, y2, x1, (x2 - x1) / (y2 - y1), flip))
            elif y1 > y2:
                edges.append((y2, y1, x2, (x1 - x2) / (y1 - y2), -flip))
    if not edges:
        return

    top = max(0, math.floor(min(e[0] for e in edges)))
    bottom = min(HEIGHT, math.ceil(max(e[1] for e in edges)))
    for y in range(top, bottom):
        row_edges = [e for e in edges if e[0] < y + 1 and e[1] > y]
        coverage = {}
        for sub in (0.125, 0.375, 0.625, 0.875):  # 4 thin slices per pixel row
            line = y + sub
            crossings = sorted((x + (line - y1) * slope, way)
                               for y1, y2, x, slope, way in row_edges if y1 <= line < y2)
            inside = 0
            for x, way in crossings:
                if inside == 0:
                    start = x
                inside += way
                if inside == 0:
                    left, right = max(start, 0), min(x, WIDTH)
                    for px in range(int(left), math.ceil(right)):
                        overlap = min(right, px + 1) - max(left, px)
                        if overlap > 0:
                            coverage[px] = coverage.get(px, 0) + overlap / 4
        for px, amount in coverage.items():
            r, g, b, opacity = color_at(px + 0.5, y + 0.5)
            t = min(amount, 1) * min(max(opacity, 0), 1)
            i = (y * WIDTH + px) * 3
            for k, new in enumerate((r, g, b)):
                mixed = canvas[i + k] + (new - canvas[i + k]) * t
                canvas[i + k] = round(min(max(mixed, 0), 255))


def draw(shapes):
    canvas = bytearray([255]) * (WIDTH * HEIGHT * 3)
    for number, shape in enumerate(shapes, 1):
        try:
            fill(canvas, outlines_for(shape), color_function(shape["paint"]))
        except (KeyError, TypeError, ValueError, OverflowError) as error:
            print(f"Skipped shape {number}, which was not valid: {error}")
    return canvas


# ---------- Save the pixels as a PNG ----------

def save_png(path, canvas):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    row = WIDTH * 3
    raw = b"".join(b"\0" + canvas[y * row:(y + 1) * row] for y in range(HEIGHT))
    header = struct.pack(">IIBBBBB", WIDTH, HEIGHT, 8, 2, 0, 0, 0)
    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
                     + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


def make_illustration(request):
    print("Asking Claude for the shapes...", flush=True)
    prompt = ILLUSTRATION_PROMPT.format(width=WIDTH, height=HEIGHT, request=request)
    drawing = ask_claude(prompt, ILLUSTRATION_ROLE, ILLUSTRATION_SCHEMA)
    name = unused_name(request)
    Path(name + ".json").write_text(json.dumps(drawing, indent=1), encoding="utf-8")
    print(f"Plan: {drawing['composition']}")
    print(f"Drawing {len(drawing['shapes'])} shapes...", flush=True)
    save_png(Path(name + ".png"), draw(drawing["shapes"]))
    print(f"Saved {name}.png (shapes in {name}.json)")


# ==================== Photo mode ====================

# ---------- Ready-made math that Claude's formulas can use ----------

LIBRARY = """
const float PI = 3.14159265359;
uniform vec2 iResolution;

mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }

float hash12(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
vec2 hash22(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.xx + q.yz) * q.zy);
}
float hash13(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}

float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    return mix(mix(hash12(i), hash12(i + vec2(1, 0)), u.x),
               mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), u.x), u.y);
}
float noise(vec3 p) {
    vec3 i = floor(p), f = fract(p);
    vec3 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), u.x),
                   mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), u.x), u.y),
               mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), u.x),
                   mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), u.x), u.y), u.z);
}

float fbm(vec2 p, int octaves) {
    float sum = 0.0, amp = 0.5;
    for (int i = 0; i < octaves; i++) { sum += amp * noise(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p; amp *= 0.5; }
    return sum;
}
float fbm(vec3 p, int octaves) {
    float sum = 0.0, amp = 0.5;
    for (int i = 0; i < octaves; i++) { sum += amp * noise(p); p = p * 2.02 + vec3(17.1, 9.2, 5.7); p.xz = rot(0.6) * p.xz; amp *= 0.5; }
    return sum;
}
"""

SHADER_START = "#version 300 es\nprecision highp float;\nprecision highp int;\n" + LIBRARY

SHADER_END = """
uniform vec2 sampleOffset;
out vec4 outColor;
void main() {
    vec2 uv = (2.0 * (gl_FragCoord.xy + sampleOffset) - iResolution) / iResolution.y;
    vec3 c = render(uv);
    if (!(c.x >= 0.0 && c.y >= 0.0 && c.z >= 0.0)) c = vec3(max(c.x, 0.0), max(c.y, 0.0), max(c.z, 0.0));
    c = min(c, vec3(1000.0));
    c = clamp(c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14), 0.0, 1.0);  // film-like contrast
    outColor = vec4(c, 1.0);
}
"""


# ---------- The prompt ----------

# Lowest and highest allowed value for each camera setting, and what it means.
# The schema can't enforce number ranges, so camera_settings() does.
CAMERA_LIMITS = {
    "softness": (0, 0.8, "lens blur: 0.1 for a sharp modern camera, 0.3 for a phone or older lens, 0.6 for vintage"),
    "glow": (0, 0.4, "light bleeding out of bright areas: 0.03 on a clear day, 0.2 for lamps at night or fog"),
    "fringe": (0, 2.5, "red and blue drifting apart at the corners, in pixels: 0.3 is modern, 1.5 is a cheap lens"),
    "vignette": (0, 0.6, "darkening of the corners: 0.1 is subtle, 0.4 is strong"),
    "saturation": (0, 1.3, "1 keeps colors as they are, 0.85 is muted, 0 is black and white"),
    "grain": (0, 10, "sensor or film grain: 1 in bright light, 3 at dusk, 6 at night or on old film"),
}
PHOTO_ANSWER = {
    "plan": {"type": "string", "description": "Two or three sentences: viewpoint, light, and which effects make it look real"},
    "glsl": {"type": "string", "description": "GLSL ES 3.00 source defining vec3 render(vec2 uv) and everything it needs"},
    "camera": record(**{name: {"type": "number", "description": f"{low} to {high}; {meaning}"}
                        for name, (low, high, meaning) in CAMERA_LIMITS.items()}),
}
PHOTO_SCHEMA = record(**PHOTO_ANSWER)
CRITIC_SCHEMA = record(
    flaws={"type": "array", "items": {"type": "string"},
           "description": "The most visible things that give it away as computer-made, worst first, each with its cause in the code"},
    **PHOTO_ANSWER,
)

PHOTO_ROLE = "You are an expert graphics programmer known for photorealistic, purely procedural shaders."

PHOTO_PROMPT = """<context>
Your GLSL is compiled on a laptop's integrated graphics chip and rendered once, as a single still
image. People will judge whether it could pass for a photograph. No textures, models or images are
available, so every form, surface and light must come from formulas.
</context>

<interface>
Define `vec3 render(vec2 uv)`, which returns linear HDR light for one camera ray.
uv.y runs from -1 at the bottom to 1 at the top, and uv.x from -ASPECT to ASPECT, with 0 in the center.
The program around it already does anti-aliasing, film tone mapping and gamma correction, so return
plain linear light (a sunlit white surface is roughly 1 to 3) and leave those steps out.
Afterwards it applies the camera effects you choose in `camera`: lens blur, glow, color fringing,
vignette, saturation and grain. Pick the camera a photographer would plausibly have used for this
scene, and leave these effects out of the GLSL.
It also declares the version, precision, uniforms and main(), so leave those out too.
</interface>

<library>
Already defined. Use these freely, and choose different names for your own functions:
PI, iResolution
mat2 rot(float angle)
float hash12(vec2), vec2 hash22(vec2), float hash13(vec3)      values from 0 to 1
float noise(vec2), float noise(vec3)                            smooth, 0 to 1
float fbm(vec2, int octaves), float fbm(vec3, int octaves)      layered noise, about 0 to 1
</library>

<realism>
What separates a photo from a computer drawing, most important first:
1. Light: a physically plausible sun and sky, soft shadows, sky light filling the shadows, and
   light bouncing from nearby surfaces. Sun and shade should differ in color as well as brightness.
2. Air: distance haze that takes its color from the sky and sun, so depth reads clearly.
3. Detail at every scale: large forms, medium breakup, fine grain. Fade fine detail with distance.
4. Materials: Fresnel reflections on water, rough and broken highlights, and colors that vary within
   a surface. Real colors are less saturated than expected.
5. Irregularity: avoid perfect symmetry, repetition, straight edges and evenly spaced objects.
6. Camera: a believable viewpoint and lens, with a clear foreground, middle and background.
</realism>

<technical_limits>
- GLSL ES 3.00: float literals need a decimal point, there is no implicit int to float conversion,
  no recursion, and functions must be defined before they are used.
- Use loops with constant bounds, and `break` when finished.
- For each ray, stay near 200 steps for the main march and 40 for shadows. Use fewer noise octaves
  while marching and more only for surface normals.
- For terrain, march a height field with steps proportional to the height above it, then refine the hit
  with a few bisection steps. This avoids banding and holes.
- Keep functions with heavy loops called from as few places as possible, since each call is inlined
  and compile time grows quickly.
- Guard sqrt, pow, normalize and division against negative or zero input.
</technical_limits>

<request>
REQUEST
</request>"""

FIX_PROMPT = """

<previous_attempt>
This code, written for the request above, did not work:
<glsl>
CODE
</glsl>
<problem>
ERROR
</problem>
Fix the cause and return the complete corrected code. Line numbers count from the first line of your code.
</previous_attempt>"""


CRITIC_PROMPT = """

<current_version>
The attached picture is what this code and camera, written for the request above, produced:
<glsl>
CODE
</glsl>
<camera>
CAMERA
</camera>
</current_version>

<task>
Look at the picture as a skeptical photo editor who has to decide whether it is a real photograph.
1. List the three to five flaws that most give it away. Judge what is visible in the picture, not
   what the code intended. Typical ones: surfaces that look like plastic, smooth blobs, repeating or
   evenly spaced objects, blotchy noise patterns, wrong scale, missing contact shadows, flat light.
2. Rewrite the code to fix them, spending the effort on the worst flaws. Change the shapes and
   materials themselves where they are the cause; small number changes rarely fix a fake surface.
3. Keep the composition and everything that already looks real, and keep rendering cost similar.
4. Adjust the camera if the picture is too soft, too clean or too noisy.
Return the complete new code.
</task>"""


# ---------- Run the formulas on the graphics chip ----------

PAGE = """<!DOCTYPE html><meta charset="utf-8"><body><script>
const job = JOB;

// Repeatable random numbers, so the same formulas always give the same picture
let seed = 12345;
function random() {
  seed = (seed + 0x6D2B79F5) | 0;
  let v = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  v = (v + Math.imul(v ^ (v >>> 7), 61 | v)) ^ v;
  return ((v ^ (v >>> 14)) >>> 0) / 4294967296;
}
const bell = () => random() + random() + random() + random() - 2;  // roughly a bell curve around 0
const clamp = (v, low, high) => Math.min(high, Math.max(low, v));
const toScreen = v => 255 * (v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055);

function blur(source, width, height, channels, sigma) {
  const radius = Math.ceil(sigma * 2.5), weights = [];
  for (let i = -radius; i <= radius; i++) weights.push(Math.exp(-i * i / (2 * sigma * sigma)));
  const sum = weights.reduce((a, b) => a + b);
  let from = source;
  for (const sideways of [true, false]) {
    const to = new Float32Array(source.length);
    for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) for (let k = 0; k < channels; k++) {
      let value = 0;
      for (let i = -radius; i <= radius; i++) {
        const sx = sideways ? clamp(x + i, 0, width - 1) : x, sy = sideways ? y : clamp(y + i, 0, height - 1);
        value += from[(sy * width + sx) * channels + k] * weights[i + radius];
      }
      to[(y * width + x) * channels + k] = value / sum;
    }
    from = to;
  }
  return from;
}

// Takes and returns linear light, 0 to 1. Grain is added later, on screen values.
function throughLens(light, width, height, camera) {
  const soft = blur(light, width, height, 3, 1.1);
  const glow = blur(light.map(v => Math.max(0, v - 0.5)), width, height, 3, 12);
  const result = new Float32Array(light.length);
  const cx = (width - 1) / 2, cy = (height - 1) / 2, corner = Math.hypot(cx, cy);
  for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
    const r = Math.hypot(x - cx, y - cy) / corner, at = (y * width + x) * 3;
    const softness = clamp(camera.softness + 0.35 * r * r, 0, 1);
    const darken = 1 - camera.vignette * r * r;
    const color = [0, 0, 0];
    for (let k = 0; k < 3; k++) {
      const scale = 1 + (k - 1) * camera.fringe / corner;  // red outward, blue inward
      const sx = clamp(cx + (x - cx) * scale, 0, width - 1.001), sy = clamp(cy + (y - cy) * scale, 0, height - 1.001);
      const x0 = Math.floor(sx), y0 = Math.floor(sy), fx = sx - x0, fy = sy - y0;
      const read = (image, dx, dy) => image[((y0 + dy) * width + x0 + dx) * 3 + k];
      const sample = image => (read(image, 0, 0) * (1 - fx) + read(image, 1, 0) * fx) * (1 - fy)
                            + (read(image, 0, 1) * (1 - fx) + read(image, 1, 1) * fx) * fy;
      color[k] = (sample(light) * (1 - softness) + sample(soft) * softness + glow[at + k] * camera.glow) * darken;
    }
    const gray = 0.2126 * color[0] + 0.7152 * color[1] + 0.0722 * color[2];
    for (let k = 0; k < 3; k++) result[at + k] = clamp(gray + (color[k] - gray) * camera.saturation, 0, 1);
  }
  return result;
}

function makeGrain(width, height) {
  const fine = new Float32Array(width * height).map(bell);
  const coarse = blur(fine, width, height, 1, 0.8);
  return fine.map((v, i) => 0.6 * v + 1.4 * coarse[i]);  // slightly clumped, like real sensor noise
}

function run() {
  const canvas = document.createElement('canvas');
  const gl = canvas.getContext('webgl2', {powerPreference: 'high-performance'});
  if (!gl) return {fatal: 'WebGL2 is not available in this browser'};
  if (!gl.getExtension('EXT_color_buffer_float')) return {fatal: 'The graphics chip lacks float rendering'};
  const info = gl.getExtension('WEBGL_debug_renderer_info');
  const gpu = info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : 'unknown';

  const program = gl.createProgram();
  const vertex = '#version 300 es\\nvoid main() { vec2 p = vec2(gl_VertexID == 1 ? 3 : -1, gl_VertexID == 2 ? 3 : -1); gl_Position = vec4(p, 0, 1); }';
  for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, job.shader]]) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS))
      return {error: 'Compile error:\\n' + gl.getShaderInfoLog(shader), gpu};
    gl.attachShader(program, shader);
  }
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS))
    return {error: 'Link error:\\n' + gl.getProgramInfoLog(program), gpu};
  gl.useProgram(program);

  const {width, height, tile, samples} = job;
  gl.bindTexture(gl.TEXTURE_2D, gl.createTexture());
  gl.texStorage2D(gl.TEXTURE_2D, 1, gl.RGBA32F, width, height);
  gl.bindFramebuffer(gl.FRAMEBUFFER, gl.createFramebuffer());
  gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, gl.getParameter(gl.TEXTURE_BINDING_2D), 0);
  gl.viewport(0, 0, width, height);
  gl.enable(gl.SCISSOR_TEST);
  gl.uniform2f(gl.getUniformLocation(program, 'iResolution'), width, height);
  const offset = gl.getUniformLocation(program, 'sampleOffset');

  const total = new Float32Array(width * height * 3);
  const buffer = new Float32Array(tile * tile * 4);
  let bad = 0;
  for (let y = 0; y < height; y += tile) for (let x = 0; x < width; x += tile) {
    if (x === 0) console.log('DRAWN ' + Math.round(100 * y / height) + '%');
    const w = Math.min(tile, width - x), h = Math.min(tile, height - y);
    gl.scissor(x, y, w, h);
    for (let s = 0; s < samples * samples; s++) {
      gl.uniform2f(offset, (s % samples + 0.5) / samples - 0.5, (Math.floor(s / samples) + 0.5) / samples - 0.5);
      gl.drawArrays(gl.TRIANGLES, 0, 3);
      gl.readPixels(x, y, w, h, gl.RGBA, gl.FLOAT, buffer);
      if (gl.isContextLost()) return {error: 'The shader was too slow and the graphics chip reset. Make it much cheaper.', gpu};
      for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) for (let k = 0; k < 3; k++) {
        const v = buffer[(j * w + i) * 4 + k];
        if (Number.isFinite(v)) total[((y + j) * width + x + i) * 3 + k] += v; else bad++;
      }
    }
  }

  canvas.width = 1; canvas.height = 1;
  const out = document.createElement('canvas');
  out.width = width; out.height = height;
  const context = out.getContext('2d'), image = context.createImageData(width, height);
  let light = total.map(v => v / (samples * samples));
  if (job.camera) light = throughLens(light, width, height, job.camera);
  const grain = job.camera ? makeGrain(width, height) : null;
  let sum = 0, squares = 0;
  for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
    const pixel = (height - 1 - y) * width + x, to = (y * width + x) * 4;
    for (let k = 0; k < 3; k++) {
      const level = toScreen(light[pixel * 3 + k]);
      let noise = random() - 0.5;  // tiny noise hides color bands
      if (job.camera) {
        const strength = job.camera.grain * (1.15 - 0.7 * level / 255);  // shadows are noisier
        noise += strength * (grain[pixel] + 0.35 * bell());
      }
      image.data[to + k] = level + noise;
      sum += level; squares += level * level;
    }
    image.data[to + 3] = 255;
  }
  context.putImageData(image, 0, 0);
  const count = width * height * 3, mean = sum / count;
  const file = job.camera ? out.toDataURL('image/jpeg', job.camera.jpeg_quality) : out.toDataURL('image/png');
  return {image: file.split(',')[1], ending: job.camera ? '.jpg' : '.png', gpu, mean, bad,
          spread: Math.sqrt(Math.max(0, squares / count - mean * mean))};
}
let result;
try { result = run(); } catch (e) { result = {fatal: String(e)}; }
document.body.innerHTML = '';
const pre = document.createElement('pre');
pre.textContent = '@@' + btoa(unescape(encodeURIComponent(JSON.stringify(result)))) + '@@';
document.body.append(pre);
</script></body>"""


def find_browser():
    for name in ("chrome", "google-chrome", "chromium", "msedge"):
        if shutil.which(name):
            return shutil.which(name)
    for path in ("C:/Program Files/Google/Chrome/Application/chrome.exe",
                 "C:/Program Files (x86)/Google/Chrome/Application/chrome.exe",
                 Path.home() / "AppData/Local/Google/Chrome/Application/chrome.exe",
                 "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe",
                 "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"):
        if Path(path).exists():
            return str(path)
    sys.exit("Could not find Chrome or Edge.")


def camera_settings(chosen):
    """Keep every value Claude chose within its allowed range."""
    return {name: min(max(chosen[name], low), high) for name, (low, high, _) in CAMERA_LIMITS.items()}


def render_photo(glsl, camera):
    """Return a dict holding either the finished "image" or an "error" for Claude to fix."""
    job = {"shader": SHADER_START + "#line 1\n" + glsl + SHADER_END,
           "width": WIDTH, "height": HEIGHT, "samples": PHOTO_SAMPLES, "tile": PHOTO_TILE,
           "camera": {**camera_settings(camera), "jpeg_quality": PHOTO_JPEG_QUALITY} if PHOTO_CAMERA_EFFECTS else None}
    # A private, temporary profile keeps this separate from your normal browser
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        page = Path(folder) / "page.html"
        page.write_text(PAGE.replace("JOB", json.dumps(job).replace("<", "\\u003c"), 1), encoding="utf-8")
        command = [find_browser(), "--headless=new", "--dump-dom", f"--user-data-dir={folder}/profile",
                   "--no-first-run", "--ignore-gpu-blocklist", "--enable-logging=stderr", page.as_uri()]
        progress = Progress()
        progress.show("Preparing the graphics chip", "")

        def on_line(line):
            drawn = re.search(r"DRAWN (\d+%)", line)
            if drawn:
                progress.show("Drawing", drawn[1])

        result_file = Path(folder) / "result.html"
        with open(result_file, "w") as output:
            in_time = run_live(command, PHOTO_TIMEOUT, on_line, output=output)
        progress.done()
        if not in_time:
            return {"error": "The shader took far too long to compile or run. Make it much cheaper."}
        html = result_file.read_text(encoding="utf-8", errors="replace")
    match = re.search(r"@@([A-Za-z0-9+/=]+)@@", html)
    if not match:
        return {"error": "The browser stopped without a result, probably because the shader was too heavy. Make it much cheaper."}
    result = json.loads(base64.b64decode(match[1]))
    if "fatal" in result:
        sys.exit(result["fatal"])
    if "image" in result and result["spread"] < 3:
        result["error"] = f"It ran, but the image is almost one flat color (average brightness {result['mean']:.0f} of 255)."
    return result


def draw_photo(prompt, schema, picture=None):
    """Ask for formulas and draw them, sending errors back to be fixed. Returns None if it never works."""
    ask = prompt
    for attempt in range(1, PHOTO_ATTEMPTS + 1):
        answer = ask_claude(ask, PHOTO_ROLE, schema, picture)
        for flaw in answer.get("flaws", []):
            print(f"Flaw: {flaw}")
        print(f"Plan: {answer['plan']}")
        result = render_photo(answer["glsl"], answer["camera"])
        if "error" not in result:
            return {**answer, **result}
        print(f"Attempt {attempt} did not work: {result['error'][:600]}")
        ask = prompt + FIX_PROMPT.replace("ERROR", result["error"][:4000]).replace("CODE", answer["glsl"])
    return None


def save_photo(name, photo):
    camera = json.dumps(camera_settings(photo["camera"]))
    Path(name + ".glsl").write_text(f"// camera: {camera}\n{photo['glsl']}", encoding="utf-8")
    Path(name + photo["ending"]).write_bytes(base64.b64decode(photo["image"]))
    print(f"Camera: {camera}")
    print(f"Saved {name}{photo['ending']} (formulas in {name}.glsl)", flush=True)


def make_photo(request):
    prompt = PHOTO_PROMPT.replace("ASPECT", f"{WIDTH / HEIGHT:.2f}").replace("REQUEST", request)
    name = unused_name(request, "photo-")
    print("First version", flush=True)
    photo = draw_photo(prompt, PHOTO_SCHEMA)
    if not photo:
        sys.exit(f"No working photo after {PHOTO_ATTEMPTS} attempts.")
    save_photo(name, photo)

    # Every version is saved, because the newest is not always the best
    for number in range(1, PHOTO_CRITIC_ROUNDS + 1):
        print(f"Critic round {number}: Claude looks at the photo and improves it", flush=True)
        camera = json.dumps(camera_settings(photo["camera"]))
        review = CRITIC_PROMPT.replace("CAMERA", camera).replace("CODE", photo["glsl"])
        better = draw_photo(prompt + review, CRITIC_SCHEMA, picture=photo)
        if not better:
            print("The improved version never worked, so the last good one stays.")
            break
        photo = better
        save_photo(f"{name}-critic-{number}", photo)


# ==================== Start ====================

def main():
    request = " ".join(sys.argv[1:]).strip()
    if not request:
        sys.exit('Usage: python generate_image.py "a cat on a beach"')
    if PHOTOREALISTIC:
        make_photo(request)
    else:
        make_illustration(request)


if __name__ == "__main__":
    main()
