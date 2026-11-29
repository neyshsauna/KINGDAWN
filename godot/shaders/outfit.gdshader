shader_type spatial;
render_mode cull_disabled;
// Outfit-Material mit Material-Maske (R Stoff 1 · G Stoff 2 · B Leder · A Metall; Rest = Haut/Original).
// Jeder Bereich: eigene Farbe (Umfärben, Schattierung bleibt erhalten), eigene Oberfläche (Detail-Normalen),
// eigenes Glanzverhalten. Dazu Schmutz in Vertiefungen (aus der Umgebungsverdeckung der Textur).

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_tex : hint_default_black, filter_linear_mipmap;
uniform sampler2D d_stoff : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D d_leder : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D d_metall : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D d_metall_rau : hint_default_white, filter_linear_mipmap, repeat_enable;

// Zielfarben (sRGB); Alpha = Stärke des Umfärbens (0 = Originalfarbe)
uniform vec4 stoff1 : source_color = vec4(0.0);
uniform vec4 stoff2 : source_color = vec4(0.0);
uniform vec4 leder : source_color = vec4(0.0);
uniform vec4 metall : source_color = vec4(0.0);
// typische Helligkeit der Bereiche in der Originaltextur (aus mask_stats.json)
uniform vec4 ref_lum = vec4(0.5, 0.1, 0.22, 0.6);
uniform float detail_scale = 1.0;
uniform float dirt = 0.6;           // Schmutz in Vertiefungen (0–1)
uniform float wear = 0.5;           // Abnutzung: hellere Kanten an Leder/Metall
// Zustand nach Fortschrittsstufe (0 Gestrandet … 4 Königreich), von character.gd gesetzt
uniform float grime = 0.0;          // Verschmutzung/Ausbleichen: entsättigt + erdiger Schleier
uniform float polish = 0.0;         // −1 rostig/stumpf … +1 poliert (Metall), Stoff: samtiger Glanz bei > 0
uniform float richness = 0.0;       // Farbsättigung für teure Stoffe (0 normal, 1 sehr satt)

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

vec3 recolor(vec3 src_srgb, vec4 target, float ref) {
	float l = lum(src_srgb) / max(ref, 0.02);
	vec3 t = target.rgb * clamp(l, 0.25, 1.9);
	return mix(src_srgb, t, target.a);
}

// Detail-Normale auf die Grund-Normale legen (Tangentenraum, 0..1 kodiert)
vec3 blend_n(vec3 base, vec3 det, float k) {
	vec3 b = base * 2.0 - 1.0; vec3 d = det * 2.0 - 1.0;
	d.xy *= k;
	vec3 n = normalize(vec3(b.xy + d.xy, b.z));
	return n * 0.5 + 0.5;
}

void fragment() {
	vec4 m = texture(mask_tex, UV);
	float s1 = m.r, s2 = m.g, le = m.b, me = m.a;
	float tot = s1 + s2 + le + me;
	if (tot > 1.0) { s1 /= tot; s2 /= tot; le /= tot; me /= tot; tot = 1.0; }
	float skin = 1.0 - tot;
	vec3 src = pow(texture(albedo_tex, UV).rgb, vec3(1.0 / 2.2));
	vec4 orm = texture(orm_tex, UV);

	vec3 c = src * skin;
	c += recolor(src, stoff1, ref_lum.x) * s1;
	c += recolor(src, stoff2, ref_lum.y) * s2;
	c += recolor(src, leder, ref_lum.z) * le;
	c += recolor(src, metall, ref_lum.w) * me;

	vec2 uv = UV * detail_scale;
	vec3 ns = texture(d_stoff, uv * 64.0).rgb;
	vec3 nl = texture(d_leder, uv * 18.0).rgb;
	vec3 nm = texture(d_metall, uv * 9.0).rgb;
	float mr = texture(d_metall_rau, uv * 9.0).r;
	vec3 n0 = texture(normal_tex, UV).rgb;
	vec3 n = n0;
	n = mix(n, blend_n(n0, ns, 0.28), s1 + s2);
	n = mix(n, blend_n(n0, nl, 0.42), le);
	n = mix(n, blend_n(n0, nm, 0.35), me);
	NORMAL_MAP = n;

	float ao = orm.r;
	float cavity = smoothstep(0.95, 0.55, ao);
	c *= mix(1.0, 0.72, cavity * dirt);
	float edge = smoothstep(0.55, 0.9, lum(src) / max(lum(src) + 0.15, 0.01));
	c = mix(c, c * 1.18 + 0.03, edge * wear * (le + me * 0.6));

	// Zustand: Schmutz/Ausbleichen (frühe Stufen) bzw. satte Farben (späte Stufen)
	float L = lum(c);
	vec3 faded = mix(c, vec3(L), 0.55) * vec3(1.0, 0.94, 0.84);
	c = mix(c, faded * 0.9, grime * (1.0 - skin));
	c = mix(vec3(lum(c)), c, 1.0 + richness * 0.35 * (s1 + s2));
	// Rost in Vertiefungen bei stumpfem Metall
	c = mix(c, vec3(0.36, 0.2, 0.1) * (0.6 + 0.4 * L), me * max(-polish, 0.0) * (0.35 + cavity * 0.65));
	ALBEDO = pow(clamp(c, 0.0, 1.0), vec3(2.2));
	float r_stoff = 0.96;
	float r_leder = mix(0.62, 0.8, cavity) - edge * 0.12 * wear;
	float r_metall = clamp(0.34 - polish * 0.2 + (mr - 0.5) * 0.45 * (1.0 - max(polish, 0.0) * 0.6) + cavity * 0.3, 0.1, 0.95);
	ROUGHNESS = orm.g * skin + r_stoff * (s1 + s2) + r_leder * le + r_metall * me;
	METALLIC = 0.9 * me * (1.0 - max(-polish, 0.0) * 0.5);
	SPECULAR = 0.5 * skin + 0.25 * (s1 + s2) + 0.45 * le + 0.5 * me;
	AO = ao;
	RIM = (0.2 + max(polish, 0.0) * 0.35) * (s1 + s2);
	RIM_TINT = 0.6;
}
