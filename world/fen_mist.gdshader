shader_type canvas_item;
// Two low, wind-sheared strata projected in world space, below the actors.
uniform sampler2D wisps : repeat_enable, filter_linear;
varying vec2 world;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
    vec2 p = floor(world) / vec2(435.0, 93.0);
    float drift = TIME * 0.014;
    float a = texture(wisps, p - vec2(drift, 0.0)).r;
    float b = texture(wisps, p * vec2(0.63, 0.45) - vec2(drift * 0.41, 0.0)).r;
    float veil = smoothstep(0.52, 0.85, 0.58 * a + 0.42 * b);
    float fade = smoothstep(2160.0, 2320.0, world.x);
    COLOR = vec4(COLOR.rgb * vec3(0.75, 0.89, 0.86), fade * (0.024 + 0.23 * veil));
}
