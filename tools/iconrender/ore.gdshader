shader_type spatial;
// Erzbrocken: Fels mit Metalladern (3D-Rauschen im Objektraum)
uniform vec3 rock : source_color = vec3(0.20, 0.19, 0.19);
uniform vec3 metal : source_color = vec3(0.72, 0.70, 0.68);
uniform float metallic_v = 0.9;
uniform float thr = 0.55;
uniform float freq = 3.2;
uniform float glow = 0.0;
varying vec3 op;
float h3(vec3 p){ p=fract(p*0.3183099+0.1); p*=17.0; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
float n3(vec3 x){ vec3 i=floor(x), f=fract(x); f=f*f*(3.0-2.0*f);
	return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
	           mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z); }
void vertex(){ op = VERTEX; }
void fragment(){
	float n = n3(op*freq)*0.65 + n3(op*freq*2.3+7.0)*0.35;
	float m = smoothstep(thr, thr+0.04, n);
	float dark = 0.85 + 0.3*n3(op*freq*4.0);
	ALBEDO = mix(rock*dark, metal, m);
	EMISSION = metal*m*glow*1.6;
	METALLIC = m*metallic_v; ROUGHNESS = mix(0.95, 0.42, m); SPECULAR = mix(0.15, 0.5, m);
}
