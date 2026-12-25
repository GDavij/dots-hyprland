#version 440
// App drawer as cloth: it leaves the dock narrow and folded, then unrolls upwards and settles.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 uv;
layout(location = 1) out float fold;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float unroll; // 0 inside the dock, 1 fully open
    float sway;   // how much the cloth still moves
    float phase;  // travels along the folds
    float w;
    float h;
};
void main() {
    uv = qt_MultiTexCoord0;
    float far = 1.0 - uv.y; // distance from the dock edge
    float side = uv.x - 0.5;
    float width = mix(0.18, 1.0, smoothstep(0.0, 1.0, unroll * 1.7 - far * 0.7));
    float x = 0.5 + side * width + sin(far * 6.0 - phase) * 0.035 * sway * far;
    float hem = sin(uv.x * 10.0 + phase) * 0.045 * sway * far;
    float y = 1.0 - far * unroll + hem;
    fold = cos(uv.x * 10.0 + far * 4.0 + phase) * sway;
    gl_Position = qt_Matrix * vec4(x * w, y * h, 0.0, 1.0);
}
