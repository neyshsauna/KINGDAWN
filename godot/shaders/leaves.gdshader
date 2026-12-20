// Blätter/Gras/Blumen der Quaternius-Modelle: Textur mit Alpha, Wind über Vertexfarbe Rot (wie im Original-Kit), Gegenlicht
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/paint.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float wind = 1.0;
uniform float sway = 0.12;
uniform float lift = 1.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float winter_hide = 0.0;   // Blumen: schrumpfen bei Schnee weg
uniform float autumn_ok = 1.0;   // Nadelbäume: 0 (bleiben grün)
global uniform float season_autumn;
global uniform float season_spring;
global uniform vec3 player_head;
global uniform float season_snow;
global uniform float look2;
global uniform float gsat;   // Web (einfacher Renderer ohne Farbregler): Sättigung/Helligkeit in den Materialien
global uniform float gbri;
global uniform vec3 gtint;   // Web: leichte Wärme gegen den Grünstich des einfachen Renderers
varying float ly;
varying float tv;      // Zufallswert je Pflanze (Herbstfarbe gold oder rot)
varying vec3 wnrm;
void vertex(){
	ly=VERTEX.y;
	vec3 w=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
	tv=fract(sin(dot(w.xz,vec2(12.9898,78.233)))*43758.5453);
	wnrm=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz);
	float k=COLOR.r*wind;
	float t=TIME*1.6+w.x*0.21+w.z*0.17;
	VERTEX.x+=sin(t)*sway*k+sin(t*2.3+VERTEX.y)*sway*0.35*k;
	VERTEX.z+=cos(t*0.8)*sway*0.6*k;
	if(winter_hide>0.5&&winter_hide<1.5) VERTEX*=1.0-smoothstep(0.02,0.3,season_snow);   // Blumen weg; Laubbäume (2) siehe fragment
}
void fragment(){
	// Kamera steckt im Busch/Blätterdach: nahe Blätter weich ausdünnen statt die Sicht zu verdecken (Nutzer 18.12.)
	float camd = length(VERTEX);
	float bay = mod(floor(FRAGCOORD.x) + 2.0 * floor(FRAGCOORD.y), 4.0) / 4.0 + 0.125;
	if (camd < 1.6){ if (smoothstep(0.5, 1.6, camd) < bay) discard; }
	// Blätter zwischen Kamera und Spielfigur ausdünnen (Kamera hinter Busch/Baumkrone verdeckt sonst die Figur)
	vec3 cam_w = INV_VIEW_MATRIX[3].xyz; vec3 seg = player_head - cam_w; float sl = dot(seg, seg);
	if (sl > 0.5){
		vec3 fw = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float tp = dot(fw - cam_w, seg) / sl;
		if (tp > 0.0 && tp < 0.92){ float dd = length(fw - (cam_w + seg * tp)); if (smoothstep(0.45, 1.1, dd) < bay) discard; }
	}
	CLOUD_FRAG
	vec4 c=texture(tex,UV);
	vec3 a=c.rgb*tint; float l=dot(a,vec3(0.333)); a=mix(vec3(l),a,mix(1.05,0.88,look2));
	a=mix(a,a*vec3(0.86,0.96,0.9),look2*step(a.b*1.6,a.g));   // v2: Gelbgrün → Grün (nur grünliche Flächen, Blüten bleiben)
	if(look2>0.5){   // v2: jede Pflanze eigener Grünton (bläulich-, moos-, olivgrün) und eigene Helligkeit
		float t2=fract(tv*7.31);
		vec3 hv=mix(mix(vec3(0.9,1.0,1.04),vec3(1.0,0.97,0.86),smoothstep(0.0,0.5,t2)),vec3(1.06,0.95,0.78),smoothstep(0.5,1.0,t2));
		a=mix(a,a*hv*mix(0.86,1.06,tv),step(a.b*1.6,a.g));
	}
	a*=mix(0.74,mix(1.08,0.97,look2),smoothstep(1.0,7.0,ly)*lift+(1.0-lift)*0.6);
	// Herbst: Laub gold bis rot · Winter: Schnee obenauf, Rest grau-grün
	float al=dot(a,vec3(0.3,0.59,0.11));
	vec3 aut=mix(vec3(al*2.2,al*1.25,al*0.25),vec3(al*2.4,al*0.62,al*0.18),tv);
	a=mix(a,min(aut,vec3(0.8,0.62,0.4)),season_autumn*autumn_ok*0.85);   // helle Blüten nicht überstrahlen
	float up=clamp(abs(wnrm.y)*1.1+0.15,0.0,1.0);
	a=mix(a,mix(vec3(al)*0.9,a,0.4),season_snow*mix(0.5,0.2,look2));
	a=mix(a,vec3(0.8,0.83,0.88)/max(gbri,1.0),season_snow*mix(up*0.65,smoothstep(0.7,0.95,up)*0.8,look2));   // v2: Schnee nur oben auf den Zweigen, darunter grün
	if(autumn_ok>0.5&&season_spring>0.01){   // Frühling: Blütentupfer (rosa bis weiß) auf gut der Hälfte der Laubpflanzen, oben dichter
		vec2 bq=UV*6.5; float br=fract(sin(dot(floor(bq),vec2(41.3,17.1))+tv*13.0)*43758.5453);
		vec2 fo=fract(bq)-0.5; float ang=atan(fo.y,fo.x); float rr=length(fo)/(0.3+0.1*cos(ang*5.0));   // fünfblättrige Blüte
		float bd=1.0-smoothstep(0.75,1.0,rr);
		float bl=step(mix(0.78,0.55,up),br)*bd*step(0.42,fract(tv*3.7));
		vec3 bc=mix(vec3(0.94,0.42,0.64),vec3(1.0,0.78,0.86),fract(br*7.0));
		bc=mix(bc,vec3(1.0,0.85,0.35),1.0-smoothstep(0.0,0.3,rr));   // gelbe Mitte
		bc/=max(gbri,1.0);
		float far=smoothstep(10.0,35.0,length(VERTEX));   // Ferne: Tupfer zu klein → Krone gleichmäßig rosa-weiß überhauchen
		a=mix(a,bc,season_spring*bl*0.92*(1.0-far*0.7));
		float cover=step(0.42,fract(tv*3.7))*mix(0.14,0.34,up);
		a=mix(a,vec3(0.93,0.5,0.7)/max(gbri,1.0),season_spring*far*cover);
	}
	float alpha=c.a;
	if(winter_hide>1.5){   // Laubbaum im Winter: nur dünne, verschneite Zweige bleiben (Blattkarte als Zweigmuster ausdünnen)
		float hd=smoothstep(0.05,0.45,season_snow);
		vec2 q=UV*vec2(14.0,14.0); float r=fract(sin(dot(floor(q),vec2(12.9898,78.233))+tv*7.0)*43758.5453);
		float twig=1.0-smoothstep(0.08,0.16,abs(fract(q.x*0.5+q.y*0.3)-0.5));   // schräge Zweig-Striche
		alpha=mix(alpha,alpha*step(0.6,r)*twig,hd);
		a=mix(a,mix(vec3(0.17,0.14,0.12),vec3(0.70,0.73,0.78),up*up*0.3),hd);
	}
	a=mix(vec3(dot(a,vec3(0.333))),a,mix(1.0,gsat,0.3))*gtint;   // Nutzer 18.12.: Laub im Web zu hell → kein Aufhellen fürs Laub   // schwächer als Boden wie Boden: Laub/Fels sonst blass
	ALBEDO=a*vec3(1.0,0.98,0.9); ALPHA=alpha; ALPHA_SCISSOR_THRESHOLD=0.45;
	ROUGHNESS=0.85; SPECULAR=0.2;
}
