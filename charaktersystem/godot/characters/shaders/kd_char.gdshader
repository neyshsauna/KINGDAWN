// KINGDAWN – Charakter-Shader (Low-Poly, ein Material für die ganze Figur)
// Jede Fläche trägt in der Vertex-Farbe (R) ihre Paletten-Nummer 0–15 (gesetzt vom Blender-Exporter).
// Die Farben kommen je Figur aus „pal“ → beliebig viele Varianten ohne neue Texturen, 1 Draw-Call je Figur.
// Läuft in Forward+, Mobile und Compatibility (Web/ältere Handys).
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// 0 SKIN, 1 HAIR, 2 EYES, 3 CLOTH_A, 4 CLOTH_B, 5 LEATHER, 6 METAL, 7 METAL_DARK,
// 8 TRIM, 9 HERALD_A, 10 HERALD_B, 11 WOOD, 12 BONE, 13 ACCENT, 14 GLOW, 15 DARK
uniform vec4 pal[16] : source_color;
uniform float wear : hint_range(0.0, 1.0) = 0.0;          // Abnutzung (Banditen, Skelette): Flecken, Rost, ausgeblichen
uniform vec4 wear_tint : source_color = vec4(0.45, 0.36, 0.26, 1.0);
uniform float glow_strength : hint_range(0.0, 8.0) = 2.5;  // Platz 14 leuchtet (Schamanen-Amulett, Skelett-Augen)
uniform float flash : hint_range(0.0, 1.0) = 0.0;         // Treffer-Blitz
uniform float rim : hint_range(0.0, 1.0) = 0.25;          // leichter Randschein trennt die Figur vom Hintergrund

varying flat float v_id;
varying vec3 v_obj;

varying flat vec3 v_nrm;
uniform float facet_var : hint_range(0.0, 0.3) = 0.12;    // handgemalter Look: jede Fläche minimal anders hell
uniform float height_grad : hint_range(0.0, 0.4) = 0.2;   // unten etwas dunkler (wie im Konzeptbild)

void vertex() {
	v_id = floor(COLOR.r * 16.0);
	v_obj = VERTEX;
	v_nrm = NORMAL;
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// weiches Rauschen (statt harter Würfel-Flecken, die auf Low-Poly wie Pixel wirken)
float vnoise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	int i = clamp(int(v_id), 0, 15);
	vec3 c = pal[i].rgb;
	// Metall glänzt etwas, Stoff/Haut matt
	bool metal = (i == 6 || i == 7);
	METALLIC = metal ? 0.55 : 0.0;
	ROUGHNESS = metal ? 0.45 : 0.9;
	if (wear > 0.0 && i != 2 && i != 14) {
		// grobe Flecken in Objekt-Koordinaten (bleiben am Körper, wandern nicht mit der Welt)
		float n = vnoise(v_obj * 5.0) * 0.65 + vnoise(v_obj * 13.0) * 0.35;
		float w = smoothstep(1.0 - wear, 1.0 - wear * 0.5, n);
		vec3 faded = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), wear * 0.55);   // ausgeblichen
		c = mix(faded, faded * wear_tint.rgb * 1.6, w * (metal ? 0.9 : 0.6));    // Rost / Schmutz
		ROUGHNESS = mix(ROUGHNESS, 1.0, wear);
	}
	if (i != 2 && i != 14) {
		c *= 1.0 - facet_var * 0.5 + facet_var * hash3(floor(v_obj * 18.0) + v_nrm * 7.3);
		c *= mix(1.0 - height_grad, 1.0 + height_grad * 0.2, smoothstep(0.0, 1.7, v_obj.y));
	}
	ALBEDO = mix(c, vec3(1.0), flash);
	if (i == 14) {
		EMISSION = c * glow_strength;
	}
	RIM = rim;
	RIM_TINT = 0.5;
}
