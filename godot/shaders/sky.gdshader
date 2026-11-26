// Himmel (gemalt): tiefes Blau, warmer Horizont, große plastische Wolken mit Sonnenseite/Schattenseite, Sterne
shader_type sky;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;
float cd(vec2 p, float t){
	float a = texture(cloud_noise, p * 0.18 + vec2(t * 0.003, 0.0)).r;
	float b = texture(cloud_noise, p * 0.55 - vec2(0.0, t * 0.002)).r;
	float c = texture(cloud_noise, p * 1.6 + vec2(t * 0.004)).r;
	return smoothstep(0.42, 0.72, a * 0.62 + b * 0.28 + c * 0.10);
}
void sky(){
	vec3 sd = LIGHT0_DIRECTION; float day = smoothstep(-0.15, 0.25, sd.y);
	float y = max(EYEDIR.y, 0.0);
	float dusk = clamp(1.0 - abs(sd.y - 0.08) * 3.0, 0.0, 1.0);
	vec3 zen = mix(vec3(0.02, 0.03, 0.08), vec3(0.12, 0.34, 0.78), day);
	vec3 hor = mix(vec3(0.06, 0.07, 0.13), vec3(0.62, 0.80, 0.95), day);
	float tow = pow(max(dot(normalize(EYEDIR.xz + 1e-4), normalize(sd.xz + 1e-4)), 0.0), 2.0);
	hor = mix(hor, vec3(1.0, 0.68, 0.40), dusk * 0.75 * tow);
	vec3 c = mix(hor, zen, pow(y, 0.45));
	if (EYEDIR.y < 0.0) c = mix(hor * 0.85, vec3(0.25, 0.3, 0.25) * day + 0.02, clamp(-EYEDIR.y * 3.0, 0.0, 1.0));
	float sdot = max(dot(EYEDIR, sd), 0.0);
	c += vec3(1.0, 0.85, 0.6) * (pow(sdot, 1200.0) * 10.0 + pow(sdot, 10.0) * 0.35 * day);
	if (EYEDIR.y > 0.0) {
		vec2 p = EYEDIR.xz / (EYEDIR.y + 0.12);
		float d0 = cd(p, TIME);
		vec2 sp = normalize(sd.xz + 1e-4) * 0.09;
		float d1 = cd(p + sp, TIME);
		float lit = clamp(0.55 + (d0 - d1) * 2.2, 0.0, 1.0);
		vec3 top = mix(vec3(1.0, 0.97, 0.92), vec3(1.0, 0.78, 0.55), dusk * 0.8);
		vec3 bot = mix(vec3(0.52, 0.56, 0.78), vec3(0.62, 0.48, 0.6), dusk * 0.6);
		vec3 cc = mix(bot, top, lit) * mix(0.08, 1.0, day);
		cc += vec3(1.0, 0.8, 0.55) * pow(sdot, 6.0) * (1.0 - d0) * 0.8 * day;
		float a = d0 * smoothstep(0.0, 0.12, EYEDIR.y);
		c = mix(c, cc, a * 0.95);
	}
	if (day < 0.5) { float st = step(0.9985, fract(sin(dot(floor(EYEDIR * 400.0), vec3(12.9898, 78.233, 45.164))) * 43758.5453)); c += st * (1.0 - day * 2.0) * y; }
	COLOR = c;
}
