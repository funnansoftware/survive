shader_type canvas_item;
render_mode unshaded;

uniform sampler2D water : filter_nearest, repeat_disable;
varying vec2 world;
varying float opacity;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
    opacity = COLOR.a;
}

void fragment() {
    vec2 uv = world / vec2(textureSize(water, 0));
    float mask = texture(water, uv).r;
    // Thin broken horizontal strips of reflected color move in the rain.
    float wave = sin(world.y * 1.27 + TIME * 4.0) + sin(world.y * 0.37 - TIME * 3.0);
    vec2 offset = vec2(round(wave), 0.0) * TEXTURE_PIXEL_SIZE;
    vec4 mirror = texture(TEXTURE, UV + offset);
    COLOR = vec4(mix(mirror.rgb, vec3(0.19, 0.33, 0.40), 0.25),
        mirror.a * opacity * mask * (0.51 + 0.12 * wave));
}
