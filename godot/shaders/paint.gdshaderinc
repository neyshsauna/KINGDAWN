// Gemalter Licht-Look (Sea-of-Thieves-Richtung): weicher Licht-Übergang statt harter Lambert-Kurve,
// warmes Licht, kühle Schatten kommen vom lila-blauen Umgebungslicht, Randlicht zur Sonne.
uniform float ramp_lo = -0.08;
uniform float ramp_hi = 0.42;
uniform float rim = 0.22;
uniform float transl = 0.0;
void light(){
	float nl = dot(NORMAL, LIGHT);
	float r = smoothstep(ramp_lo, ramp_hi, nl);
	float lit = r * ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit * 1.15;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * transl * max(-nl, 0.0) * ATTENUATION;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * fr * rim * ATTENUATION * (0.3 + 0.7 * smoothstep(-0.2, 0.6, -dot(VIEW, LIGHT)));
}
