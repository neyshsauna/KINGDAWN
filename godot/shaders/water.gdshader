// Wasser im Sea-of-Thieves-Stil: türkis im Flachen, tiefes Petrol in der Tiefe, Lichtbrechung (Grund sichtbar),
// sanfte Wellen, Himmel spiegelt sich (Fresnel über Specular), leuchtende Wellenkämme, gezeichnete Schaumlinien am Ufer.
shader_type spatial;
render_mode cull_disabled, depth_draw_always;
global uniform float season_snow;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D wave_noise : repeat_enable;
uniform vec3 shallow : source_color = vec3(0.22, 0.66, 0.62);
uniform vec3 deep : source_color = vec3(0.03, 0.24, 0.33);
uniform float day = 1.0;
uniform float ice_r = 147.0;   // nur Seen im Inneren frieren, das Meer am Weltrand nicht
varying vec3 wp;
varying float crest;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(wp.x * 0.32 + TIME * 1.1) * 0.5 + sin(wp.z * 0.45 - TIME * 0.85 + wp.x * 0.1) * 0.35 + sin((wp.x + wp.z) * 0.9 + TIME * 1.9) * 0.15;
	w *= 1.0 - smoothstep(0.5, 1.0, season_snow) * (1.0 - smoothstep(ice_r - 6.0, ice_r, length(wp.xz)));   // gefroren: keine Wellen
	VERTEX.y += w * 0.06;
	crest = w * 0.5 + 0.5;
}
float thick_at(vec2 suv, vec3 vtx, float d, mat4 ip){
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float nz = d * 2.0 - 1.0;
#else
	float nz = d;
#endif
	vec4 up = ip * vec4(suv * 2.0 - 1.0, nz, 1.0); up.xyz /= up.w;
	return vtx.z - up.z;
}
vec2 hash2(vec2 p){ p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }
float crack(vec2 p){   // Abstand zur nächsten Zellkante (F2-F1) → feine Risslinien im Eis
	vec2 i = floor(p), f = fract(p); float d1 = 8.0, d2 = 8.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++){
		vec2 g = vec2(float(x), float(y)); vec2 r = g + hash2(i + g) - f; float d = dot(r, r);
		if (d < d1){ d2 = d1; d1 = d; } else if (d < d2) d2 = d;
	}
	return sqrt(d2) - sqrt(d1);
}
void fragment(){
	vec2 a = wp.xz * 0.05 + vec2(TIME * 0.012, TIME * 0.008), b = wp.xz * 0.11 - vec2(TIME * 0.01, -TIME * 0.016);
	vec3 n1 = texture(wave_noise, a).rgb, n2 = texture(wave_noise, b).rgb;
	vec3 nm = normalize(mix(vec3(0.5, 0.5, 1.0), (n1 + n2) * 0.5, 0.6));
	NORMAL_MAP = nm;
	float d = texture(depth_tex, SCREEN_UV).r;
	float th = thick_at(SCREEN_UV, VERTEX, d, INV_PROJECTION_MATRIX);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	if (d <= 0.0) th = 20.0;
#else
	if (d >= 0.99999) th = 20.0;
#endif
	th = max(th, 0.0);
	// Lichtbrechung: Grund leicht verzerrt, nur wenn der verschobene Punkt hinter dem Wasser liegt
	vec2 off = (nm.xy - 0.5) * 0.04 * clamp(th, 0.0, 1.0);
	vec2 ruv = SCREEN_UV + off;
	if (thick_at(ruv, VERTEX, texture(depth_tex, ruv).r, INV_PROJECTION_MATRIX) < 0.0) ruv = SCREEN_UV;
	vec3 bottom = texture(screen_tex, ruv).rgb;
	float tr = exp(-th * 0.45);                        // Durchsicht
	vec3 body = mix(shallow, deep, 1.0 - exp(-th * 0.16));
	// Schaum: fester Saum + wandernde, gezeichnete Linien
	float fz = clamp(1.0 - th / 1.6, 0.0, 1.0);
	float bands = sin(th * 8.0 - TIME * 1.4 + n1.r * 5.0) * 0.5 + 0.5;
	float foam = step(0.62, bands * fz + n2.g * 0.35 * fz) + step(th + (n1.g - 0.5) * 0.08, 0.07);
	foam = clamp(foam, 0.0, 1.0) * smoothstep(0.0, 0.02, th + 0.02);
	ALBEDO = mix(body * (1.0 - tr) * 0.55, vec3(0.80, 0.86, 0.9), foam * 0.85);
	EMISSION = (bottom * mix(vec3(1.0), shallow * 1.25, 0.55) * tr + body * (1.0 - tr) * 0.32 + shallow * 0.14 * crest) * (1.0 - foam);
	EMISSION *= mix(0.06, 1.0, day);
	ALBEDO *= mix(0.35, 1.0, day);
	ROUGHNESS = mix(0.07, 0.6, foam); SPECULAR = mix(0.35, 0.1, foam);
	// Winter: zugefrorene Seen – klares Eis (flach türkis, tief dunkelblau, Grund schimmert durch), Risse in zwei Größen,
	// eingeschlossene Luftblasen, Reif- und Schneeflecken (am Ufer mehr), glatt und glänzend, auf Reif matt
	float ice = smoothstep(0.5, 1.0, season_snow) * (1.0 - smoothstep(ice_r - 6.0, ice_r, length(wp.xz)));
	if (ice > 0.001){
		vec2 p = wp.xz;
		vec2 pw = p + (texture(wave_noise, p * 0.02).rg - 0.5) * 6.0;   // Zellen verzerren: Risse krumm statt Wabenmuster
		float lines = (1.0 - smoothstep(0.0, 0.022, crack(pw * 0.15))) * 0.85 + (1.0 - smoothstep(0.0, 0.014, crack(pw * 0.55 + 7.3))) * 0.35;
		lines *= smoothstep(0.15, 0.55, texture(wave_noise, p * 0.025).g);   // Risse nur stellenweise
		float frost = smoothstep(0.6, 0.85, texture(wave_noise, p * 0.017 + 0.3).r * 0.75 + fz * 0.55 + texture(wave_noise, p * 0.09).b * 0.2);
		float tdeep = 1.0 - exp(-th * 0.32);
		vec3 icec = mix(vec3(0.56, 0.72, 0.76), vec3(0.14, 0.29, 0.4), tdeep);
		icec = mix(icec, bottom * vec3(0.7, 0.88, 0.95), exp(-th * 0.8) * 0.5);
		vec2 bc = floor(p * 2.4); vec2 bo = hash2(bc + 5.0);
		float bub = step(0.8, bo.x) * (1.0 - smoothstep(0.025, 0.06, length(fract(p * 2.4) - 0.2 - bo * 0.6)));
		vec3 col = mix(icec, vec3(0.82, 0.89, 0.94), clamp(lines, 0.0, 1.0) * 0.8);
		col = mix(col, vec3(0.8, 0.86, 0.92), bub * 0.55);
		col = mix(col, vec3(0.86, 0.89, 0.94) * (0.94 + 0.08 * n2.r), frost * 0.75);
		ALBEDO = mix(ALBEDO, col * mix(0.35, 1.0, day), ice);
		EMISSION *= 1.0 - ice;
		ROUGHNESS = mix(ROUGHNESS, mix(0.05, 0.75, max(frost, lines * 0.5)), ice);
		SPECULAR = mix(SPECULAR, 0.5, ice);
		NORMAL_MAP = mix(nm, normalize(vec3(0.5, 0.5, 1.0) + (n1 - 0.5) * 0.15 * frost), ice);
	}
}
