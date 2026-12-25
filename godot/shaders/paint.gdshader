// Holz, Rinde, Fels der Modelle: Textur + Farbvariation (gemalt), Moos auf Felsoberseiten, gemaltes Licht
shader_type spatial;
global uniform float gsat;   // Web (einfacher Renderer ohne Farbregler): Sättigung/Helligkeit in den Materialien
global uniform float gbri;
global uniform vec3 gtint;   // Web: leichte Wärme gegen den Grünstich des einfachen Renderers
#include "res://shaders/paint.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nmap : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool has_tex = false;
uniform bool has_n = false;
uniform vec4 col : source_color = vec4(1.0);
uniform float moss = 0.0;
uniform float bark = 0.0;    // alle Baumrinden (neuer Look: braun statt lachsrosa)
uniform float wbark = 0.0;   // Laubbaum-Rinde: im Winter kalt graubraun statt orange
uniform float sat = 1.15;
uniform bool tri = false;          // Welt-Projektion statt UV (Bretter/Gras auf großen Grundformen, 2 m je Kachel)
global uniform float season_snow;
global uniform float look2;
varying vec3 wp; varying vec3 wn;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wn=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz); }
float hash(vec3 p){ return fract(sin(dot(p, vec3(12.9898,78.233,37.719)))*43758.5453); }
float vn(vec3 p){ vec3 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
	           mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z); }
void fragment(){
	CLOUD_FRAG
	vec2 uv = UV;
	if (tri) { vec3 an = abs(wn); uv = (an.y > an.x && an.y > an.z ? wp.xz : (an.x > an.z ? wp.zy : wp.xy)) * vec2(0.5, -0.5); }
	vec3 c = col.rgb; if (has_tex) c *= texture(tex, uv).rgb;
	float l = dot(c, vec3(0.333)); c = mix(vec3(l), c, sat);
	float v = vn(wp*0.9)*0.6 + vn(wp*3.1)*0.4;
	c *= mix(0.82, 1.14, v);
	c = mix(c, c*vec3(1.08,1.0,0.88), vn(wp*0.25));
	float m = smoothstep(0.45, 0.8, wn.y + (vn(wp*1.7)-0.5)*0.5) * moss;
	c = mix(c, pow(vec3(0.30,0.46,0.13), vec3(2.2))*mix(0.8,1.15,v), m);
	c = mix(c, vec3(dot(c, vec3(0.333)))*vec3(0.95,0.85,0.75), season_snow*wbark*0.75);
	float sn = season_snow * smoothstep(0.35, 0.7, wn.y + (vn(wp*2.3)-0.5)*0.3);
	c = mix(c, vec3(0.62,0.66,0.72), sn);   // linear: sonst blendet Schnee auf Steinen
	c = mix(c, vec3(dot(c, vec3(0.333))) * vec3(1.22, 0.96, 0.72) * mix(0.85, 0.62, wbark), bark * 0.92 * look2);   // lachsrosa Rinde → natürliches Braun
	ALBEDO = mix(vec3(dot(c, vec3(0.333))), c, mix(1.0, gsat, 0.3)) * mix(1.0, gbri, 0.3) * gtint;
	if (has_n) { NORMAL_MAP = texture(nmap, uv).rgb; NORMAL_MAP_DEPTH = 0.8; }
	ROUGHNESS = 0.9; SPECULAR = 0.25;
}
