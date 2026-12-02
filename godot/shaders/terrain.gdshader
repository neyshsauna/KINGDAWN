// Gelände, realistisch: Fototexturen (Poly Haven, CC0) für Wiese / Erde / Fels / Sand nach Hangneigung, Höhe und Rauschen.
// Kachelung wird durch eine gedrehte zweite Lage und großflächige Helligkeits-/Farbflecken gebrochen.
shader_type spatial;
#include "res://shaders/paint.gdshaderinc"
uniform sampler2D grass_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patch_noise : repeat_enable;
uniform float water_h = 0.0;
uniform sampler2D road_mask : filter_linear;   // Straßen (1 = Weg), Welt 320 m
uniform float world_size = 320.0;
global uniform float season_autumn;
global uniform float season_snow;
varying vec3 wp;
varying vec3 wn;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wn=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz); }
float lum(vec3 c){ return dot(c,vec3(0.333)); }
void fragment(){
	CLOUD_FRAG
	float slope=1.0-wn.y;
	float n=texture(patch_noise,wp.xz*0.006).r;
	float n2=texture(patch_noise,wp.xz*0.031+vec2(0.3,0.7)).r;
	float rk=smoothstep(0.2,0.36,slope+n2*0.06);
	float sd=smoothstep(1.4,0.4,wp.y-water_h)*(1.0-rk);
	float dt=smoothstep(0.66,0.74,n)*(1.0-rk)*(1.0-sd)*smoothstep(16.0,24.0,length(wp.xz));
	float gr=clamp(1.0-rk-sd-dt,0.0,1.0);
	vec2 uv=UV; vec2 uv2=mat2(vec2(0.8,-0.6),vec2(0.6,0.8))*UV*0.29;
	// Fotos direkt als Farbe (linear, da source_color); zwei Maßstäbe gemischt gegen sichtbare Kacheln
	vec3 tg=mix(texture(grass_d,uv).rgb,texture(grass_d,uv2).rgb,0.35);
	vec3 td=mix(texture(dirt_d,uv).rgb,texture(dirt_d,uv2).rgb,0.3);
	vec3 tr=mix(texture(rock_d,uv*0.6).rgb,texture(rock_d,uv2*0.8).rgb,0.3);
	vec3 ts=texture(sand_d,uv*0.8).rgb;
	float n3=texture(patch_noise,wp.xz*0.017+vec2(0.61,0.2)).r;
	// Wiese: sattere und trockenere Flecken wie auf einer echten Weide (dezent, kein Comic-Grün)
	// Wiese: Foto liefert nur die Struktur, der Farbton passt zu den Halmen (sonst wirkt der Boden braun/fahl)
	float lg0=dot(tg,vec3(0.333))/0.16;
	vec3 gcol=mix(vec3(0.030,0.062,0.012),vec3(0.085,0.135,0.030),smoothstep(0.25,0.8,n2));
	gcol=mix(gcol,vec3(0.20,0.18,0.06),smoothstep(0.6,0.85,n3)*0.45);
	gcol=mix(gcol,vec3(0.24,0.17,0.035),season_autumn*0.6);
	vec3 cg=gcol*clamp(lg0,0.45,1.7);
	vec3 cd=td*0.55;
	vec3 cr=tr*mix(0.9,1.1,n2);
	vec3 cs=ts*0.7;
	vec3 base=cg*gr+cd*dt+cr*rk+cs*sd;
	// Straße: festgetretene Erde, Mitte heller und glatter
	float road=texture(road_mask,(wp.xz+world_size*0.5)/world_size).r*(1.0-rk*0.7);
	vec3 rc=td*mix(0.5,0.62,smoothstep(0.6,1.0,road));
	base=mix(base,rc,smoothstep(0.05,0.45,road));
	float lg=dot(tg,vec3(0.333));
	float snow=season_snow*clamp(wn.y*2.2-1.1,0.0,1.0)*smoothstep(0.1,0.6,wp.y-water_h)*mix(0.85,1.0,n2);
	base=mix(base,vec3(0.8,0.84,0.9)*mix(0.9,1.0,lg),snow);
	// großflächige Helligkeitsschwankung bricht die Wiederholung
	base*=mix(0.88,1.08,n);
	ALBEDO=base;
	vec3 nm=texture(grass_n,uv).rgb*gr+texture(dirt_n,uv).rgb*dt+texture(rock_n,uv*0.6).rgb*rk+texture(sand_n,uv*0.8).rgb*sd;
	NORMAL_MAP=nm; NORMAL_MAP_DEPTH=1.0;
	ROUGHNESS=0.95-sd*0.1-snow*0.3; SPECULAR=0.35+snow*0.2;
}
