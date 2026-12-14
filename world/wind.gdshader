shader_type canvas_item;

void vertex() {
    float x = MODEL_MATRIX[3].x;
    float breeze = sin(TIME * 2.7 + x * 0.055) + sin(TIME * 1.7 + x * 0.19) * 0.5;
    VERTEX.x += round(breeze * 1.7 - 0.75) * (1.0 - UV.y);
}
