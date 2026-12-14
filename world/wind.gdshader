shader_type canvas_item;

void vertex() {
    vec2 root = MODEL_MATRIX[3].xy;
    float phase = dot(root, vec2(0.048, 0.023));
    float breeze = sin(TIME * 1.65 + phase) * 0.86 + sin(TIME * 0.94 + phase * 1.8) * 0.38;
    VERTEX.x += breeze * (1.0 - UV.y);
}
