#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// Kính lỏng: viền cong bẻ hình phía sau vào trong, tách màu nhẹ ở mép và bắt
// sáng theo một hướng. Tọa độ tính bằng pixel thật của màn hình.
uniform vec2 uSize;     // Do engine đặt.
uniform vec4 uRect;     // x, y, rộng, cao của tấm kính.
uniform float uRadius;
uniform float uBezel;   // Bề rộng phần mép cong.
uniform float uBend;    // Độ bẻ hình tối đa.
uniform vec4 uTint;     // Màu phủ, alpha là độ đậm.
uniform float uShine;

uniform sampler2D uBackdrop;

out vec4 fragColor;

float roundedBox(vec2 p, vec2 halfSize, float r) {
  vec2 q = abs(p) - halfSize + r;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec3 backdrop(vec2 p) {
  vec2 uv = p / uSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uBackdrop, uv).rgb;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 halfSize = uRect.zw * 0.5;
  vec2 q = p - uRect.xy - halfSize;
  float d = roundedBox(q, halfSize, uRadius);
  vec2 e = vec2(0.75, 0.0);
  vec2 n = vec2(
    roundedBox(q + e.xy, halfSize, uRadius) - roundedBox(q - e.xy, halfSize, uRadius),
    roundedBox(q + e.yx, halfSize, uRadius) - roundedBox(q - e.yx, halfSize, uRadius));
  n /= max(length(n), 1e-4);

  // 0 ở giữa, 1 ở sát mép; mặt cong hình cung tròn.
  float t = clamp(1.0 + d / uBezel, 0.0, 1.0);
  float slope = 1.0 - sqrt(max(1.0 - t * t, 0.0));
  float bend = uBend * slope;

  vec3 color = vec3(
    backdrop(p - n * bend * 1.10).r,
    backdrop(p - n * bend).g,
    backdrop(p - n * bend * 0.90).b);

  float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
  color = mix(vec3(luma), color, 1.35);
  color = mix(color, uTint.rgb, uTint.a);

  float facing = dot(n, normalize(vec2(-0.55, -0.83)));
  float rim = smoothstep(-3.2, -0.6, d);
  float light = rim * (0.18 + 0.82 * pow(abs(facing), 2.0));
  color += uShine * (light + 0.10 * slope * max(facing, 0.0));

  fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
