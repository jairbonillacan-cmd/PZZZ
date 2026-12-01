shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform vec3 acrylic_tint : source_color = vec3(0.95, 0.985, 1.0);
uniform vec3 edge_tint : source_color = vec3(0.76, 0.87, 0.96);
uniform float base_alpha : hint_range(0.0, 0.35) = 0.018;
uniform float fresnel_alpha : hint_range(0.0, 0.95) = 0.40;
uniform float fresnel_power : hint_range(1.0, 6.0) = 2.8;
uniform float edge_alpha : hint_range(0.0, 0.95) = 0.36;
uniform float roughness_val : hint_range(0.01, 0.45) = 0.03;
uniform float specular_strength : hint_range(0.0, 2.0) = 0.85;
uniform float weld_seam_strength : hint_range(0.0, 1.0) = 0.72;
uniform float weld_seam_width : hint_range(0.01, 0.25) = 0.08;
uniform vec2 slab_half_size = vec2(0.047, 0.074);
uniform float rim_band_width : hint_range(0.001, 0.016) = 0.0052;
uniform float frost_rim : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;
varying vec3 v_local_normal;
varying float v_seam_factor;
varying float v_side_factor;

const float INV_PI = 0.318309886;

void vertex() {
	v_local_pos = VERTEX;
	v_local_normal = normalize(NORMAL);
}

void fragment() {
	vec3 n_vs = normalize(NORMAL);
	vec3 v_vs = normalize(VIEW);
	float ndv = clamp(dot(n_vs, v_vs), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, fresnel_power);

	float abs_nz = abs(v_local_normal.z);
	float side_factor = smoothstep(0.95, 0.22, abs_nz);
	float pure_side = smoothstep(0.32, 0.12, abs_nz);

	// Soldadura ultrasónica (sonic weld seam) recorriendo la línea central del canto lateral
	float seam_dist = abs(UV.y - 0.5);
	float micro_knurl = 0.74 + 0.26 * sin(UV.x * 280.0);
	float side_seam = pure_side * smoothstep(weld_seam_width, weld_seam_width * 0.18, seam_dist) * weld_seam_strength * micro_knurl;

	// Refracción interna sutil de la soldadura perimetral visible de frente cerca del borde
	vec2 d_edge = slab_half_size - abs(v_local_pos.xy);
	float min_edge_d = max(min(d_edge.x, d_edge.y), 0.0);
	float flat_mask = 1.0 - side_factor;
	float front_weld_line = flat_mask * smoothstep(0.0010, 0.00018, abs(min_edge_d - 0.0031)) * weld_seam_strength * 0.36;
	float rim_zone = flat_mask * smoothstep(rim_band_width, 0.0004, min_edge_d);

	float seam_total = clamp(side_seam + front_weld_line, 0.0, 1.0);
	v_seam_factor = seam_total;
	v_side_factor = clamp(side_factor + rim_zone * 0.45, 0.0, 1.0);

	vec3 col = mix(acrylic_tint, edge_tint, clamp(side_factor * 0.85 + fresnel * 0.55 + rim_zone * 0.45, 0.0, 1.0));
	col = mix(col, vec3(0.90, 0.95, 1.0), clamp(seam_total * 0.70 + frost_rim * rim_zone * 0.35, 0.0, 1.0));

	// Ventana central ultra limpia (sin velo blanquecino); bordes, biseles y Fresnel muestran grosor óptico real
	float center_fresnel = fresnel * fresnel_alpha * mix(0.32, 1.0, v_side_factor);
	float alpha = base_alpha
		+ center_fresnel
		+ side_factor * edge_alpha
		+ rim_zone * (0.06 + frost_rim * 0.14)
		+ side_seam * 0.36
		+ front_weld_line * 0.20;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.008, 0.84);
	ROUGHNESS = clamp(roughness_val + seam_total * 0.36 + frost_rim * rim_zone * 0.22, 0.015, 0.65);
	METALLIC = 0.02;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	if (ndl > 0.0001) {
		vec3 h = normalize(VIEW + LIGHT);
		float ndh = max(dot(NORMAL, h), 0.0);
		float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);

		// Conservación PBR en Godot 4 Forward+ (LIGHT_COLOR incluye factor PI)
		vec3 radiance = LIGHT_COLOR * INV_PI * ATTENUATION;

		// Difuso casi nulo en la cara óptica plana (PMMA transparente); visible en biseles, cantos y soldadura
		float diff_gain = mix(0.04, 0.56, clamp(v_side_factor + v_seam_factor * 0.85, 0.0, 1.0));
		vec3 diff_raw = ALBEDO * radiance * ndl * diff_gain;
		DIFFUSE_LIGHT += diff_raw / (vec3(1.0) + diff_raw * 0.75);

		// Reflejo especular clearcoat con Fresnel de PMMA (F0 = 0.04):
		// En la ventana plana se mantiene nítido y acotado para nunca blanquear la carta ni la etiqueta interior.
		float f_schlick = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
		float coat_pow = mix(240.0, 56.0, ROUGHNESS);
		float flat_lobe = pow(ndh, coat_pow) * (0.04 + 0.42 * f_schlick);
		float edge_lobe = (pow(ndh, 96.0) * 0.48 + pow(ndh, 24.0) * 0.14) * clamp(v_side_factor + v_seam_factor * 0.6, 0.0, 1.0);

		vec3 spec_tint = mix(vec3(0.98, 0.99, 1.0), edge_tint, v_side_factor * 0.45);
		vec3 spec_flat = spec_tint * flat_lobe * specular_strength * radiance * ndl;
		vec3 spec_edge = spec_tint * edge_lobe * specular_strength * radiance * ndl;

		// Compresión HDR diferenciada: tope muy limpio en cara plana (<= 0.34), brillo vítreo en cantos y biseles
		SPECULAR_LIGHT += spec_flat / (vec3(1.0) + spec_flat * 2.85);
		SPECULAR_LIGHT += spec_edge / (vec3(1.0) + spec_edge * 1.10);
	}
}
