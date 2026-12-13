// Gelände, stilisiert: Gras / Erde / Fels / Sand nach Hangneigung, Höhe und Rauschen; Poly-Haven-Fotos nur als Detail
shader_type spatial;
#include "res://shaders/paint.gdshaderinc"
uniform sampler2D grass_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D patch_noise : repeat_enable;
uniform float water_h = 0.0;
uniform sampler2D road_mask : filter_linear;   // Straßen (1 = Weg), Welt 320 m
uniform float world_size = 320.0;
uniform float detail = 1.0;   // 1 = Fototextur-Körnung, 0 = Comic: glatte, satte Flächen wie Version 1.43
global uniform float season_autumn;
global uniform float season_snow;
varying vec3 wp;
varying vec3 wn;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; wn=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz); }
float lum(vec3 c){ return dot(c,vec3(0.333)); }
void fragment(){
	CLOUD_FRAG
	float slope=1.0-wn.y;
	float n=texture(patch_noise,wp.xz*0.006+texture(patch_noise,wp.xz*0.00093).r*vec2(1.7,1.3)).r;   // Verzerrung gegen sichtbare Wiederholung (Kachel 167 m)
	float n2=texture(patch_noise,wp.xz*0.031+vec2(0.3,0.7)).r;
	float rk=smoothstep(0.2,0.36,slope+n2*0.06);
	float sd=smoothstep(1.4,0.4,wp.y-water_h)*(1.0-rk);
	float dt=smoothstep(0.66,0.74,n)*(1.0-rk)*(1.0-sd)*smoothstep(16.0,24.0,length(wp.xz));
	float gr=clamp(1.0-rk-sd-dt,0.0,1.0);
	vec2 uv=UV; vec2 uv2=mat2(vec2(0.8,-0.6),vec2(0.6,0.8))*UV*0.29;
	float lg=lum(texture(grass_d,uv).rgb*0.7+texture(grass_d,uv2).rgb*0.3)/0.49;
	float ld=lum(texture(dirt_d,uv).rgb)/0.5;
	float lr=lum(texture(rock_d,uv*0.6).rgb)/0.25;
	lg=mix(1.0+(n2-0.5)*0.25,lg,detail); ld=mix(1.0+(n2-0.5)*0.2,ld,detail); lr=mix(1.0+(n2-0.5)*0.3,lr,detail);
	float n3=texture(patch_noise,wp.xz*0.017+vec2(0.61,0.2)).r;
	vec3 cg=0.8*mix(vec3(0.13,0.31,0.09),vec3(0.33,0.50,0.14),smoothstep(0.25,0.8,n2))*mix(0.82,1.15,clamp(lg-0.6,0.0,1.0));
	cg=mix(cg,0.8*vec3(0.58,0.55,0.27),smoothstep(0.6,0.85,n3)*0.35);
	cg=mix(cg,vec3(0.50,0.42,0.14)*mix(0.8,1.15,n2),season_autumn*0.55);
	vec3 cd=vec3(0.40,0.32,0.21)*clamp(ld,0.6,1.4);
	vec3 cr=mix(vec3(0.40,0.39,0.36),vec3(0.52,0.49,0.44),n2)*clamp(lr,0.5,1.6);
	vec3 cs=vec3(0.86,0.74,0.50)*clamp(ld,0.7,1.25);
	if(detail<0.5){   // Comic-Palette: helles, sattes Grün wie 1.43, warme Erde
		cg=mix(vec3(0.42,0.66,0.24),vec3(0.55,0.76,0.30),smoothstep(0.25,0.8,n2));
		cg=mix(cg,vec3(0.66,0.74,0.32),smoothstep(0.6,0.85,n3)*0.35);
		cg=mix(cg,vec3(0.72,0.55,0.22)*mix(0.9,1.1,n2),season_autumn*0.55);
		cd=vec3(0.62,0.48,0.32); cs=vec3(0.93,0.84,0.62); cr=mix(vec3(0.55,0.54,0.52),vec3(0.64,0.62,0.58),n2);
	}
	vec3 base=cg*gr+cd*dt+cr*rk+cs*sd;
	// Straße: festgetretene Erde mit hellerer Fahrspur und Rand, Steinchen aus der Erdtextur
	float road=texture(road_mask,(wp.xz+world_size*0.5)/world_size).r*(1.0-rk*0.7);
	vec3 rc=mix(vec3(0.42,0.34,0.24),vec3(0.55,0.46,0.33),smoothstep(0.6,1.0,road))*clamp(ld,0.7,1.3);
	if(detail<0.5) rc=mix(vec3(0.70,0.57,0.40),vec3(0.80,0.68,0.50),smoothstep(0.6,1.0,road));
	base=mix(base,rc,smoothstep(0.05,0.45,road));
	float snow=season_snow*clamp(wn.y*2.2-1.1,0.0,1.0)*smoothstep(0.1,0.6,wp.y-water_h)*mix(0.85,1.0,n2);
	base=mix(base,vec3(0.84,0.87,0.92)*mix(0.93,1.0,lg*0.5),snow);
	ALBEDO=pow(max(base,vec3(0.0)),vec3(2.2));   // Palette in sRGB → linear
	vec3 nm=texture(grass_n,uv).rgb*gr+texture(dirt_n,uv).rgb*(dt+sd)+texture(rock_n,uv*0.6).rgb*rk;
	NORMAL_MAP=nm; NORMAL_MAP_DEPTH=0.9*detail;
	ROUGHNESS=0.92-sd*0.1-snow*0.25; SPECULAR=0.3+snow*0.2;
}
