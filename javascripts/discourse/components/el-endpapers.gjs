import Component from "@glimmer/component";
import { modifier } from "ember-modifier";

// "Endpapers": marbled ink, like the decorated paper inside old book covers,
// drifting slowly. Moving the mouse over it swirls the ink.
// A block for the Right Sidebar Blocks component, named el-endpapers.
//
// Optional block params:
//   height   in pixels (default 160)
//   caption  a little label in the corner, e.g. "Endless Library"
//   colours  four hex colours, comma separated: paper, ink, accent, veins
//            (default #f3ecdd,#24324d,#a2423d,#111111)
//
// It only animates while it's on screen, draws one still frame for people who
// have asked their device to reduce motion, and falls back to a plain paper
// colour where WebGL isn't available.

const DEFAULT_COLOURS = ["#f3ecdd", "#24324d", "#a2423d", "#111111"];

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

// which colour each stripe gets: mostly paper, with ink and accent between
vec3 stripe(float id) {
  float k = mod(id, 6.0);
  if (k < 1.0) return u_c1;
  if (k < 2.0) return u_c0;
  if (k < 3.0) return u_c2;
  if (k < 4.0) return u_c0;
  if (k < 5.0) return mix(u_c1, u_c0, 0.55);
  return u_c0;
}

void main() {
  vec2 uv = (gl_FragCoord.xy - 0.5 * u_res) / u_res.y;

  // the ink twists around the pointer
  vec2 d = uv - u_pointer;
  float twist = 1.3 * exp(-dot(d, d) * 3.0);
  float cs = cos(twist);
  float sn = sin(twist);
  vec2 p = (u_pointer + mat2(cs, -sn, sn, cs) * d) * 1.1;

  // marbling: noise folded into itself
  float t = u_time * 0.05;
  vec2 q = vec2(fbm(p + vec2(0.0, t)), fbm(p + vec2(5.2, 1.3) - t));
  vec2 w = vec2(
    fbm(p + 2.2 * q + vec2(1.7, 9.2) + 1.5 * t),
    fbm(p + 2.2 * q + vec2(8.3, 2.8) - t)
  );
  float f = fbm(p + 2.5 * w);

  // flowing stripes of colour, like ink combed across the size bath
  float v = (p.y + 1.8 * f + 0.6 * w.x) * 4.2;
  float id = floor(v);
  float s = fract(v);
  vec3 col = mix(stripe(id), stripe(id + 1.0), smoothstep(0.7, 1.0, s));

  // a fine dark vein where two colours meet
  float edge = min(s, 1.0 - s);
  col = mix(col, u_c3, (1.0 - smoothstep(0.0, 0.035, edge)) * 0.45);

  // a little paper grain
  col *= 0.97 + 0.03 * hash(gl_FragCoord.xy);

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

const marbling = modifier((canvas, positional, { colours, height }) => {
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
  palette(colours).forEach((c, i) => gl.uniform3fv(uniform(`u_c${i}`), c));

  const reducedMotion = window.matchMedia(
    "(prefers-reduced-motion: reduce)"
  ).matches;

  let time = 12;
  let last = 0;
  let frame = null;
  let hovering = false;
  const pointer = [0, 0];
  const target = [0, 0];

  function draw() {
    const dpr = Math.min(window.devicePixelRatio || 1, 1.5);
    const w = Math.round(canvas.clientWidth * dpr);
    const h = Math.round(canvas.clientHeight * dpr);
    if (canvas.width !== w || canvas.height !== h) {
      canvas.width = w;
      canvas.height = h;
      gl.viewport(0, 0, w, h);
    }
    gl.uniform2f(uRes, w, h);
    gl.uniform1f(uTime, time);
    gl.uniform2f(uPointer, pointer[0], pointer[1]);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  }

  function tick(now) {
    time += last ? Math.min((now - last) / 1000, 0.1) : 0;
    last = now;

    // with no mouse over it, the swirl wanders about by itself
    if (!hovering) {
      const aspect = canvas.clientWidth / Math.max(canvas.clientHeight, 1);
      target[0] = Math.cos(time * 0.21) * 0.3 * aspect;
      target[1] = Math.sin(time * 0.33) * 0.25;
    }
    pointer[0] += (target[0] - pointer[0]) * 0.04;
    pointer[1] += (target[1] - pointer[1]) * 0.04;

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

export default class ElEndpapers extends Component {
  <template>
    <div class="el-endpapers" aria-hidden="true">
      <canvas
        class="el-endpapers__canvas"
        {{marbling colours=@colours height=@height}}
      ></canvas>
      {{#if @caption}}
        <span class="el-endpapers__caption">{{@caption}}</span>
      {{/if}}
    </div>
  </template>
}
