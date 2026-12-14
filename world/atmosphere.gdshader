shader_type canvas_item;
render_mode unshaded;

void fragment() {
    vec2 edge = UV * 2.0 - 1.0;
    float vignette = dot(edge, edge);
    COLOR = vec4(0.025, 0.099, 0.147, 0.035 + 0.118 * vignette * vignette);
}
