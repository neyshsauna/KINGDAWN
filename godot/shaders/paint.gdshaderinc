// Gemalter Licht-Look (Sea-of-Thieves-Richtung): weicher Licht-Übergang statt harter Lambert-Kurve,
// warmes Licht, kühle Schatten kommen vom lila-blauen Umgebungslicht, Randlicht zur Sonne.
uniform float ramp_lo = -0.08;
uniform float ramp_hi = 0.42;
uniform float rim = 0.22;
uniform float transl = 0.0;
global uniform sampler2D cloud_tex;
global uniform float cloud_amt;   // Stärke der wandernden Wolkenschatten (0 = aus)
varying float cld;                // Wolkenschatten, im fragment() mit CLOUD_FRAG gesetzt (VERTEX gibt es in light() nicht)
float cloud_at(vec2 w){
	vec2 cw = w * 0.0045 + TIME * vec2(0.0042, 0.0017);
	return cloud_amt * smoothstep(0.5, 0.66, textureLod(cloud_tex, fract(cw), 0.0).r);
}
#define CLOUD_FRAG cld = cloud_at((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz);
void light(){
	float nl = dot(NORMAL, LIGHT);
	float r = smoothstep(ramp_lo, ramp_hi, nl);
	float att = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) att *= 1.0 - cld;
	float lit = r * att;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit * 1.15;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * transl * max(-nl, 0.0) * att;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * fr * rim * att * (0.3 + 0.7 * smoothstep(-0.2, 0.6, -dot(VIEW, LIGHT)));
}
