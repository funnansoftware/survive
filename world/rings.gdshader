shader_type canvas_item;
uniform sampler2D water : filter_nearest, repeat_disable;
varying vec2 world;

void vertex() {
    world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
    COLOR.a *= texture(water, world / vec2(textureSize(water, 0))).r;
}
