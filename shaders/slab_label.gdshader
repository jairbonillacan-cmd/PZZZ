shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D foil_mask_tex : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;

// 0 = PCA (papel mate + sello holográfico lighthouse en R)
// 1 = VGS (placa metálica cepillada horizontal / Black Label obsidiana + oro en G, terciopelo mate en B)
// 2 = CGA (bicolor negro/blanco con borde plateado o Pristine 10 negro/oro metálico en G, sello holo en R)
// 3 = LGA (grabado láser blanco esmerilado sobre acrílico transparente + micro-sombra con paralaje)
uniform int label_mode = 0;
uniform float brushed_strength : hint_range(0.0, 1.0) = 0.0;
uniform float holo_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float metal_intensity : hint_range(0.0, 2.0) = 1.0;
uniform float laser_parallax : hint_range(0.0, 0.03) = 0.0085;
uniform float base_roughness : hint_range(0.05, 0.95) = 0.50;

varying vec3 v_tangent_vs;
varying vec3 v_binormal_vs;
varying float v_lga_etch;
varying float v_lga_shadow;
varying vec3 v_foil_mask;

const float INV_PI = 0.318309886;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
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
	vec3 a = vec3(0.50, 0.50, 0.52);
	vec3 b = vec3(0.48, 0.48, 0.46);
	vec3 c = vec3(1.0, 1.0, 1.0);
	vec3 d = vec3(0.00, 0.33, 0.67);
	return a + b * cos(6.28318 * (c * t + d));
}

void vertex() {
	v_tangent_vs = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
	v_binormal_vs = normalize((MODELVIEW_MATRIX * vec4(BINORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	vec3 t_vs = normalize(v_tangent_vs);
	vec3 b_vs = normalize(v_binormal_vs);

	if (label_mode == 3) {
		// LGA (estilo TAG): grabado láser blanco esmerilado con borde refractivo oscuro y micro-sombra de paralaje
		vec3 v_vs = normalize(VIEW);
		vec2 parallax_offset = vec2(dot(v_vs, t_vs), -dot(v_vs, b_vs)) * laser_parallax;
		vec2 shadow_uv = clamp(UV + parallax_offset + vec2(0.0018, 0.0046), vec2(0.001), vec2(0.999));
		float shadow_alpha = texture(albedo_tex, shadow_uv).a;

		// Borde refractivo interno del surco láser (4 muestras cruzadas) para máxima legibilidad sobre cualquier fondo
		float r_l = texture(albedo_tex, clamp(UV + vec2(-0.0016, 0.0), vec2(0.001), vec2(0.999))).a;
		float r_r = texture(albedo_tex, clamp(UV + vec2(0.0016, 0.0), vec2(0.001), vec2(0.999))).a;
		float r_u = texture(albedo_tex, clamp(UV + vec2(0.0, -0.0048), vec2(0.001), vec2(0.999))).a;
		float r_d = texture(albedo_tex, clamp(UV + vec2(0.0, 0.0048), vec2(0.001), vec2(0.999))).a;
		float rim_alpha = max(max(r_l, r_r), max(r_u, r_d));

		float etch = tex.a;
		float rim_or_shadow = max(rim_alpha * 0.46, shadow_alpha * 0.56) * (1.0 - etch);
		float out_alpha = clamp(etch + rim_or_shadow, 0.0, 1.0);

		if (out_alpha < 0.025) {
			discard;
		}

		float frost_grain = value_noise(UV * vec2(840.0, 250.0));
		vec3 etch_col = mix(tex.rgb, vec3(0.98, 0.995, 1.0), 0.18) * (0.93 + 0.14 * frost_grain);
		vec3 shadow_col = vec3(0.04, 0.08, 0.14);
		float etch_mix = clamp(etch / max(out_alpha, 0.001), 0.0, 1.0);

		ALBEDO = mix(shadow_col, etch_col, etch_mix);
		ALPHA = out_alpha;
		ROUGHNESS = mix(0.72, 0.28 + frost_grain * 0.12, etch_mix);
		METALLIC = 0.04 * etch_mix;

		// Micro-relieve granulado del grabado láser sobre el acrílico
		float bump_g = (frost_grain - 0.5) * 0.15 * etch_mix;
		NORMAL = normalize(NORMAL + t_vs * bump_g + b_vs * bump_g * 0.65);

		v_lga_etch = etch_mix;
		v_lga_shadow = 1.0 - etch_mix;
		v_foil_mask = vec3(0.0);
	} else {
		vec4 mask = texture(foil_mask_tex, UV);
		v_foil_mask = mask.rgb;
		float holo_m = mask.r;
		float metal_m = mask.g;
		float matte_m = mask.b;

		vec3 col = tex.rgb;
		float rough = base_roughness;
		float metal = 0.02;

		// Textura fina de aluminio/oro cepillado horizontal para VGS y acentos metálicos
		if (metal_m > 0.03) {
			float brush_coarse = value_noise(vec2(UV.x * 24.0, UV.y * 360.0));
			float brush_fine = value_noise(vec2(UV.x * 92.0, UV.y * 840.0));
			float brush = brush_coarse * 0.60 + brush_fine * 0.40;
			float b_eff = mix(0.35, 1.0, brushed_strength) * metal_m;

			col *= mix(1.0, 0.84 + 0.30 * brush, b_eff);
			float groove_slope = (brush - 0.5) * 0.22 * b_eff;
			NORMAL = normalize(NORMAL + b_vs * groove_slope);

			rough = mix(rough, 0.22 + (1.0 - brush) * 0.10, metal_m);
			metal = mix(metal, 0.86, metal_m);
		}

		// Sello de seguridad holográfico (lighthouse foil)
		if (holo_m > 0.03) {
			rough = mix(rough, 0.16, holo_m);
			metal = mix(metal, 0.88, holo_m);
		}

		// Obsidiana mate aterciopelada (VGS Black Label / CGA Pristine)
		if (matte_m > 0.03) {
			rough = mix(rough, 0.82, matte_m * (1.0 - metal_m));
			metal *= (1.0 - matte_m * (1.0 - metal_m) * 0.92);
		}

		ALBEDO = col;
		ALPHA = tex.a;
		ROUGHNESS = clamp(rough, 0.10, 0.92);
		METALLIC = clamp(metal, 0.0, 0.95);
		v_lga_etch = 0.0;
		v_lga_shadow = 0.0;
	}
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	if (ndl > 0.0001) {
		vec3 h = normalize(VIEW + LIGHT);
		float ndh = max(dot(NORMAL, h), 0.0);
		vec3 t_vs = normalize(v_tangent_vs);
		vec3 b_vs = normalize(v_binormal_vs);

		// Conservación PBR en Godot 4 Forward+ (LIGHT_COLOR incluye factor PI)
		vec3 radiance = LIGHT_COLOR * INV_PI * ATTENUATION;

		if (label_mode == 3) {
			// Grabado láser LGA: difuso limpio + destello esmerilado dirigido bajo la lámpara
			vec3 diff_raw = ALBEDO * radiance * ndl * mix(0.28, 0.82, v_lga_etch);
			DIFFUSE_LIGHT += diff_raw / (vec3(1.0) + diff_raw * 0.55);

			float frost_spec = (pow(ndh, 24.0) * 0.34 + pow(ndh, 96.0) * 0.42) * v_lga_etch;
			vec3 spec_raw = vec3(0.92, 0.97, 1.0) * frost_spec * radiance * ndl;
			SPECULAR_LIGHT += spec_raw / (vec3(1.0) + spec_raw * 0.85);
		} else {
			float holo_m = v_foil_mask.r;
			float metal_m = v_foil_mask.g;
			float matte_m = v_foil_mask.b;

			// Difuso con atenuación física real en metal/foil y compresión HDR para preservar contraste bajo lámpara 5.2
			float metal_att = clamp(1.0 - metal_m * 0.72 - holo_m * 0.68, 0.16, 1.0);
			vec3 diff_raw = ALBEDO * metal_att * radiance * (ndl * 0.72);
			DIFFUSE_LIGHT += diff_raw / (vec3(1.0) + diff_raw * 0.58);

			// Especular satinado base del papel / tinta
			float base_spec_pow = mix(72.0, 14.0, ROUGHNESS);
			float base_spec = pow(ndh, base_spec_pow) * mix(0.08, 0.012, ROUGHNESS) * (1.0 - matte_m * 0.78) * (1.0 - metal_m);
			vec3 paper_spec = vec3(base_spec) * radiance * ndl;
			SPECULAR_LIGHT += paper_spec / (vec3(1.0) + paper_spec * 1.4);

			// Reflejo metálico anisotrópico cepillado horizontal (VGS Silver/Gold/Black Label, CGA Pristine/Silver)
			if (metal_m > 0.03) {
				float h_dot_t = dot(h, t_vs);
				float aniso_sheen = exp(-h_dot_t * h_dot_t * mix(12.0, 30.0, brushed_strength));
				float sharp_glint = pow(ndh, 42.0) * 0.38;
				float band_glint = pow(ndh, 7.5) * (0.28 + 0.72 * aniso_sheen);
				// Tinte metálico saturado sin lavado a blanco para que el oro y plata cepillados luzcan reales
				vec3 metal_tint = ALBEDO * 1.08;
				vec3 metal_contrib = metal_tint * metal_m * (band_glint * 0.62 + sharp_glint) * metal_intensity * radiance * ndl;
				SPECULAR_LIGHT += metal_contrib / (vec3(1.0) + metal_contrib * 1.25);
			}

			// Sello holográfico de seguridad reactivo a la luz (PCA lighthouse foil / CGA seal)
			if (holo_m > 0.03) {
				float tilt_x = dot(h, t_vs);
				float tilt_y = dot(h, b_vs);
				float phase = tilt_x * 3.6 + tilt_y * 2.2;
				float micro_grating = 0.45 + 0.55 * sin((UV.x * 280.0 + UV.y * 56.0) + phase * 6.0);
				vec3 prism = spectral_rainbow(phase * 1.30 + UV.x * 16.0 - UV.y * 5.0);
				vec3 silver_prism = mix(vec3(0.48, 0.54, 0.62), prism, 0.80);
				float holo_lobe = pow(ndh, 4.5) * (0.36 + 0.64 * micro_grating) + pow(ndh, 30.0) * 0.25;
				vec3 holo_contrib = silver_prism * holo_m * holo_lobe * 0.88 * holo_intensity * radiance * ndl;
				SPECULAR_LIGHT += holo_contrib / (vec3(1.0) + holo_contrib * 1.20);
			}
		}
	}
}
