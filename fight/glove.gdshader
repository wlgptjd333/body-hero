shader_type canvas_item;
// 빨간 글러브 그림의 빨간 곳만 다른 색으로 바꾼다. 손목 띠와 먹색 선은 그대로 둔다.

uniform vec3 tint : source_color = vec3(1.0);
varying vec4 shade;

void vertex() {
	shade = COLOR;
}

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float high = max(t.r, max(t.g, t.b));
	float low = min(t.r, min(t.g, t.b));
	float red = smoothstep(0.45, 0.7, (high - low) / max(high, 0.001));
	vec3 painted = mix(tint * high * 1.15, vec3(high), low * 0.6);   // 밝은 곳은 조금 하얗게 남겨 가죽 느낌을 살린다
	COLOR = vec4(mix(t.rgb, painted, red), t.a) * shade;
}
