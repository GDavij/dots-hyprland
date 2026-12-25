#version 440
layout(location = 0) in vec2 uv;
layout(location = 1) in float fold;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float unroll;
    float sway;
    float phase;
    float w;
    float h;
};
layout(binding = 1) uniform sampler2D source;
void main() {
    vec4 c = texture(source, uv);
    // Light on the raised folds, shade in the hollows (colours are premultiplied)
    c.rgb = clamp(c.rgb * (1.0 + 0.25 * fold) + max(fold, 0.0) * 0.07 * c.a, 0.0, c.a);
    fragColor = c * qt_Opacity * smoothstep(0.0, 0.12, unroll);
}
