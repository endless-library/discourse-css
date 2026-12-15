import Component from "@glimmer/component";
import { modifier } from "ember-modifier";

// "Member spiral": a sentence inviting people to become members, set in black
// along a slowly turning spiral. The whole card is a link. Moving the mouse
// over it whips the words into a whirlpool and speeds the spiral up; it settles
// back when the mouse leaves.
// A block for the Right Sidebar Blocks component, named el-member-spiral.
//
// Optional block params:
//   text  the sentence (default "you want to become an endless library member")
//   url   where it links (default https://shush.endlesslibrary.com.au/s)
//   height  in pixels (default 160)
//
// It only animates while it's on screen, draws one still frame for people who
// have asked their device to reduce motion, and falls back to the sentence on a
// plain card where WebGL isn't available.

const DEFAULT_TEXT = "you want to become an endless library member";
const DEFAULT_URL = "https://shush.endlesslibrary.com.au/s";
const FONT = 'italic 700 SIZEpx Georgia, "Times New Roman", serif';

const PITCH = 0.17; // distance between turns, as a fraction of the card's height
const BAND = 1; // how much of each turn the sentence's line takes up
const SPEED = 0.25; // radians per second, turning outwards
const SPEED_HOVER = 0.7;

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
uniform float u_rot;
uniform vec2 u_pointer;
uniform float u_stir;
uniform sampler2D u_text;
uniform float u_pitch;
uniform float u_band;
uniform float u_tile;

const float TAU = 6.28318530718;

void main() {
  vec2 uv = (gl_FragCoord.xy - 0.5 * u_res) / u_res.y;

  // the mouse: a whirlpool around the pointer, with a little lens in it
  vec2 d = uv - u_pointer;
  float near = exp(-dot(d, d) * 8.0);
  float twist = u_stir * 3.0 * near;
  float cs = cos(twist);
  float sn = sin(twist);
  vec2 p = u_pointer + mat2(cs, -sn, sn, cs) * d * (1.0 - 0.3 * u_stir * near);

  // where we are on the spiral: b runs 0..1 across one turn (outwards), and
  // rArm is the radius of the arm just inside this point, at the same angle
  float r = length(p);
  float a = atan(p.y, p.x) - u_rot;
  float b = fract(r / u_pitch - a / TAU);
  float rArm = r - b * u_pitch;

  // how far along the arm that is (its length from the middle), as a position
  // along the repeating sentence
  float along = 3.14159265 * (rArm * rArm - u_pitch * u_pitch * 0.8) / u_pitch;
  float u = fract(along / u_tile);

  // the sentence, letters' tops toward the middle
  float v = 1.0 - b / u_band;
  float letters = smoothstep(0.35, 0.65, texture2D(u_text, vec2(u, v)).r);

  // the spiral starts a little way out from the middle, so the words never
  // get squeezed into the very centre
  float px = 1.5 / u_res.y;
  float started = smoothstep(u_pitch * 0.9, u_pitch * 0.9 + px, rArm);

  float ink = letters * started;
  // black ink on a transparent canvas (premultiplied, so rgb stays 0), so the
  // page behind shows through whatever colour it is
  gl_FragColor = vec4(0.0, 0.0, 0.0, ink);
}
`;

function compile(gl, type, source) {
  const shader = gl.createShader(type);
  gl.shaderSource(shader, source);
  gl.compileShader(shader);
  return gl.getShaderParameter(shader, gl.COMPILE_STATUS) ? shader : null;
}

const fontAt = (size) => FONT.replace("SIZE", size);

// Draws the sentence, white on black, as one strip that is `height` tall and
// as long as it needs to be, with a gap and a small dot after it so the
// sentence can repeat along the spiral. Returns the strip's width.
function drawStrip(target, text, height) {
  const ctx = target.getContext("2d");

  // how tall the sentence is at a reference size, to fit it in the arm
  ctx.font = fontAt(100);
  const ref = ctx.measureText(text);
  const tall = ref.actualBoundingBoxAscent + ref.actualBoundingBoxDescent;
  const size = (100 * height * 0.78) / tall;

  ctx.font = fontAt(size);
  const m = ctx.measureText(text);
  const pad = size * 0.25;
  const gap = size * 1.5;
  const width = Math.ceil(pad + m.width + gap);

  target.width = width;
  target.height = height;
  ctx.fillStyle = "#000";
  ctx.fillRect(0, 0, width, height);

  ctx.font = fontAt(size);
  ctx.textAlign = "left";
  ctx.textBaseline = "alphabetic";
  ctx.fillStyle = "#fff";

  const ascent = (ref.actualBoundingBoxAscent * size) / 100;
  const descent = (ref.actualBoundingBoxDescent * size) / 100;
  const baseline = height / 2 + (ascent - descent) / 2;
  ctx.fillText(text, pad, baseline);

  // a dot in the gap
  ctx.beginPath();
  ctx.arc(pad + m.width + gap / 2, height / 2, height * 0.06, 0, Math.PI * 2);
  ctx.fill();

  return width;
}

const spiral = modifier((canvas, positional, { text, height }) => {
  const box = canvas.parentElement;
  if (height) {
    box.style.height = `${parseInt(height, 10) || 160}px`;
  }

  const gl = canvas.getContext("webgl", {
    alpha: true,
    premultipliedAlpha: true,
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
  const uRot = uniform("u_rot");
  const uPointer = uniform("u_pointer");
  const uStir = uniform("u_stir");
  const uTile = uniform("u_tile");
  gl.uniform1i(uniform("u_text"), 0);
  gl.uniform1f(uniform("u_pitch"), PITCH);
  gl.uniform1f(uniform("u_band"), BAND);

  // the sentence lives in a texture, redrawn whenever the size changes
  const sentence = String(text || DEFAULT_TEXT);
  const strip = document.createElement("canvas");
  const texture = gl.createTexture();
  gl.activeTexture(gl.TEXTURE0);
  gl.bindTexture(gl.TEXTURE_2D, texture);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, gl.LINEAR);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
  gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL, true);

  function uploadSentence(h) {
    // one texel per screen pixel, so the letters stay crisp
    const height = Math.max(16, Math.round(PITCH * BAND * h));
    const width = drawStrip(strip, sentence, height);
    gl.texImage2D(
      gl.TEXTURE_2D,
      0,
      gl.LUMINANCE,
      gl.LUMINANCE,
      gl.UNSIGNED_BYTE,
      strip
    );
    // how long one copy of the sentence is along the spiral
    gl.uniform1f(uTile, (width / height) * BAND * PITCH);
  }

  const reducedMotion = window.matchMedia(
    "(prefers-reduced-motion: reduce)"
  ).matches;

  let rot = 0;
  let last = 0;
  let frame = null;
  let hovering = false;
  let stir = 0;
  const pointer = [0, 0];
  const target = [0, 0];

  function draw(force = false) {
    const dpr = Math.min(window.devicePixelRatio || 1, 2);
    const w = Math.round(canvas.clientWidth * dpr);
    const h = Math.round(canvas.clientHeight * dpr);
    if (!w || !h) {
      return;
    }
    if (force || canvas.width !== w || canvas.height !== h) {
      canvas.width = w;
      canvas.height = h;
      gl.viewport(0, 0, w, h);
      uploadSentence(h);
    }
    gl.uniform2f(uRes, w, h);
    gl.uniform1f(uRot, rot);
    gl.uniform2f(uPointer, pointer[0], pointer[1]);
    gl.uniform1f(uStir, stir);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  }

  function tick(now) {
    const dt = last ? Math.min((now - last) / 1000, 0.1) : 0;
    last = now;

    pointer[0] += (target[0] - pointer[0]) * 0.15;
    pointer[1] += (target[1] - pointer[1]) * 0.15;
    stir += ((hovering ? 1 : 0) - stir) * 0.06;
    rot -= dt * (SPEED + (SPEED_HOVER - SPEED) * stir);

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

  return () => {
    pause();
    onScreen.disconnect();
    resized.disconnect();
    box.removeEventListener("pointermove", onMove);
    box.removeEventListener("pointerleave", onLeave);
    gl.getExtension("WEBGL_lose_context")?.loseContext();
  };
});

export default class ElMemberSpiral extends Component {
  get text() {
    return this.args.text || DEFAULT_TEXT;
  }

  get url() {
    return this.args.url || DEFAULT_URL;
  }

  <template>
    <a class="el-spiral" href={{this.url}} aria-label={{this.text}}>
      <canvas
        class="el-spiral__canvas"
        aria-hidden="true"
        {{spiral text=this.text height=@height}}
      ></canvas>
      <span class="el-spiral__fallback" aria-hidden="true">{{this.text}}</span>
    </a>
  </template>
}
