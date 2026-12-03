shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

uniform float surface_wear : hint_range(0.0, 1.0) = 0.0;
uniform float edge_wear : hint_range(0.0, 1.0) = 0.0;
uniform vec4 corner_wear_vec = vec4(0.0); // TL, TR, BL, BR en espacio frontal (se espeja en reverso)
uniform int defect_seed = 0;
uniform int authenticity_mode = 0; // 0=genuine, 1=counterfeit, 2=altered_ink
uniform float uv_blacklight : hint_range(0.0, 1.0) = 0.0;

uniform int scratch_count = 0;
uniform vec4 scratch_data[4];
uniform vec4 scratch_severities = vec4(0.0);

varying vec3 v_tangent_vs;
varying vec3 v_binormal_vs;
// Rayones del reverso evaluados una sola vez por píxel en fragment(): peso (g·sev) y perpendicular en UV de cada rayón.
// light() solo agrega el destello dependiente de la luz, en vez de repetir trigonometría por cada luz.
varying vec4 v_back_scratch_w;
varying vec4 v_back_scratch_perp_a; // perp. de los rayones 0 y 1
varying vec4 v_back_scratch_perp_b; // perp. de los rayones 2 y 3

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

float is_factory_print_line(float ang) {
	return step(min(abs(sin(ang)), abs(cos(ang))), 0.035);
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

float eval_back_corner_chip(float dist_c, float c_val, float chip_noise) {
	if (c_val < 0.038) {
		return 0.0;
	}
	if (c_val < 0.095) {
		// Micro-puntito blanco de cuchilla de fábrica en el vértice redondeado real (d_tip ≈ 0.0232)
		float dot_r = 0.0295 + (c_val - 0.038) * 0.15;
		return smoothstep(dot_r, 0.0232, dist_c - (chip_noise - 0.50) * 0.004) * 0.86;
	}
	// Desgaste real de esquina usada / jugada (Played)
	float wear_r = 0.035 + (c_val - 0.095) * 0.095;
	return smoothstep(wear_r, 0.0225, dist_c - (chip_noise - 0.50) * 0.024);
}

float eval_back_whitening(vec2 uv, float e_wear, vec4 c_wear_front, float seed_f) {
	float max_corner = max(max(c_wear_front.x, c_wear_front.y), max(c_wear_front.z, c_wear_front.w));
	if (e_wear < 0.038 && max_corner < 0.038) {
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

	// Muescas orgánicas de cartón blanco expuestas SOLO en cartas con desgaste de uso (Played >= 0.04)
	float eff_e = max(0.0, e_wear - 0.038);
	float edge_depth = eff_e * 0.042;
	float edge_hit = smoothstep(edge_depth, 0.0, edge_d - (chip_noise - 0.45) * edge_depth * 1.15) * step(0.040, e_wear);

	vec2 aspect_uv = vec2(uv.x, uv.y * 1.39);
	float d_tl = length(aspect_uv - vec2(0.0, 0.0));
	float d_tr = length(aspect_uv - vec2(1.0, 0.0));
	float d_bl = length(aspect_uv - vec2(0.0, 1.39));
	float d_br = length(aspect_uv - vec2(1.0, 1.39));

	float w_tl = eval_back_corner_chip(d_tl, tl_back, chip_noise);
	float w_tr = eval_back_corner_chip(d_tr, tr_back, chip_noise);
	float w_bl = eval_back_corner_chip(d_bl, bl_back, chip_noise);
	float w_br = eval_back_corner_chip(d_br, br_back, chip_noise);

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
	if (surface_wear >= 0.020) {
		wear_scuff = (surface_wear - 0.018) * (0.5 + 0.5 * value_noise(UV * 38.0 + seed_f));
	}
	float rough = mix(0.34 + wear_scuff * 0.35, 0.90, whitening);

	vec4 scratch_w = vec4(0.0);
	vec4 scratch_perp_a = vec4(0.0, 1.0, 0.0, 1.0);
	vec4 scratch_perp_b = vec4(0.0, 1.0, 0.0, 1.0);
	if (scratch_count > 0) {
		for (int i = 0; i < 4; i++) {
			if (i >= scratch_count) break;
			// Las print lines 0°/90° solo ocurren en la lámina holo frontal, nunca en el reverso de cartón.
			if (is_factory_print_line(scratch_data[i].z) > 0.5) continue;
			vec2 mirrored_uv = vec2(1.0 - scratch_data[i].x, scratch_data[i].y);
			vec4 back_s = vec4(mirrored_uv, -scratch_data[i].z, scratch_data[i].w);
			vec2 perp_dir = vec2(0.0, 1.0);
			float g = eval_scratch_groove(UV, back_s, perp_dir);
			float sev = get_vec4_comp(scratch_severities, i);
			if (g > 0.001 && sev > 0.001) {
				if (i == 0) {
					scratch_w.x = g * sev;
					scratch_perp_a.xy = perp_dir;
				} else if (i == 1) {
					scratch_w.y = g * sev;
					scratch_perp_a.zw = perp_dir;
				} else if (i == 2) {
					scratch_w.z = g * sev;
					scratch_perp_b.xy = perp_dir;
				} else {
					scratch_w.w = g * sev;
					scratch_perp_b.zw = perp_dir;
				}
			}
		}
	}
	v_back_scratch_w = scratch_w;
	v_back_scratch_perp_a = scratch_perp_a;
	v_back_scratch_perp_b = scratch_perp_b;

	vec3 uv_emit = vec3(0.0);
	if (uv_blacklight > 0.01) {
		vec2 aspect_uv = vec2(UV.x, UV.y * 1.39);
		uv_emit += vec3(0.06, 0.04, 0.16) * uv_blacklight;

		// Anillo de seguridad UV Dekimon en el centro del reverso (presente en auténticas y alteradas, AUSENTE en falsificaciones)
		if (authenticity_mode != 1) {
			vec2 center_uv = vec2(0.50, 0.50 * 1.39);
			float d_c = length(aspect_uv - center_uv);
			float outer_ring = smoothstep(0.245, 0.232, d_c) - smoothstep(0.218, 0.205, d_c);
			float inner_ring = smoothstep(0.158, 0.148, d_c) - smoothstep(0.138, 0.128, d_c);
			float ang = atan(aspect_uv.y - center_uv.y, aspect_uv.x - center_uv.x);
			float compass = smoothstep(0.70, 0.96, abs(cos(ang * 4.0))) * smoothstep(0.228, 0.145, d_c) * step(0.140, d_c);
			float seal = clamp(outer_ring + inner_ring * 0.85 + compass * 0.65, 0.0, 1.0);
			uv_emit += vec3(0.06, 0.92, 1.0) * seal * 1.40 * uv_blacklight;
		}

		if (authenticity_mode == 1) {
			// Reverso falso: sin sello UV central + papel con blanqueador óptico desigual y rejilla bootleg
			float oba = smoothstep(0.35, 0.78, value_noise(UV * 10.0 + vec2(seed_f * 1.9, seed_f * 3.1)));
			float fake_grid = smoothstep(0.80, 0.97, abs(sin((UV.x - UV.y * 1.39) * 32.0)));
			uv_emit += vec3(0.82, 0.28, 0.72) * (oba * 0.45 + fake_grid * 0.50) * uv_blacklight;
		} else if (authenticity_mode == 2) {
			// Tinta de plumón en bordes traseros (para disimular whitening azul marino)
			float edge_d = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
			float ink_n = value_noise(UV * 24.0 + vec2(seed_f * 3.1, seed_f * 5.2));
			float border_ink = smoothstep(0.085, 0.008, edge_d) * smoothstep(0.28, 0.64, ink_n);
			float d_tl = length(aspect_uv - vec2(0.0, 0.0));
			float d_tr = length(aspect_uv - vec2(1.0, 0.0));
			float d_bl = length(aspect_uv - vec2(0.0, 1.39));
			float d_br = length(aspect_uv - vec2(1.0, 1.39));
			float c_ink = max(
				max(smoothstep(0.18, 0.02, d_tl), smoothstep(0.18, 0.02, d_tr)),
				max(smoothstep(0.18, 0.02, d_bl), smoothstep(0.18, 0.02, d_br))
			) * smoothstep(0.24, 0.58, ink_n);
			float altered_mask = clamp(max(border_ink, c_ink), 0.0, 1.0);
			uv_emit += vec3(1.0, 0.10, 0.80) * altered_mask * 1.65 * uv_blacklight;
		}
	}

	ALBEDO = final_albedo;
	EMISSION = uv_emit;
	ROUGHNESS = clamp(rough, 0.14, 0.95);
	METALLIC = 0.02 * (1.0 - whitening);
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	if (ndl > 0.0001) {
		vec3 h = normalize(VIEW + LIGHT);
		float ndh = max(dot(NORMAL, h), 0.0);

		// Conservación PBR de Godot 4 (/ PI); Godot aplica ALBEDO * (1.0 - METALLIC) tras light()
		vec3 radiance = LIGHT_COLOR * INV_PI * ATTENUATION;

		DIFFUSE_LIGHT += radiance * ndl;

		float spec_pow = mix(72.0, 14.0, ROUGHNESS);
		float base_spec = pow(ndh, spec_pow) * mix(0.14, 0.03, ROUGHNESS);
		SPECULAR_LIGHT += vec3(base_spec) * radiance * ndl;

		// Rayones diagonales: peso y perpendicular ya precalculados por píxel; aquí solo el destello que depende de la luz
		float scratch_sum = v_back_scratch_w.x + v_back_scratch_w.y + v_back_scratch_w.z + v_back_scratch_w.w;
		if (scratch_count > 0 && scratch_sum > 0.0) {
			vec3 t_vs = normalize(v_tangent_vs);
			vec3 b_vs = normalize(v_binormal_vs);
			float glint_base = pow(ndh, 14.0);
			for (int i = 0; i < 4; i++) {
				if (i >= scratch_count) break;
				float w = get_vec4_comp(v_back_scratch_w, i);
				if (w > 0.0) {
					vec2 perp_dir = vec2(0.0, 1.0);
					if (i == 0) {
						perp_dir = v_back_scratch_perp_a.xy;
					} else if (i == 1) {
						perp_dir = v_back_scratch_perp_a.zw;
					} else if (i == 2) {
						perp_dir = v_back_scratch_perp_b.xy;
					} else {
						perp_dir = v_back_scratch_perp_b.zw;
					}
					vec3 groove_n_dir = normalize(t_vs * perp_dir.x + b_vs * perp_dir.y);
					float aniso = abs(dot(h, groove_n_dir));
					float glint = glint_base * (0.35 + 0.65 * aniso);
					SPECULAR_LIGHT += vec3(0.95, 0.96, 1.0) * w * glint * 1.4 * radiance * ndl;
				}
			}
		}
	}
}
