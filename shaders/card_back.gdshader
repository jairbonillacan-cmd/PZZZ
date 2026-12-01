shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

uniform float surface_wear : hint_range(0.0, 1.0) = 0.0;
uniform float edge_wear : hint_range(0.0, 1.0) = 0.0;
uniform vec4 corner_wear_vec = vec4(0.0); // TL, TR, BL, BR en espacio frontal (se espeja en reverso)
uniform int defect_seed = 0;

uniform int scratch_count = 0;
uniform vec4 scratch_data[4];
uniform vec4 scratch_severities = vec4(0.0);

varying vec3 v_tangent_vs;
varying vec3 v_binormal_vs;

const float INV_PI = 0.318309886;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float get_vec4_comp(vec4 v, int idx) {
	if (idx == 0) return v.x;
	if (idx == 1) return v.y;
	if (idx == 2) return v.z;
	return v.w;
}

float eval_scratch_groove(vec2 uv, vec4 s_data, out vec2 perp_dir) {
	vec2 dir = vec2(cos(s_data.z), sin(s_data.z));
	perp_dir = vec2(-dir.y, dir.x);
	vec2 rel = (uv - s_data.xy) * vec2(1.0, 1.39);
	float along = dot(rel, dir);
	float across = abs(dot(rel, perp_dir));
	float half_len = max(s_data.w * 0.5, 0.005);
	float len_mask = smoothstep(half_len, half_len * 0.65, abs(along));
	float width_mask = smoothstep(0.0028, 0.0005, across);
	return len_mask * width_mask;
}

float eval_back_whitening(vec2 uv, float e_wear, vec4 c_wear_front, float seed_f) {
	float max_corner = max(max(c_wear_front.x, c_wear_front.y), max(c_wear_front.z, c_wear_front.w));
	if (e_wear < 0.004 && max_corner < 0.008) {
		return 0.0;
	}
	float edge_d = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	if (edge_d > 0.11) {
		return 0.0;
	}

	// Al voltear horizontalmente la carta, las esquinas izquierda y derecha se espejan.
	float tl_back = c_wear_front.y;
	float tr_back = c_wear_front.x;
	float bl_back = c_wear_front.w;
	float br_back = c_wear_front.z;

	float n1 = value_noise(uv * 64.0 + vec2(seed_f * 2.9, seed_f * 4.3));
	float n2 = value_noise(uv * 170.0 + vec2(seed_f * 6.1, seed_f * 1.9));
	float chip_noise = n1 * 0.62 + n2 * 0.38;

	// Muescas orgánicas de cartón blanco expuestas sobre el borde azul marino
	float edge_depth = e_wear * 0.038;
	float edge_hit = smoothstep(edge_depth, 0.0, edge_d - (chip_noise - 0.45) * edge_depth * 1.15) * step(0.015, e_wear);

	vec2 aspect_uv = vec2(uv.x, uv.y * 1.39);
	float d_tl = length(aspect_uv - vec2(0.0, 0.0));
	float d_tr = length(aspect_uv - vec2(1.0, 0.0));
	float d_bl = length(aspect_uv - vec2(0.0, 1.39));
	float d_br = length(aspect_uv - vec2(1.0, 1.39));

	float w_tl = smoothstep(0.010 + tl_back * 0.080, 0.002, d_tl - (chip_noise - 0.50) * 0.024) * step(0.02, tl_back);
	float w_tr = smoothstep(0.010 + tr_back * 0.080, 0.002, d_tr - (chip_noise - 0.50) * 0.024) * step(0.02, tr_back);
	float w_bl = smoothstep(0.010 + bl_back * 0.080, 0.002, d_bl - (chip_noise - 0.50) * 0.024) * step(0.02, bl_back);
	float w_br = smoothstep(0.010 + br_back * 0.080, 0.002, d_br - (chip_noise - 0.50) * 0.024) * step(0.02, br_back);

	return clamp(max(edge_hit, max(max(w_tl, w_tr), max(w_bl, w_br))), 0.0, 1.0);
}

void vertex() {
	v_tangent_vs = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
	v_binormal_vs = normalize((MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base_col = texture(albedo_tex, UV).rgb;
	float seed_f = float(defect_seed % 1000) * 0.037;

	float whitening = eval_back_whitening(UV, edge_wear, corner_wear_vec, seed_f);
	vec3 cardstock_white = vec3(0.92, 0.90, 0.86);
	vec3 final_albedo = mix(base_col, cardstock_white, whitening * 0.92);

	float wear_scuff = 0.0;
	if (surface_wear >= 0.005) {
		wear_scuff = surface_wear * (0.5 + 0.5 * value_noise(UV * 38.0 + seed_f));
	}
	float rough = mix(0.34 + wear_scuff * 0.35, 0.90, whitening);

	ALBEDO = final_albedo;
	ROUGHNESS = clamp(rough, 0.14, 0.95);
	METALLIC = 0.02 * (1.0 - whitening);
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	if (ndl > 0.0001) {
		vec3 h = normalize(VIEW + LIGHT);
		float ndh = max(dot(NORMAL, h), 0.0);

		// Conservación energética PBR de Godot 4 (/ PI)
		vec3 radiance = LIGHT_COLOR * INV_PI * ATTENUATION;

		DIFFUSE_LIGHT += ALBEDO * radiance * ndl;

		float spec_pow = mix(72.0, 14.0, ROUGHNESS);
		float base_spec = pow(ndh, spec_pow) * mix(0.14, 0.03, ROUGHNESS);
		SPECULAR_LIGHT += vec3(base_spec) * radiance * ndl;

		if (scratch_count > 0) {
			vec3 t_vs = normalize(v_tangent_vs);
			vec3 b_vs = normalize(v_binormal_vs);
			for (int i = 0; i < 4; i++) {
				if (i >= scratch_count) break;
				vec2 mirrored_uv = vec2(1.0 - scratch_data[i].x, scratch_data[i].y);
				vec4 back_s = vec4(mirrored_uv, -scratch_data[i].z, scratch_data[i].w);
				vec2 perp_dir = vec2(0.0, 1.0);
				float g = eval_scratch_groove(UV, back_s, perp_dir);
				float sev = get_vec4_comp(scratch_severities, i);
				if (g > 0.001 && sev > 0.001) {
					vec3 groove_n_dir = normalize(t_vs * perp_dir.x + b_vs * perp_dir.y);
					float aniso = abs(dot(h, groove_n_dir));
					float glint = pow(ndh, 14.0) * (0.35 + 0.65 * aniso);
					SPECULAR_LIGHT += vec3(0.95, 0.96, 1.0) * g * sev * glint * 1.4 * radiance * ndl;
				}
			}
		}
	}
}
