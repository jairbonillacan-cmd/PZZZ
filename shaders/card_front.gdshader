shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask_tex : hint_default_black, filter_linear, repeat_disable;

uniform int finish_mode = 0; // 0=standard, 1=reverse_holo, 2=holo_foil, 3=full_art_holo, 4=gold_etched
uniform float surface_wear : hint_range(0.0, 1.0) = 0.0;
uniform float edge_wear : hint_range(0.0, 1.0) = 0.0;
uniform vec4 corner_wear_vec = vec4(0.0); // TL, TR, BL, BR en espacio frontal
uniform int defect_seed = 0;

uniform int scratch_count = 0;
uniform vec4 scratch_data[4]; // xy = uv, z = angle, w = length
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

vec3 spectral_rainbow(float t) {
	vec3 a = vec3(0.50, 0.50, 0.50);
	vec3 b = vec3(0.50, 0.50, 0.50);
	vec3 c = vec3(1.0, 1.0, 1.0);
	vec3 d = vec3(0.00, 0.33, 0.67);
	return a + b * cos(6.28318 * (c * t + d));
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

float eval_whitening(vec2 uv, float e_wear, vec4 c_wear, float seed_f) {
	float max_corner = max(max(c_wear.x, c_wear.y), max(c_wear.z, c_wear.w));
	if (e_wear < 0.004 && max_corner < 0.008) {
		return 0.0;
	}
	float edge_d = min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y));
	if (edge_d > 0.11) {
		return 0.0;
	}

	float n1 = value_noise(uv * 68.0 + vec2(seed_f * 3.1, seed_f * 1.7));
	float n2 = value_noise(uv * 165.0 + vec2(seed_f * 5.7, seed_f * 2.3));
	float chip_noise = n1 * 0.65 + n2 * 0.35;

	float edge_depth = e_wear * 0.022;
	float edge_hit = smoothstep(edge_depth, 0.0, edge_d - (chip_noise - 0.5) * edge_depth * 0.9) * step(0.005, e_wear);

	vec2 aspect_uv = vec2(uv.x, uv.y * 1.39);
	float d_tl = length(aspect_uv - vec2(0.0, 0.0));
	float d_tr = length(aspect_uv - vec2(1.0, 0.0));
	float d_bl = length(aspect_uv - vec2(0.0, 1.39));
	float d_br = length(aspect_uv - vec2(1.0, 1.39));

	float w_tl = smoothstep(0.006 + c_wear.x * 0.055, 0.0, d_tl - (chip_noise - 0.55) * 0.018) * step(0.01, c_wear.x);
	float w_tr = smoothstep(0.006 + c_wear.y * 0.055, 0.0, d_tr - (chip_noise - 0.55) * 0.018) * step(0.01, c_wear.y);
	float w_bl = smoothstep(0.006 + c_wear.z * 0.055, 0.0, d_bl - (chip_noise - 0.55) * 0.018) * step(0.01, c_wear.z);
	float w_br = smoothstep(0.006 + c_wear.w * 0.055, 0.0, d_br - (chip_noise - 0.55) * 0.018) * step(0.01, c_wear.w);

	return clamp(max(edge_hit, max(max(w_tl, w_tr), max(w_bl, w_br))), 0.0, 1.0);
}

void vertex() {
	v_tangent_vs = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
	v_binormal_vs = normalize((MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base_col = texture(albedo_tex, UV).rgb;
	vec4 mask = finish_mode > 0 ? texture(mask_tex, UV) : vec4(0.0);
	float seed_f = float(defect_seed % 1000) * 0.037;

	// Relieve topográfico grabado (etched) para Secret Gold
	if (finish_mode == 4) {
		float etch_mask = max(mask.r, mask.b * 0.65);
		if (etch_mask > 0.1) {
			vec2 p = (UV - vec2(0.5, 0.40)) * vec2(1.0, 1.39);
			float dist = length(p);
			float wave = sin(dist * 170.0 + p.x * 26.0 - p.y * 18.0);
			vec2 grad_dir = dist > 0.001 ? (p / dist) : vec2(1.0, 0.0);
			float bump = wave * 0.16 * etch_mask;
			NORMAL = normalize(NORMAL + v_tangent_vs * grad_dir.x * bump + v_binormal_vs * grad_dir.y * bump);
		}
	}

	float whitening = eval_whitening(UV, edge_wear, corner_wear_vec, seed_f);
	vec3 final_albedo = mix(base_col, vec3(0.91, 0.90, 0.87), whitening * 0.55);

	float wear_scuff = 0.0;
	if (surface_wear >= 0.005) {
		wear_scuff = surface_wear * (0.5 + 0.5 * value_noise(UV * 36.0 + seed_f));
	}
	float rough = 0.34 + wear_scuff * 0.32;
	float metal = 0.03;

	if (finish_mode == 1) {
		rough = mix(0.32, 0.20, mask.g) + wear_scuff * 0.28;
		metal = mix(0.03, 0.34, mask.g);
	} else if (finish_mode == 2) {
		float area = max(mask.r, mask.b * 0.25);
		rough = mix(0.32, 0.18, area) + wear_scuff * 0.28;
		metal = mix(0.03, 0.38, area);
	} else if (finish_mode == 3) {
		float area = max(mask.r, mask.b * 0.35);
		rough = mix(0.30, 0.18, area) + wear_scuff * 0.25;
		metal = mix(0.05, 0.42, area);
	} else if (finish_mode == 4) {
		float area = max(mask.r, mask.b * 0.80);
		rough = mix(0.28, 0.16, area) + wear_scuff * 0.22;
		metal = mix(0.12, 0.56, area);
	}

	for (int i = 0; i < 4; i++) {
		if (i >= scratch_count) break;
		vec2 unused_perp = vec2(0.0);
		float g = eval_scratch_groove(UV, scratch_data[i], unused_perp);
		float sev = get_vec4_comp(scratch_severities, i);
		rough = clamp(rough + g * sev * 0.16, 0.10, 0.95);
	}

	ALBEDO = final_albedo;
	ROUGHNESS = clamp(mix(rough, 0.88, whitening * 0.6), 0.10, 0.95);
	METALLIC = metal * (1.0 - whitening * 0.8);
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	if (ndl > 0.0001) {
		vec3 h = normalize(VIEW + LIGHT);
		float ndh = max(dot(NORMAL, h), 0.0);

		// En Godot 4 Forward+, LIGHT_COLOR ya incluye factor PI; dividir entre PI conserva energía PBR.
		vec3 radiance = LIGHT_COLOR * INV_PI * ATTENUATION;

		// Iluminación difusa física equilibrada con compresión suave para preservar legibilidad bajo Tasación Intensa (5.2)
		vec3 diff_raw = ALBEDO * (1.0 - METALLIC * 0.30) * radiance * (ndl * 0.76);
		DIFFUSE_LIGHT += diff_raw / (vec3(1.0) + diff_raw * 0.38);

		// Brillo especular satinado moderado del cartón
		float spec_pow = mix(84.0, 18.0, ROUGHNESS);
		float base_spec = pow(ndh, spec_pow) * mix(0.12, 0.025, ROUGHNESS);
		SPECULAR_LIGHT += vec3(base_spec) * radiance * ndl;

		vec3 t_vs = normalize(v_tangent_vs);
		vec3 b_vs = normalize(v_binormal_vs);

		// Difracción holográfica cromática solo para acabados > 0 (ahorra muestreo en cartas estándar)
		if (finish_mode > 0) {
			vec4 mask = texture(mask_tex, UV);
			float view_tilt_x = dot(h, t_vs);
			float view_tilt_y = dot(h, b_vs);
			float holo_phase = view_tilt_x * 2.5 + view_tilt_y * 2.0;
			vec3 holo_spec = vec3(0.0);

			if (finish_mode == 1 && mask.g > 0.05) {
				float grid_a = abs(sin((UV.x * 1.0 + UV.y * 1.39) * 58.0));
				float grid_b = abs(sin((UV.x * 1.0 - UV.y * 1.39) * 58.0));
				float lattice = smoothstep(0.65, 0.98, max(grid_a, grid_b));
				vec3 prism = spectral_rainbow(holo_phase + UV.x * 1.4 - UV.y * 1.1);
				float angle_band = pow(ndh, 6.0) * (0.40 + 0.60 * lattice);
				holo_spec = prism * mask.g * angle_band * 0.68;
			} else if (finish_mode == 2 && (mask.r > 0.05 || mask.b > 0.05)) {
				float sparkle_cell = hash21(floor(UV * vec2(85.0, 118.0)));
				float sparkle = step(0.88, sparkle_cell) * (0.5 + 0.5 * sin(holo_phase * 7.0 + sparkle_cell * 25.0));
				vec3 prism = spectral_rainbow(holo_phase * 1.15 + UV.x * 1.8 + UV.y * 0.9);
				float foil_strength = mask.r * pow(ndh, 5.5) * (0.45 + 0.75 * sparkle) + mask.b * pow(ndh, 14.0) * 0.14;
				holo_spec = prism * foil_strength * 0.80;
			} else if (finish_mode == 3 && (mask.r > 0.05 || mask.b > 0.05)) {
				float silk = 0.5 + 0.5 * sin((UV.x * 18.0 + UV.y * 24.0) + holo_phase * 3.0);
				float glitter = step(0.91, hash21(floor(UV * vec2(120.0, 166.0))));
				vec3 prism = spectral_rainbow(holo_phase * 1.25 + (UV.x + UV.y) * 0.95);
				float strength = mask.r * pow(ndh, 5.0) * (0.40 + 0.40 * silk + 0.65 * glitter) + mask.b * pow(ndh, 12.0) * 0.24;
				holo_spec = prism * strength * 0.85;
			} else if (finish_mode == 4) {
				float area = max(mask.r, mask.b * 0.85);
				vec2 p = (UV - vec2(0.5, 0.40)) * vec2(1.0, 1.39);
				float etch_ridges = 0.5 + 0.5 * sin(length(p) * 170.0 + p.x * 26.0 - p.y * 18.0);
				vec3 gold_tint = mix(vec3(1.0, 0.80, 0.28), spectral_rainbow(holo_phase * 1.3 + length(p) * 2.2), 0.42);
				float gold_glint = pow(ndh, 5.5) * (0.45 + 0.65 * etch_ridges);
				holo_spec = gold_tint * area * gold_glint * 0.95;
			}

			// Compresión HDR suave para preservar saturación arcoíris y evitar blanco nuclear bajo Tasación Intensa
			vec3 holo_contrib = holo_spec * radiance * ndl;
			SPECULAR_LIGHT += holo_contrib / (vec3(1.0) + holo_contrib * 0.45);
		}

		// Micro-rayones superficiales: casi invisibles de frente, destellan fuerte en el ángulo de la lámpara
		for (int i = 0; i < 4; i++) {
			if (i >= scratch_count) break;
			vec2 perp_dir = vec2(0.0, 1.0);
			float g = eval_scratch_groove(UV, scratch_data[i], perp_dir);
			float sev = get_vec4_comp(scratch_severities, i);
			if (g > 0.001 && sev > 0.001) {
				vec3 groove_n_dir = normalize(t_vs * perp_dir.x + b_vs * perp_dir.y);
				float aniso = abs(dot(h, groove_n_dir));
				float glint = pow(ndh, 14.0) * (0.35 + 0.65 * aniso);
				SPECULAR_LIGHT += vec3(1.0, 0.98, 0.94) * g * sev * glint * 3.2 * radiance * ndl;
			}
		}
	}
}
