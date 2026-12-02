// fondue.gdshader — bubbling molten cheese for vats and fondue falls (owner: look-dev).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://assets/shaders/noise.gdshaderinc"
#include "res://assets/shaders/wet.gdshaderinc"

uniform vec4 crust_color : source_color = vec4(0.58, 0.20, 0.03, 1.0);
uniform vec4 molten_color : source_color = vec4(1.0, 0.62, 0.10, 1.0);
uniform vec4 hot_color : source_color = vec4(1.0, 0.86, 0.35, 1.0);
uniform float flow_speed = 0.25;
uniform float swirl_speed = 0.15;
uniform float scale = 1.1;
uniform float emission_strength : hint_range(0.0, 4.0) = 0.70;
uniform float bump_strength : hint_range(0.0, 2.0) = 0.85;

varying vec3 v_wpos;
varying vec3 v_wnrm;

float fondue_field(vec3 wp, vec3 n) {
	vec3 w = rat_tri_weights(n, 6.0);
	bool is_top = abs(n.y) >= 0.5;
	vec3 p = wp * scale;
	if (is_top) {
		float t = TIME * swirl_speed;
		p.x += sin(wp.z * 0.6 + t) * 0.4;
		p.z += cos(wp.x * 0.6 - t * 0.8) * 0.4;
		p.y += t * 0.6;
	} else {
		p.y += TIME * flow_speed;
	}
	float f = rat_fbm3(p * 1.4, 4);
	vec2 w2 = rat_worley2((p.xz * w.y + p.zy * w.x + p.xy * w.z) * 1.3 + vec2(f * 0.8));
	float vein = smoothstep(0.08, 0.48, w2.y - w2.x);
	float bubble = smoothstep(0.32, 0.05, w2.x) * 0.65;
	return clamp(mix(f * 0.7, 1.0, vein * 0.6 + bubble * 0.5), 0.0, 1.0);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_wnrm);
	float h = fondue_field(v_wpos, n);
	float e = 0.03;
	float hx = fondue_field(v_wpos + vec3(e, 0.0, 0.0), n);
	float hy = fondue_field(v_wpos + vec3(0.0, e, 0.0), n);
	float hz = fondue_field(v_wpos + vec3(0.0, 0.0, e), n);
	vec3 g = vec3(hx - h, hy - h, hz - h) / e * 0.03;
	g -= dot(g, n) * n;
	vec3 nw = normalize(n - g * bump_strength);

	float vein = smoothstep(0.30, 0.78, h);
	float hot = smoothstep(0.70, 0.96, h);
	vec3 alb = mix(crust_color.rgb, molten_color.rgb, vein);
	alb = mix(alb, hot_color.rgb, hot * 0.65);

	ALBEDO = alb;
	ROUGHNESS = mix(0.45, 0.16, vein);
	METALLIC = 0.0;
	SPECULAR = 0.55;
	EMISSION = vec3(1.0, 0.45, 0.05) * smoothstep(0.32, 0.88, h) * emission_strength;
	NORMAL = rat_world_to_view_n(VIEW_MATRIX, nw);
}
