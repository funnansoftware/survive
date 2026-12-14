shader_type canvas_item;

uniform vec2 player_feet;
uniform float covered_opacity : hint_range(0.0, 1.0) = 0.45;
varying vec2 relative_position;
varying float in_front;

void vertex() {
    // Sprite origins are at the roots. Only trees drawn over the player fade.
    in_front = step(player_feet.y, MODEL_MATRIX[3].y);
    vec2 world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
    relative_position = world - (player_feet - vec2(0.0, 17.0));
}

void fragment() {
    // Feather the fade just outside the coat and hood. The rest stays solid.
    float radius = length(relative_position / vec2(14.0, 19.0));
    float cover = in_front * (1.0 - smoothstep(0.85, 1.85, radius));
    COLOR.a *= mix(1.0, covered_opacity, cover);
}
