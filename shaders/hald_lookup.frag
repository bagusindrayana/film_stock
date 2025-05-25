#version 460 es
#include <flutter/runtime_effect.glsl>
precision highp float;

layout(location = 0) uniform lowp float inputIntensity;
layout(location = 1) uniform lowp float grainAmount;
layout(location = 2) uniform lowp float timeAmount;
layout(location = 3) uniform vec2 screenSize;

uniform lowp sampler2D inputImageTexture;
uniform highp sampler2D inputTextureCubeData;

out vec4 fragColor;

const float cubeSize = 8.0;
const float cubeRows = 64.0;
const float cubeColumns = 8.0;
const vec2 sliceSize = vec2(1.0 / 8.0, 1.0 / 64.0);

vec2 computeSliceOffset(float slice, vec2 sliceSize) {
  return sliceSize * vec2(mod(slice, cubeColumns), floor(slice / cubeColumns));
}

vec4 sampleAs3DTexture(vec3 color) {
  color = clamp(color, 0.0, 1.0);
  vec3 scaled = color * (cubeSize - 1.0);

  vec3 index0 = floor(scaled);
  vec3 index1 = min(index0 + 1.0, cubeSize - 1.0);
  vec3 frac = scaled - index0;

  vec4 c000, c001, c010, c011, c100, c101, c110, c111;

  for (int i = 0; i < 8; i++) {
    // vec3 idx = vec3(
    //   (i & 1) == 0 ? index0.x : index1.x,
    //   (i & 2) == 0 ? index0.y : index1.y,
    //   (i & 4) == 0 ? index0.z : index1.z
    // );

    vec3 idx = vec3(
        mod(floor(i / 1.0), 2.0) == 0.0 ? index0.x : index1.x,
        mod(floor(i / 2.0), 2.0) == 0.0 ? index0.y : index1.y,
        mod(floor(i / 4.0), 2.0) == 0.0 ? index0.z : index1.z
    );

    float slice = idx.z * cubeSize * cubeSize;
    vec2 sliceOffset = computeSliceOffset(slice, sliceSize);

    vec2 pixelSize = sliceSize / cubeSize;
    vec2 uv = pixelSize * 0.5 + idx.xy * pixelSize;

    vec4 sampleColor = texture(inputTextureCubeData, sliceOffset + uv);

    if (i == 0) c000 = sampleColor;
    else if (i == 1) c100 = sampleColor;
    else if (i == 2) c010 = sampleColor;
    else if (i == 3) c110 = sampleColor;
    else if (i == 4) c001 = sampleColor;
    else if (i == 5) c101 = sampleColor;
    else if (i == 6) c011 = sampleColor;
    else if (i == 7) c111 = sampleColor;
  }

  vec4 c00 = mix(c000, c100, frac.x);
  vec4 c01 = mix(c001, c101, frac.x);
  vec4 c10 = mix(c010, c110, frac.x);
  vec4 c11 = mix(c011, c111, frac.x);

  vec4 c0 = mix(c00, c10, frac.y);
  vec4 c1 = mix(c01, c11, frac.y);

  return mix(c0, c1, frac.z);
}

vec4 processColor(vec4 sourceColor){
   vec4 newColor = sampleAs3DTexture(clamp(sourceColor.rgb, 0.0, 1.0));
   return mix(sourceColor, vec4(newColor.rgb, sourceColor.w), inputIntensity);
}

float rand(vec2 co) {
    return fract(sin(dot(co.xy ,vec2(12.9898,78.233))) * 43758.5453);
}


float randChannel(vec2 uv, float offset) {
    return fract(sin(dot(uv + offset, vec2(12.9898,78.233))) * 43758.5453);
}


vec4 addGrain(vec4 color, vec2 uv, float time, float amount) {
    float grainR = (randChannel(uv * screenSize + time, 1.0) - 0.5) * amount;
    float grainG = (randChannel(uv * screenSize + time, 2.0) - 0.5) * amount;
    float grainB = (randChannel(uv * screenSize + time, 3.0) - 0.5) * amount;
    vec3 grain = vec3(grainR, grainG, grainB);

    return vec4(clamp(color.rgb + grain, 0.0, 1.0), color.a);
}

void main() {
   vec2 textureCoordinate = FlutterFragCoord().xy / screenSize;
   vec4 textureColor = texture(inputImageTexture, textureCoordinate);
   vec4 processedColor  = processColor(textureColor);
   fragColor = addGrain(processedColor, textureCoordinate, timeAmount, grainAmount);
}
