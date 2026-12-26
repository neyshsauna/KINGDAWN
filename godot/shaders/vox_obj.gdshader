// Würfel-Objekte (26.12.): Farben aus den Vertexfarben (sRGB), Laub mit Wind, Herbst, Frühlingsblüten (jeder ~3. Laubbaum), Winter kahl, Schnee oben
shader_type spatial;
#include "res://shaders/paint.gdshaderinc"
uniform float leaf = 0.0;          // 1 = Laub/Blätter (Wind, Herbstfarben)
uniform float autumn_ok = 1.0;     // Nadelbäume 0
uniform float winter_hide = 0.0;   // 1 = Blumen schrumpfen weg, 2 = Laubbaum kahl
uniform float sway = 0.04;
global uniform float season_autumn;
global uniform float season_snow;
global uniform float season_spring;
global uniform float gsat;
global uniform vec3 gtint;
varying float tv;
varying vec3 wnrm;
varying vec3 lp;
void vertex(){
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	tv = fract(sin(dot(w.xz, vec2(12.9898, 78.233))) * 43758.5453);   // gleich wie leaves.gdshader / impostor.gd
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lp = VERTEX;
	if (leaf > 0.5) {
		float t = TIME * 1.4 + w.x * 0.21 + w.z * 0.17;
		float k = clamp(VERTEX.y * 0.25, 0.0, 1.0);
		VERTEX.x += sin(t) * sway * k; VERTEX.z += cos(t * 1.3) * sway * 0.6 * k;
	}
	if (winter_hide > 0.5 && winter_hide < 1.5) VERTEX *= 1.0 - smoothstep(0.02, 0.3, season_snow);
	if (winter_hide > 1.5) VERTEX *= 1.0 - smoothstep(0.05, 0.45, season_snow);   // Laubkrone weg, Äste bleiben
}
void fragment(){
	CLOUD_FRAG
	vec3 a = COLOR.rgb;   // schon linear (vertex_color_is_srgb-Umrechnung unten)
	a = pow(a, vec3(2.2));
	if (leaf > 0.5) {
		float al = dot(a, vec3(0.333));
		vec3 aut = mix(vec3(al * 2.2, al * 1.25, al * 0.25), vec3(al * 2.4, al * 0.62, al * 0.18), tv);
		a = mix(a, aut, season_autumn * autumn_ok * 0.85);
		if (autumn_ok > 0.5 && season_spring > 0.01 && fract(tv * 3.7) > 0.7) {   // 0.7 = BLOOM in impostor.gd
			vec3 c = floor(lp * 4.0 + 0.01);   // je Würfel
			float br = fract(sin(dot(c, vec3(41.3, 17.1, 9.7)) + tv * 13.0) * 43758.5453);
			vec3 bc = pow(mix(vec3(0.86, 0.36, 0.55), vec3(0.95, 0.62, 0.74), fract(br * 7.0)), vec3(2.2));
			a = mix(a, bc, season_spring * step(0.84, br) * step(0.0, wnrm.y + 0.3));
		}
	}
	float up = clamp(wnrm.y, 0.0, 1.0);
	a = mix(a, vec3(0.62, 0.66, 0.74), season_snow * step(0.5, up) * 0.9);   // Schnee auf Oberseiten
	a = mix(vec3(dot(a, vec3(0.333))), a, mix(1.0, gsat, 0.3)) * gtint;
	ALBEDO = a; ROUGHNESS = leaf > 0.5 ? 0.85 : 0.92; SPECULAR = 0.2;
}
