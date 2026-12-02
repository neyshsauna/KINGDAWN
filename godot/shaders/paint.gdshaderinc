// Licht: physikalisch (Lambert + Glanz) passend zu den realistischen Figuren; Wolkenschatten und
// Durchleuchtung (transl) für Laub und Gras.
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
	// physikalisch: Lambert + normierter Blinn-Phong-Glanz (Fresnel), Wolkenschatten; transl = Licht durch Blätter/Halme
	float nl = dot(NORMAL, LIGHT);
	float att = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) att *= 1.0 - cld;
	float lam = max(nl, 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * lam * att;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * transl * max(-nl, 0.0) * att * 0.8;
	vec3 hv = normalize(LIGHT + VIEW);
	float r = max(ROUGHNESS, 0.08); float a2 = r * r * r * r;
	float shin = 2.0 / a2 - 2.0;
	float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(hv, VIEW), 0.0, 1.0), 5.0);
	float sp = (shin + 2.0) / 8.0 * pow(max(dot(NORMAL, hv), 0.0), shin) * fr;
	SPECULAR_LIGHT += LIGHT_COLOR / PI * sp * lam * att * SPECULAR_AMOUNT * 2.0;
}
