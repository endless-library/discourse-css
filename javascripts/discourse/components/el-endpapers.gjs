import Component from "@glimmer/component";
import { modifier } from "ember-modifier";

// "Endpapers": marbled ink, like the decorated paper inside old book covers,
// with the words "endless library", set in Belledejour (the website's font),
// melting and swirling in it. The ink flows all the time, and moving the mouse
// over it whips the ink (words included) into a whirlpool; the words settle
// back when the mouse leaves.
// A block for the Right Sidebar Blocks component, named el-endpapers.
//
// Optional block params:
//   text     the words in the ink (default "endless library")
//   height   in pixels (default 160)
//   colours  four hex colours, comma separated: paper, ink, marbling, veins
//            (default #ffffff,#111111,#8c8c8c,#000000)
//
// It only animates while it's on screen, draws one still frame for people who
// have asked their device to reduce motion, and falls back to the words on
// plain paper where WebGL isn't available.
//
// The font comes from the theme component's assets (about.json + common.scss);
// until it has loaded, the words are drawn in Georgia.

const DEFAULT_TEXT = "endless library";
const DEFAULT_COLOURS = ["#ffffff", "#111111", "#8c8c8c", "#000000"];
const FONT = '"Belledejour", Georgia, "Times New Roman", serif';

const VERTEX = `
attribute vec2 a_pos;
void main() {
  gl_Position = vec4(a_pos, 0.0, 1.0);
}
`;

const FRAGMENT = `
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif

uniform vec2 u_res;
uniform float u_time;
uniform vec2 u_pointer;
uniform float u_stir;
uniform sampler2D u_text;
uniform vec3 u_c0;
uniform vec3 u_c1;
uniform vec3 u_c2;
uniform vec3 u_c3;

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
    mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
    f.y
  );
}

float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  for (int i = 0; i < 4; i++) {
    v += a * noise(p);
    p = p * 2.02 + vec2(1.7, 9.2);
    a *= 0.5;
  }
  return v;
}

// the background stripes: pale greys on paper, so the words stay readable
vec3 stripe(float id) {
  float k = mod(id, 6.0);
  if (k < 1.0) return mix(u_c2, u_c0, 0.55);
  if (k < 2.0) return u_c0;
  if (k < 3.0) return mix(u_c1, u_c0, 0.88);
  if (k < 4.0) return u_c0;
  if (k < 5.0) return mix(u_c2, u_c0, 0.75);
  return u_c0;
}

void main() {
  vec2 uv = (gl_FragCoord.xy - 0.5 * u_res) / u_res.y;

  // the ink twists around the pointer, harder while the mouse is stirring
  vec2 d = uv - u_pointer;
  float twist = u_stir * 3.2 * exp(-dot(d, d) * 3.2);
  float cs = cos(twist);
  float sn = sin(twist);
  vec2 swirled = u_pointer + mat2(cs, -sn, sn, cs) * d;
  vec2 p = swirled * 1.1;

  // marbling: noise folded into itself
  float t = u_time * 0.05;
  vec2 q = vec2(fbm(p + vec2(0.0, t)), fbm(p + vec2(5.2, 1.3) - t));
  vec2 w = vec2(
    fbm(p + 2.2 * q + vec2(1.7, 9.2) + 1.5 * t),
    fbm(p + 2.2 * q + vec2(8.3, 2.8) - t)
  );
  float f = fbm(p + 2.5 * w);

  // flowing stripes, like ink combed across the size bath
  float v = (p.y + 1.8 * f + 0.6 * w.x) * 4.2;
  float id = floor(v);
  float s = fract(v);
  vec3 col = mix(stripe(id), stripe(id + 1.0), smoothstep(0.7, 1.0, s));

  // a fine vein where two stripes meet
  float edge = min(s, 1.0 - s);
  col = mix(col, u_c3, (1.0 - smoothstep(0.0, 0.03, edge)) * 0.22);

  // the words, carried along by the same currents, plus a faster ripple of
  // their own that makes the letters stretch and melt. It grows when stirred.
  vec2 tuv = (swirled * u_res.y + 0.5 * u_res) / u_res;
  float k = u_time * 0.35;
  vec2 ripple = vec2(
    fbm(swirled * 2.3 + vec2(k, 3.1)),
    fbm(swirled * 2.3 + vec2(7.7, -k))
  ) - 0.47; // 0.47 is the average of this noise, so the words stay centred
  tuv += (w - 0.47) * 0.12 + ripple * (0.1 + 0.26 * u_stir);
  float ink = smoothstep(0.32, 0.68, texture2D(u_text, tuv).r);
  vec3 inkCol = mix(u_c1, mix(u_c1, u_c0, 0.35), smoothstep(0.55, 0.8, w.y) * 0.5);
  col = mix(col, inkCol, ink);

  // a little paper grain
  col *= 0.975 + 0.025 * hash(gl_FragCoord.xy);

  gl_FragColor = vec4(col, 1.0);
}
`;

function hexToRgb(hex) {
  const m = /^#?([0-9a-f]{6})$/i.exec(String(hex).trim());
  if (!m) {
    return null;
  }
  const n = parseInt(m[1], 16);
  return [(n >> 16) / 255, ((n >> 8) & 255) / 255, (n & 255) / 255];
}

function palette(param) {
  const given = String(param || "")
    .split(",")
    .map(hexToRgb);
  return DEFAULT_COLOURS.map((fallback, i) => given[i] || hexToRgb(fallback));
}

function compile(gl, type, source) {
  const shader = gl.createShader(type);
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  return gl.getShaderParameter(shader, gl.COMPILE_STATUS) ? shader : null;
}

// Writes the words, white on black, as big as fits: on one line if they fit
// nicely, otherwise split over two.
function drawWords(target, text, w, h) {
  target.width = w;
  target.height = h;
  const ctx = target.getContext("2d");
  ctx.fillStyle = "#000";
  ctx.fillRect(0, 0, w, h);
  ctx.fillStyle = "#fff";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";

  const fontAt = (size) => `${size}px ${FONT}`;
  const widest = (lines, size) => {
    ctx.font = fontAt(size);
    return Math.max(...lines.map((l) => ctx.measureText(l).width));
  };

  const words = text.trim().split(/\s+/);
  const half = Math.ceil(words.length / 2);
  const layouts = [[words.join(" ")]];
  if (words.length > 1) {
    layouts.push([words.slice(0, half).join(" "), words.slice(half).join(" ")]);
  }

  // the biggest size each layout allows, then whichever layout lets it be bigger
  const fit = (lines) =>
    Math.min(
      (100 * w * 0.82) / widest(lines, 100),
      (h * 0.8) / (lines.length * 1.1)
    );
  const best = layouts
    .map((lines) => ({ lines, size: fit(lines) }))
    .sort((x, y) => y.size - x.size)[0];
  const lines = best.lines;
  const size = best.size;

  ctx.font = fontAt(size);
  ctx.lineJoin = "round";
  ctx.lineWidth = size * 0.045; // Belledejour is slender, so thicken the strokes a touch
  ctx.strokeStyle = "#fff";
  const lineHeight = size * 1.1;
  lines.forEach((line, i) => {
    const y = h / 2 + (i - (lines.length - 1) / 2) * lineHeight;
    ctx.fillText(line, w / 2, y);
    ctx.strokeText(line, w / 2, y);
  });
}

const marbling = modifier((canvas, positional, { text, colours, height }) => {
  const box = canvas.parentElement;
  box.style.height = `${parseInt(height, 10) || 160}px`;

  const gl = canvas.getContext("webgl", {
    alpha: false,
    antialias: false,
    powerPreference: "low-power",
  });
  const vs = gl && compile(gl, gl.VERTEX_SHADER, VERTEX);
  const fs = gl && compile(gl, gl.FRAGMENT_SHADER, FRAGMENT);
  const program = vs && fs && gl.createProgram();

  if (program) {
    gl.attachShader(program, vs);
    gl.attachShader(program, fs);
    gl.linkProgram(program);
  }

  if (!program || !gl.getProgramParameter(program, gl.LINK_STATUS)) {
    box.classList.add("--no-webgl");
    return;
  }

  gl.useProgram(program);

  // one triangle that covers the whole canvas
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(
    gl.ARRAY_BUFFER,
    new Float32Array([-1, -1, 3, -1, -1, 3]),
    gl.STATIC_DRAW
  );
  const aPos = gl.getAttribLocation(program, "a_pos");
  gl.enableVertexAttribArray(aPos);
  gl.vertexAttribPointer(aPos, 2, gl.FLOAT, false, 0, 0);

  const uniform = (name) => gl.getUniformLocation(program, name);
  const uRes = uniform("u_res");
  const uTime = uniform("u_time");
  const uPointer = uniform("u_pointer");
  const uStir = uniform("u_stir");
  gl.uniform1i(uniform("u_text"), 0);
  palette(colours).forEach((c, i) => gl.uniform3fv(uniform(`u_c${i}`), c));

  // the words live in a texture, redrawn whenever the size changes
  const words = String(text || DEFAULT_TEXT);
  const wordCanvas = document.createElement("canvas");
  const texture = gl.createTexture();
  gl.activeTexture(gl.TEXTURE0);
  gl.bindTexture(gl.TEXTURE_2D, texture);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);

  function uploadWords(w, h) {
    drawWords(wordCanvas, words, w, h);
    gl.texImage2D(
      gl.TEXTURE_2D,
      0,
      gl.LUMINANCE,
      gl.LUMINANCE,
      gl.UNSIGNED_BYTE,
      wordCanvas
    );
  }

  const reducedMotion = window.matchMedia(
    "(prefers-reduced-motion: reduce)"
  ).matches;

  let time = 12;
  let last = 0;
  let frame = null;
  let hovering = false;
  let stir = 0.3;
  const pointer = [0, 0];
  const target = [0, 0];

  function draw(force = false) {
    const dpr = Math.min(window.devicePixelRatio || 1, 1.5);
    const w = Math.round(canvas.clientWidth * dpr);
    const h = Math.round(canvas.clientHeight * dpr);
    if (!w || !h) {
      return;
    }
    if (force || canvas.width !== w || canvas.height !== h) {
      canvas.width = w;
      canvas.height = h;
      gl.viewport(0, 0, w, h);
      uploadWords(w, h);
    }
    gl.uniform2f(uRes, w, h);
    gl.uniform1f(uTime, time);
    gl.uniform2f(uPointer, pointer[0], pointer[1]);
    gl.uniform1f(uStir, stir);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  }

  function tick(now) {
    time += last ? Math.min((now - last) / 1000, 0.1) : 0;
    last = now;

    // with no mouse over it, a slow whirlpool circles the words by itself
    if (!hovering) {
      const aspect = canvas.clientWidth / Math.max(canvas.clientHeight, 1);
      target[0] = Math.cos(time * 0.21) * 0.14 * aspect;
      target[1] = Math.sin(time * 0.33) * 0.09;
    }
    pointer[0] += (target[0] - pointer[0]) * 0.04;
    pointer[1] += (target[1] - pointer[1]) * 0.04;
    stir += ((hovering ? 1 : 0.3) - stir) * 0.03;

    draw();
    frame = requestAnimationFrame(tick);
  }

  function play() {
    if (frame === null && !reducedMotion) {
      last = 0;
      frame = requestAnimationFrame(tick);
    }
  }

  function pause() {
    if (frame !== null) {
      cancelAnimationFrame(frame);
      frame = null;
    }
  }

  function onMove(event) {
    const r = canvas.getBoundingClientRect();
    hovering = true;
    target[0] = (event.clientX - r.left - r.width / 2) / r.height;
    target[1] = (r.height / 2 - (event.clientY - r.top)) / r.height;
  }

  function onLeave() {
    hovering = false;
  }

  box.addEventListener("pointermove", onMove);
  box.addEventListener("pointerleave", onLeave);

  const onScreen = new IntersectionObserver(([entry]) =>
    entry.isIntersecting ? play() : pause()
  );
  onScreen.observe(canvas);

  const resized = new ResizeObserver(() => frame === null && draw());
  resized.observe(canvas);

  draw();

  // the font is declared in common.scss but nothing on the page uses it yet,
  // so ask for it, then redraw the words in it
  document.fonts
    ?.load(`64px ${FONT}`, words)
    .then(() => gl.isContextLost() || draw(true))
    .catch(() => {});

  return () => {
    pause();
    onScreen.disconnect();
    resized.disconnect();
    box.removeEventListener("pointermove", onMove);
    box.removeEventListener("pointerleave", onLeave);
    gl.getExtension("WEBGL_lose_context")?.loseContext();
  };
});

export default class ElEndpapers extends Component {
  get text() {
    return this.args.text || DEFAULT_TEXT;
  }

  <template>
    <div class="el-endpapers" aria-hidden="true">
      <canvas
        class="el-endpapers__canvas"
        {{marbling text=this.text colours=@colours height=@height}}
      ></canvas>
      <span class="el-endpapers__fallback">{{this.text}}</span>
    </div>
  </template>
}
