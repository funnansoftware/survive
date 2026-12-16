shader_type canvas_item;
render_mode unshaded;

// The red channel contains the Exposure enum from daylight.gd. Sample
// world pixels without filtering so a moving camera can't shift cover.
uniform sampler2D exposure : filter_nearest, repeat_disable;
uniform bool preview;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	if (preview) {
		int kind = int(round(texture(exposure, world / vec2(textureSize(exposure, 0))).r * 255.0));
		// Blue polygons show hearing in unlit areas. Red ones show vision.
		bool hearing = COLOR.b > COLOR.r;
		if (hearing != (kind == 4)) {
			discard;
		}
		if (kind >= 1 && kind <= 3) {
			COLOR.rgb = vec3(1.0, 0.64, 0.16);
			COLOR.a *= 0.74;
		}
	}
}
