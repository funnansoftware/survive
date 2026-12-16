shader_type canvas_item;

uniform vec2 actor_feet[4];
uniform int actor_count = 1;
uniform float covered_opacity : hint_range(0.0, 1.0) = 0.45;
varying vec2 relative_position[4];

void vertex() {
    vec2 world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
    for (int i = 0; i < actor_count; i++) {
        // Sprite origins are at the roots. Ignore trees behind this actor.
        vec2 feet = actor_feet[i];
        vec2 center = feet - vec2(0.0, i == 0 ? 17.0 : 8.0);
        vec2 extent = i == 0 ? vec2(14.0, 19.0) : vec2(21.0, 19.0);
        relative_position[i] = feet.y <= MODEL_MATRIX[3].y ? (world - center) / extent : vec2(2.0);
    }
}

void fragment() {
    // Adjacent actors share a single fade so overlapping areas stay readable.
    float nearest = 4.0;
    for (int i = 0; i < actor_count; i++) {
        vec2 offset = relative_position[i];
        nearest = min(nearest, dot(offset, offset));
    }
    float cover = 1.0 - smoothstep(0.85, 1.85, sqrt(nearest));
    COLOR.a *= mix(1.0, covered_opacity, cover);
}
