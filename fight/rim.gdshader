shader_type canvas_item;
// 그림의 가장자리를 한 색으로 물들인다. 맞을 때와 강한 공격을 준비할 때 쓴다.
uniform vec4 rim_color : source_color = vec4(1.0, 0.6, 0.2, 1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float width = 9.0;

void fragment() {
	float inside = 1.0;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5236;
		vec2 d = vec2(cos(a), sin(a)) * TEXTURE_PIXEL_SIZE * width;
		inside = min(inside, 0.5 * (texture(TEXTURE, UV + d).a + texture(TEXTURE, UV + d * 0.5).a));
	}
	float edge = (1.0 - inside) * amount;
	COLOR.rgb = mix(COLOR.rgb, rim_color.rgb, clamp(edge + amount * 0.12, 0.0, 1.0));
}
