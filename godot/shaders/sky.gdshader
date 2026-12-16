// Himmel im Sea-of-Thieves-Stil: kräftiges Blau, warmer Horizont, große bauschige Haufenwolken mit
// sonnenbeschienenen Kanten und lila-blauen Schattenseiten, dünne Federwolken, Sterne nachts.
shader_type sky;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform float coverage = 0.47;
uniform float warmth = 0.0;   // Comic: goldener Horizont und Sonnenhof den ganzen Tag (Vorlagebilder 16.12.)

float fbm(vec2 p){
	return texture(cloud_noise, p).r * 0.55 + texture(cloud_noise, p * 2.03 + 0.31).r * 0.28 + texture(cloud_noise, p * 4.17 + 0.71).r * 0.17;
}
// Wolkendicke 0..1 (bauschig: Grundform + verwirbelte Details)
float thick(vec2 p, float t){
	vec2 q = p * 0.042 + vec2(t * 0.0025, t * 0.0008);
	// große runde Grundform (wenig Oktaven) + etwas Detail nur am Rand → bauschige Haufenwolken
	float base = texture(cloud_noise, q).r * 0.75 + texture(cloud_noise, q * 2.1 + 0.37).r * 0.25;
	float det = texture(cloud_noise, q * 6.0 + vec2(t * 0.004, 0.0)).r;
	float b = base + (det - 0.5) * 0.10;
	return clamp((b - coverage) / 0.10, 0.0, 1.0);
}
void sky(){
	vec3 sd = LIGHT0_DIRECTION;
	float day = smoothstep(-0.15, 0.2, sd.y);
	float dusk = clamp(1.0 - abs(sd.y - 0.06) * 3.2, 0.0, 1.0);
	float y = max(EYEDIR.y, 0.0);
	vec3 zen = mix(vec3(0.015, 0.025, 0.07), vec3(0.15, 0.43, 0.86), day);
	vec3 hor = mix(vec3(0.05, 0.07, 0.14), vec3(0.68, 0.87, 0.98), day);
	float tow = pow(max(dot(normalize(EYEDIR.xz + 1e-4), normalize(sd.xz + 1e-4)), 0.0), 2.0);
	hor = mix(hor, vec3(1.0, 0.62, 0.36), dusk * (0.35 + 0.55 * tow));
	zen = mix(zen, vec3(0.22, 0.26, 0.6), dusk * 0.35);
	hor = mix(hor, vec3(1.0, 0.8, 0.56), warmth * day * (0.35 + 0.4 * tow));
	zen = mix(zen, vec3(0.34, 0.5, 0.78), warmth * day * 0.4);
	vec3 c = mix(hor, zen, pow(y, 0.5));
	if (EYEDIR.y < 0.0) c = mix(hor * 0.9, vec3(0.2, 0.32, 0.42) * day + 0.02, clamp(-EYEDIR.y * 4.0, 0.0, 1.0));
	float sdot = max(dot(EYEDIR, sd), 0.0);
	c += vec3(1.0, 0.86, 0.62) * (pow(sdot, 900.0) * 2.4 * smoothstep(-0.05, 0.05, sd.y) + pow(sdot, 8.0) * 0.28 * day + pow(sdot, 3.0) * 0.32 * warmth * day);
	if (AT_CUBEMAP_PASS) { COLOR = pow(max(c, vec3(0.0)), vec3(2.2)); } else {
	if (EYEDIR.y > 0.0) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.09);
		float d0 = thick(p, TIME);
		if (d0 > 0.0) {
			// Licht: 3 Schritte Richtung Sonne → Selbstschatten; dünne Ränder leuchten
			vec2 sdir = normalize(sd.xz + 1e-4) * 1.2;
			float occ = thick(p + sdir, TIME) + thick(p + sdir * 2.0, TIME) * 0.7 + thick(p + sdir * 3.2, TIME) * 0.45;
			float lit = exp(-occ * 1.25) * (0.55 + 0.45 * (1.0 - d0)) + (1.0 - d0) * 0.25;
			lit = smoothstep(0.05, 0.85, lit);
			vec3 top = mix(vec3(1.0, 0.98, 0.94), vec3(1.0, 0.76, 0.52), dusk * 0.85);
			vec3 bot = mix(vec3(0.56, 0.62, 0.88), vec3(0.62, 0.46, 0.66), dusk * 0.7);
			top = mix(top, vec3(1.0, 0.92, 0.78), warmth * 0.4); bot = mix(bot, vec3(0.74, 0.68, 0.64), warmth * 0.6);   // warme Wolken statt lila Unterseiten
			vec3 cc = mix(bot, top, lit);
			cc += vec3(1.0, 0.82, 0.55) * pow(sdot, 5.0) * (1.0 - d0) * 1.2 * day;   // Silberrand Richtung Sonne
			cc *= mix(0.06, 1.0, day);
			float a = smoothstep(0.0, 0.18, d0) * smoothstep(0.0, 0.1, EYEDIR.y);
			c = mix(c, mix(c, cc, 0.85 + 0.15 * smoothstep(0.1, 0.5, y)), a);
		}
		// hohe Federwolken
		float ci = texture(cloud_noise, EYEDIR.xz / (EYEDIR.y + 0.3) * 0.05 * vec2(1.0, 3.0) + vec2(TIME * 0.0015, 0.0)).r;
		ci = smoothstep(0.55, 0.8, ci) * 0.25 * smoothstep(0.0, 0.25, EYEDIR.y) * day;
		c = mix(c, mix(vec3(1.0), vec3(1.0, 0.75, 0.6), dusk), ci);
	}
	if (day < 0.6) { float st = step(0.9986, fract(sin(dot(floor(EYEDIR * 420.0), vec3(12.9898, 78.233, 45.164))) * 43758.5453)); c += st * (1.0 - day / 0.6) * y * 1.5; }
	COLOR = pow(max(c, vec3(0.0)), vec3(2.2));   // Farben oben sind sRGB-Werte → linear
	}
}
