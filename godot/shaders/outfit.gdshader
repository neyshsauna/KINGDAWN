shader_type spatial;
render_mode cull_disabled;
// Outfit-Material mit Umfärben: Stoffbereiche der Quaternius-Texturen werden nach Farbton erkannt
// und neu eingefärbt. Ein Outfit-Textursatz → beliebig viele Farbvarianten, ohne Extra-Speicher.
//   Slot A: kräftige Grüntöne (Waldläufer-Stoff)
//   Slot B: helle, ungesättigte Töne (Hemd / Leinen)
//   Slot C: dunkle Stoffe (Weste, Hose)
// Alpha der Slot-Farbe = Stärke (0 = Original lassen). Farben in sRGB angeben.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic;
uniform vec4 col_a : source_color = vec4(0.0);
uniform vec4 col_b : source_color = vec4(0.0);
uniform vec4 col_c : source_color = vec4(0.0);
uniform vec4 leather_tint : source_color = vec4(1.0, 1.0, 1.0, 0.0);

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

float lum(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }

void fragment() {
	vec3 src = texture(albedo_tex, UV).rgb;              // linear
	vec3 s = pow(src, vec3(1.0 / 2.2));                   // sRGB für die Erkennung
	vec3 hsv = rgb2hsv(s);
	float l = lum(s);
	// Masken (weich, damit Übergänge an Nähten sauber bleiben)
	float m_a = smoothstep(0.15, 0.20, hsv.x) * (1.0 - smoothstep(0.45, 0.50, hsv.x)) * smoothstep(0.18, 0.30, hsv.y);
	// Haut ausnehmen: warme Orange-Töne (Farbton 0,0–0,11) mit merklicher Sättigung
	float skin = (1.0 - smoothstep(0.08, 0.12, hsv.x)) * smoothstep(0.21, 0.28, hsv.y);
	float m_b = (1.0 - smoothstep(0.17, 0.23, hsv.y)) * smoothstep(0.52, 0.64, hsv.z) * (1.0 - skin);
	float m_c = (1.0 - smoothstep(0.17, 0.27, hsv.z)) * (1.0 - m_a);
	float m_l = smoothstep(0.30, 0.45, hsv.y) * (1.0 - m_a) * smoothstep(0.2, 0.3, hsv.z);   // Leder (warm, gesättigt)
	vec3 o = s;
	// Helligkeit relativ zur typischen Helligkeit des Bereichs → Falten und Schattierung bleiben
	o = mix(o, col_a.rgb * clamp(l / 0.30, 0.2, 1.8), m_a * col_a.a);
	o = mix(o, col_b.rgb * clamp(l / 0.72, 0.3, 1.3), m_b * col_b.a * (1.0 - m_a));
	o = mix(o, col_c.rgb * clamp(l / 0.14, 0.3, 1.8), m_c * col_c.a);
	o = mix(o, o * leather_tint.rgb * 1.4, m_l * leather_tint.a);
	ALBEDO = pow(clamp(o, 0.0, 1.0), vec3(2.2));
	vec4 orm = texture(orm_tex, UV);
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	AO = orm.r;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
}
