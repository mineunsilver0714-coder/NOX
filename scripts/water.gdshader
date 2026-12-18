// 물: 잔물결 + 반짝임. 채도는 배경처럼 발전소 수를 따른다.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
global uniform float world_saturation;
uniform vec3 deep : source_color = vec3(0.12, 0.3, 0.45);
uniform vec3 shallow : source_color = vec3(0.35, 0.62, 0.8);
uniform float alpha = 0.78;
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(wp.x * 1.3 + TIME * 1.6) * 0.5 + sin(wp.z * 1.7 - TIME * 1.2) * 0.5;
	float sparkle = step(0.93, fract(sin(dot(floor(wp.xz * 4.0), vec2(12.9898, 78.233)) + floor(TIME * 3.0)) * 43758.5));
	vec3 c = mix(deep, shallow, w * 0.25 + 0.5);
	float g = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(g), c, clamp(world_saturation, 0.0, 1.0));
	ALBEDO = c;
	EMISSION = vec3(0.6, 0.8, 1.0) * sparkle * 0.6 + c * 0.08;
	ROUGHNESS = 0.15;
	ALPHA = alpha;
}
