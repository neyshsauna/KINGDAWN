// Gelände, stilisiert: Gras / Erde / Fels / Sand nach Hangneigung, Höhe und Rauschen; Poly-Haven-Fotos nur als Detail
shader_type spatial;
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/ground.gdshaderinc"
#ifndef PAINT
uniform sampler2D grass_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform sampler2D patch_noise : repeat_enable;
uniform float water_h = 0.0;
uniform sampler2D road_mask : filter_linear;   // Straßen (1 = Weg), Welt 320 m
uniform float world_size = 320.0;
uniform float detail = 1.0;
uniform float paint = 0.0;   // 1 = gemalter Boden (CC0 Cethiel / eigener Fels), eigene Farben statt Foto-Körnung
#ifdef PAINT
uniform sampler2D pg_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pm_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pd_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pp_d : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pr_d : filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef LITE
#define NT(s,u) vec3(0.5,0.5,1.0)
#else
#define NT(s,u) texture(s,u).rgb
uniform sampler2D pg_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pm_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pd_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pp_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pr_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#endif   // 1 = Fototextur-Körnung, 0 = Comic: glatte, satte Flächen wie Version 1.43
#endif
global uniform float season_autumn;
global uniform float season_snow;
global uniform float season_summer;
global uniform float look2;   // Grafik v2 (18.12.): natürliche Rustic-Medieval-Palette
global uniform float gsat;   // Web (einfacher Renderer ohne Farbregler): Sättigung/Helligkeit in den Materialien
global uniform float gbri;
global uniform vec3 gtint;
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
	float bq=texture(patch_noise,wp.xz*0.043+vec2(0.17,0.53)).r;
	float dt=(look2>0.5&&detail<0.5?bare_soil(n,bq,length(wp.xz)):smoothstep(0.66,0.74,n)*smoothstep(16.0,24.0,length(wp.xz)))*(1.0-rk)*(1.0-sd);
	float far=smoothstep(14.0,60.0,distance(wp,CAMERA_POSITION_WORLD));   // Ferne: Kachelmuster ausblenden, nur Farbflächen
	float gr=clamp(1.0-rk-sd-dt,0.0,1.0);
	vec2 uv=UV; vec2 uv2=mat2(vec2(0.8,-0.6),vec2(0.6,0.8))*UV*0.29;
	float lg=1.0, ld=1.0, lr=1.0;
#ifndef PAINT
	if(paint<0.5){   // Fotoboden nur abtasten, wenn er auch benutzt wird
		lg=lum(texture(grass_d,uv).rgb*0.7+texture(grass_d,uv2).rgb*0.3)/0.49;
		ld=lum(texture(dirt_d,uv).rgb)/0.5;
		lr=lum(texture(rock_d,uv*0.6).rgb)/0.25;
	}
#endif
	lg=mix(1.0+(n2-0.5)*0.25,lg,detail); ld=mix(1.0+(n2-0.5)*0.2,ld,detail); lr=mix(1.0+(n2-0.5)*0.3,lr,detail);
	float n3=texture(patch_noise,wp.xz*0.017+vec2(0.61,0.2)).r;
	vec3 cg=0.8*mix(vec3(0.13,0.31,0.09),vec3(0.33,0.50,0.14),smoothstep(0.25,0.8,n2))*mix(0.82,1.15,clamp(lg-0.6,0.0,1.0));
	cg=mix(cg,0.8*vec3(0.58,0.55,0.27),smoothstep(0.6,0.85,n3)*0.35);
	cg=mix(cg,vec3(0.50,0.42,0.14)*mix(0.8,1.15,n2),season_autumn*0.55);
	vec3 cd=vec3(0.40,0.32,0.21)*clamp(ld,0.6,1.4);
	vec3 cr=mix(vec3(0.40,0.39,0.36),vec3(0.52,0.49,0.44),n2)*clamp(lr,0.5,1.6);
	vec3 cs=vec3(0.86,0.74,0.50)*clamp(ld,0.7,1.25);
	if(detail<0.5){   // Comic-Palette: helles, sattes Grün wie 1.43, warme Erde
		cg=mix(vec3(0.40,0.55,0.22),vec3(0.56,0.66,0.28),smoothstep(0.25,0.8,n2));   // gemessen an 1.43: Gras ≈ (124,170,98)
		if(look2>0.5) cg=mix(vec3(0.33,0.50,0.18),vec3(0.50,0.61,0.25),smoothstep(0.25,0.8,n2));   // v2: Oliv bis Moosgrün
		cg=mix(cg,vec3(0.62,0.72,0.48),smoothstep(0.6,0.85,n3)*0.35);
		cg=mix(cg,vec3(0.72,0.55,0.22)*mix(0.9,1.1,n2),season_autumn*0.55);
		cd=vec3(0.62,0.48,0.32); cs=vec3(0.93,0.84,0.62); cr=mix(vec3(0.55,0.54,0.52),vec3(0.64,0.62,0.58),n2);
	}
	if(look2>0.5&&detail<0.5){   // v2-Boden: kahle Erdflecken, trockene Stellen, Übergangszone, feine Körnung (gleiche Formel in lawn.gdshader)
		float fz=texture(patch_noise,wp.xz*0.23+vec2(0.41,0.08)).r;
		cg=mix(cg,vec3(0.62,0.58,0.32),smoothstep(0.55,0.8,n3)*0.45);   // trockene Wiese
		cg=mix(cg,vec3(0.42,0.42,0.22),smoothstep(0.6,0.7,bq)*0.45);   // ausgetretener Rand um Erdstellen
		cg*=mix(0.88,1.08,fz);
		cd=mix(vec3(0.44,0.35,0.24),vec3(0.56,0.45,0.31),fz)*mix(0.9,1.05,n2);
		cd=mix(cd,vec3(0.62,0.60,0.55),smoothstep(0.82,0.9,texture(patch_noise,wp.xz*0.9).r)*0.6);   // Kiesel
		cg=mix(cg,cg*vec3(1.1,1.0,0.75),season_summer*0.55);   // Sommer: wärmeres, trockeneres Gras
		cg*=mix(0.9,1.1,texture(patch_noise,wp.xz*0.0023+vec2(0.8,0.1)).r);   // sehr große Flächen: mal satter, mal heller
	}
	vec3 base=cg*gr+cd*dt+cr*rk+cs*sd;
	vec3 pnm=vec3(0.5,0.5,1.0);
#ifdef PAINT
	if(paint>0.5){
		// Zwei versetzte, gedrehte Abtastungen; weicher Wechsel per Rauschen → keine sichtbare 3-m-Kachel, Pinselstriche bleiben scharf
		vec2 ua=UV; vec2 ub=mat2(vec2(0.6,-0.8),vec2(0.8,0.6))*UV*0.83+vec2(0.37,0.71);
		float wsw=smoothstep(0.4,0.6,texture(patch_noise,wp.xz*0.021).r);
		float wm=smoothstep(0.55,0.8,n3*0.7+n*0.5)*0.6;          // Wiesen-Flecken: helleres Gras mit Blüten
		vec3 tg=mix(mix(texture(pg_d,ua).rgb,texture(pg_d,ub).rgb,wsw),mix(texture(pm_d,ua).rgb,texture(pm_d,ub).rgb,wsw),wm);
		vec3 ng=mix(mix(NT(pg_n,ua),NT(pg_n,ub),wsw),mix(NT(pm_n,ua),NT(pm_n,ub),wsw),wm);
		tg=mix(tg,mix(vec3(0.30,0.40,0.18),vec3(0.42,0.53,0.31),wm),far*0.8);
		// Grasbüschel wachsen in die Erde hinein statt weicher Farbkante
		float tl=dot(tg,vec3(0.3,0.55,0.15))/0.36; float k=dt+(0.95-tl)*0.55*(1.0-far)*step(0.02,dt);
		float d2=mix(smoothstep(0.42,0.72,k)*0.9,dt*0.72,far)*step(0.001,dt); dt=d2; gr=clamp(1.0-rk-sd-dt,0.0,1.0);
		vec3 cgs=mix(cg,vec3(0.50,0.50,0.27),smoothstep(0.02,0.5,dt+smoothstep(0.66,0.78,n+(bq-0.5)*0.24)*0.35)*0.55);
		tg=mix(tg,tg*cgs/vec3(0.30,0.40,0.19),0.7)*0.86;     // Pinselstruktur behalten, Farbe aus der Gras-Palette (passt zu den Halmen)
		tg=mix(tg,tg*vec3(1.35,1.0,0.55)*0.95,season_autumn*0.6);
		vec3 tdd=mix(texture(pd_d,ua).rgb,texture(pd_d,ub).rgb,wsw);
		tdd=mix(tdd,vec3(0.40,0.35,0.24),far*0.75);
		tdd=mix(vec3(dot(tdd,vec3(0.3,0.5,0.2))),tdd,0.62)*vec3(1.22,1.24,1.16)*mix(0.92,1.06,n2);   // ruhige Walderde statt Orange
		// Fels seitlich projiziert (Schichten stehen senkrecht am Hang statt verzerrt), Farbe aus der Fels-Palette
		vec3 aw=abs(wn); aw=pow(aw,vec3(4.0)); aw/=aw.x+aw.y+aw.z;
		vec2 rx=wp.zy*0.19, ry=wp.xz*0.19, rz=wp.xy*0.19;
		vec3 tr=cr, trn=vec3(0.5,0.5,1.0);
		if(rk>0.01){ tr=texture(pr_d,rx).rgb*aw.x+texture(pr_d,ry).rgb*aw.y+texture(pr_d,rz).rgb*aw.z; trn=NT(pr_n,rx)*aw.x+NT(pr_n,ry)*aw.y+NT(pr_n,rz)*aw.z; }
		tr=mix(tr,tr*cr/vec3(0.37,0.37,0.33),0.6)*mix(0.78,0.95,n2);
		vec3 tsd=mix(texture(pp_d,ua).rgb,vec3(0.40,0.34,0.24),far*0.6)*vec3(1.50,1.52,1.55)+vec3(0.07);   // Sand aus heller Erde
		base=tg*gr+tdd*dt+tr*rk+tsd*sd;
		pnm=ng*gr+NT(pd_n,ua)*(dt+sd)+trn*rk;
	}
#endif
	// Herbst: Laub am Boden – Flecken aus kleinen Blättern in Rost, Rot und Gold
	float lf1=texture(patch_noise,wp.xz*1.7).r; float lf2=texture(patch_noise,wp.xz*0.11+vec2(0.3,0.9)).r;
	float leaf=smoothstep(0.58,0.66,lf1)*smoothstep(0.3,0.6,lf2)*gr;
	vec3 lc=mix(mix(vec3(0.55,0.2,0.07),vec3(0.72,0.4,0.1),fract(lf1*13.0)),vec3(0.78,0.6,0.16),step(0.7,fract(lf1*29.0)));
	base=mix(base,lc,leaf*season_autumn*0.85);
#ifdef LITE
	base=mix(base,base*vec3(1.3,1.42,1.15),gr*step(0.5,detail)*(1.0-look2));   // nur alter Look; Comic-Palette ist schon hell
	if(detail<0.5&&look2<0.5) base=mix(vec3(dot(base,vec3(0.333))),base,0.7)*1.28;   // Comic im Web: einfacher Renderer zeigt die Palette greller/dunkler → an 1.43 angleichen   // Web/iPad: Rasen ist dünner, Boden scheint durch → Grasboden heller, nicht fleckig dunkel
#endif
	// Straße: festgetretene Erde mit hellerer Fahrspur und Rand, Steinchen aus der Erdtextur
	float road=texture(road_mask,(wp.xz+world_size*0.5)/world_size).r*(1.0-rk*0.7);
	vec3 rc=mix(vec3(0.42,0.34,0.24),vec3(0.55,0.46,0.33),smoothstep(0.6,1.0,road))*clamp(ld,0.7,1.3);
	if(detail<0.5) rc=mix(vec3(0.50,0.42,0.33),vec3(0.60,0.52,0.41),smoothstep(0.6,1.0,road));   // erdig-braun statt orange (24.12.)
#ifdef PAINT
	if(paint>0.5) rc=texture(pp_d,uv).rgb*mix(vec3(0.82,0.8,0.78),vec3(0.95,0.92,0.88),smoothstep(0.6,1.0,road));   // gemalter Weg etwas entsättigt
	rc=mix(vec3(dot(rc,vec3(0.3,0.5,0.2))),rc,0.64)*vec3(1.16,1.18,1.12);   // festgetretene Erde, gleicher Ton wie die Erdstellen (25.12.: vorher dunkelrot)
#endif
	base=mix(base,rc,smoothstep(0.05,0.45,road));
	float snow=season_snow*clamp(wn.y*2.2-1.1,0.0,1.0)*smoothstep(mix(0.1,-0.25,look2),mix(0.6,0.15,look2),wp.y-water_h)*mix(0.85,1.0,n2);   // v2: auch Uferstreifen verschneit
	base=mix(base,base*vec3(1.05,0.9,0.62)*0.85,season_snow*look2*gr);   // Winterruhe: Gras unter dem Schnee strohbraun statt grün
	float thin=smoothstep(0.6,0.78,texture(patch_noise,wp.xz*0.031+vec2(0.6,0.2)).r);   // Winter v2: dünne Stellen (Erde/Stroh schaut raus), Wege ausgetreten
	snow*=mix(1.0,mix(1.0,0.4,thin)*(1.0-road*0.5),look2);
	vec3 snc=vec3(0.84,0.87,0.92)*mix(0.93,1.0,lg*0.5);
#ifdef PAINT
	if(paint>0.5){ float sl=dot(texture(pp_d,uv*0.7).rgb,vec3(0.33)); snc=mix(vec3(0.62,0.68,0.80),vec3(0.80,0.83,0.88),smoothstep(0.3,0.65,sl)*0.6+n2*0.4); }   // Schnee mit gemalten Verwehungen, bläuliche Schattenstriche
#endif
	snc*=mix(1.0,0.9,look2)/max(gbri,1.0);   // Schnee: Web-Aufhellung nicht mitnehmen, sonst reines Weiß (19.12.)
	snc=mix(snc,vec3(0.5,0.46,0.42)/max(gbri,1.0),road*0.55*look2);   // Matsch auf Wegen
	snc+=vec3(0.07)*step(0.93,texture(patch_noise,wp.xz*1.9).r)*look2;   // Glitzern
	snc*=mix(1.0,mix(0.9,1.04,texture(patch_noise,wp.xz*0.09).r),look2);   // Verwehungen: leichte Helligkeitswellen
	base=mix(base,snc,snow);
	base=mix(vec3(dot(base,vec3(0.333))),base,gsat)*gbri*gtint;
	ALBEDO=pow(max(base,vec3(0.0)),vec3(2.2));   // Palette in sRGB → linear
	vec3 nm;
#ifdef PAINT
	nm=mix(pnm,NT(pp_n,uv),smoothstep(0.05,0.45,road));
#else
	nm=texture(grass_n,uv).rgb*gr+texture(dirt_n,uv).rgb*(dt+sd)+texture(rock_n,uv*0.6).rgb*rk;
#endif
	NORMAL_MAP=nm; NORMAL_MAP_DEPTH=(paint>0.5?0.7-0.35*gr:0.9*detail)*(1.0-far*0.7*step(0.5,paint)*(1.0-rk));
	ROUGHNESS=0.92-sd*0.1-snow*0.25; SPECULAR=0.3+snow*0.2;
}
