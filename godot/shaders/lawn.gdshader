// Rasen um die Kamera: festes Instanz-Raster, das mit der Kamera mitwandert. Höhe aus Heightmap,
// Dichte/Höhe nach Bodenart (gleiche Formel wie terrain.gdshader) → Gras nur auf Gras-Boden.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/ground.gdshaderinc"
uniform sampler2D hmap : filter_linear;
uniform sampler2D patch_noise : repeat_enable, filter_linear;
uniform sampler2D grass_mask : filter_linear;   // 1 = Gras, 0 = kein Gras (unter Gebäuden)
uniform float size = 320.0;
uniform float texn = 321.0;
uniform float water_h = -1.2;
uniform float spacing = 0.2;
uniform float fade_in0 = -1.0;   // Ring blendet ab hier ein (Fern-Ring)
uniform float fade_in1 = 0.0;
uniform float thin0 = 18.0;      // ab hier ausdünnen
uniform float thin1 = 30.0;
uniform float thin_to = 0.25;    // Rest-Dichte bei thin1
uniform float end0 = 28.0;       // Ring endet
uniform float end1 = 30.0;
uniform float wscale = 1.0;      // Halmbreite
uniform vec3 cam_pos;
global uniform float season_autumn;
global uniform float season_snow;
global uniform float season_summer;
uniform float wind = 1.0;
uniform float lift = 1.0;
uniform float comic = 0.0;
uniform float desat = 0.0;
global uniform float look2;
global uniform float gsat;   // Web (einfacher Renderer ohne Farbregler): Sättigung/Helligkeit in den Materialien
global uniform float gbri;
global uniform vec3 gtint;   // Web+Comic: Halme entsättigen wie der Boden   // Comic-Look wie 1.43: gleiche helle Palette wie terrain.gdshader (detail<0.5)   // Web/iPad: Halme heller (ohne GI/SSAO zu dunkel)
uniform vec4 no_grass = vec4(0.0, 0.0, 0.0, 0.0);   // Rechteck ohne Gras (Hütte): Mitte x,z + halbe Größe
uniform float no_grass_rot = 0.0;
varying float th;
varying vec3 gcol;
varying vec3 gn;
varying float gust;

float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hgt(vec2 p){ vec2 uv = (p + size * 0.5) / size; uv = uv * (texn - 1.0) / texn + 0.5 / texn; return textureLod(hmap, uv, 0.0).r; }

void vertex(){
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 cell = floor(o.xz / spacing + 0.5);
	float r1 = hash(cell), r2 = hash(cell + 17.13), r3 = hash(cell + 3.71), r4 = hash(cell + 9.4);
	vec2 p = o.xz + (vec2(r1, r2) - 0.5) * spacing * 0.95;
	float d = distance(p, cam_pos.xz);
	float y = hgt(p);
	float hx = hgt(p + vec2(1.0, 0.0)) - hgt(p - vec2(1.0, 0.0));
	float hz = hgt(p + vec2(0.0, 1.0)) - hgt(p - vec2(0.0, 1.0));
	vec3 nrm = normalize(vec3(-hx, 2.0, -hz));
	float slope = 1.0 - nrm.y;
	float n = textureLod(patch_noise, p * 0.006 + textureLod(patch_noise, p * 0.00093, 0.0).r * vec2(1.7, 1.3), 0.0).r;
	float n2 = textureLod(patch_noise, p * 0.031 + vec2(0.3, 0.7), 0.0).r;
	float n3 = textureLod(patch_noise, p * 0.017 + vec2(0.61, 0.2), 0.0).r;
	float rk = smoothstep(0.2, 0.36, slope + n2 * 0.06);
	float sd = smoothstep(1.4, 0.4, y - water_h) * (1.0 - rk);
	float dt = smoothstep(0.66, 0.74, n) * (1.0 - rk) * (1.0 - sd) * smoothstep(16.0, 24.0, length(p));
	float bq = textureLod(patch_noise, p * 0.043 + vec2(0.17, 0.53), 0.0).r;   // v2: Erdflecken wie terrain.gdshader
	dt = mix(dt, bare_soil(n, bq, length(p)) * (1.0 - rk) * (1.0 - sd), step(0.5, look2 * comic));
	float gr = clamp(1.0 - rk - sd - dt, 0.0, 1.0);
	float inside = step(abs(p.x), size * 0.5 - 1.0) * step(abs(p.y), size * 0.5 - 1.0);
	// Dichte: Bodenart × Ausdünnen mit Entfernung × Ringgrenzen
	float keep = mix(1.0, thin_to, smoothstep(thin0, thin1, d));
	keep *= smoothstep(end1, end0, d);
	if (fade_in1 > 0.0) keep *= smoothstep(fade_in0, fade_in1, d);
	float msk = textureLod(grass_mask, (p + size * 0.5) / size, 0.0).r;
	float alive = step(r3, gr * keep * msk) * inside;
	vec2 hq = p - no_grass.xy; hq = mat2(vec2(cos(no_grass_rot), -sin(no_grass_rot)), vec2(sin(no_grass_rot), cos(no_grass_rot))) * hq;
	alive *= 1.0 - step(abs(hq.x), no_grass.z) * step(abs(hq.y), no_grass.w);
	// Höhe: Wiese höher, an Rändern (Erde/Ufer) kurz, weit weg leicht kleiner
	// kurzer Rasen (≈15 cm) und hohe Wiesen (≈65 cm) in großen Flecken
	float meadow = smoothstep(0.45, 0.68, n3);
	float tall = mix(0.55, 2.2, meadow) * mix(0.8, 1.2, r4);
	tall *= mix(0.35, 1.0, smoothstep(0.15, 0.7, gr));
	tall *= mix(1.0, 0.6, comic) * mix(1.0, mix(0.75, 1.4, smoothstep(0.55, 0.8, n3)), look2 * comic);   // v2: trockene Stellen hohes Gras, sonst kurz   // Comic: kurzer Rasen, ruhiger Boden wie in den Vorlagen
	float thin = smoothstep(0.6, 0.78, textureLod(patch_noise, p * 0.031 + vec2(0.6, 0.2), 0.0).r);   // wie terrain: dort ragen Strohbüschel aus dem Schnee
	tall *= alive * (1.0 - season_snow * mix(0.75, mix(0.92, 0.4, thin), look2));
	th = clamp(VERTEX.y / 0.3, 0.0, 1.0);
	float ang = r1 * 6.2831;
	mat2 R = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang)));
	vec3 v = VERTEX; v.xz = R * v.xz; v.x *= wscale; v.z *= wscale; v.y *= tall;
	v *= step(0.5, alive);   // ausgeblendete Halme ganz einklappen (sonst lagen flache dunkle Blätter am Boden → schwarze Flecken im Schatten)
	// Wind: Böen laufen in Windrichtung über die Wiese; hohes Gras wogt kräftig, kurzer Rasen zittert nur
	float g = sin(TIME * 1.3 - p.x * 0.11 - p.y * 0.06 + n * 3.0) * 0.5 + 0.5;
	g = g * g;
	float flut = sin(TIME * 3.1 + p.x * 1.7 + p.y * 1.3) * 0.25;
	float amp = tall * tall * 0.05 * wind;
	vec2 wd = normalize(vec2(1.0, 0.55));
	v.xz += wd * (g * 1.1 + 0.25 + flut) * th * th * amp;
	VERTEX = v + vec3(p.x - o.x, y - o.y - 0.02, p.y - o.z);
	// Farbe passend zum Boden darunter (gleiche Palette wie terrain.gdshader): tiefes Grün, frisches Grün, trockene Flecken
	vec3 cg = mix(vec3(0.13, 0.31, 0.09), vec3(0.33, 0.50, 0.14), smoothstep(0.25, 0.8, n2));
	cg = mix(cg, vec3(0.58, 0.55, 0.27), smoothstep(0.6, 0.85, n3) * 0.35);
	vec3 cc = mix(vec3(0.40, 0.55, 0.22), vec3(0.56, 0.66, 0.28), smoothstep(0.25, 0.8, n2));
	cc = mix(cc, vec3(0.62, 0.72, 0.48), smoothstep(0.6, 0.85, n3) * 0.35);
	if (look2 > 0.5) { cc = mix(vec3(0.33, 0.50, 0.18), vec3(0.50, 0.61, 0.25), smoothstep(0.25, 0.8, n2)); cc = mix(cc, vec3(0.62, 0.58, 0.32), smoothstep(0.55, 0.8, n3) * 0.45); cc = mix(cc, vec3(0.42, 0.42, 0.22), smoothstep(0.6, 0.7, bq) * 0.45); cc *= mix(0.9, 1.1, textureLod(patch_noise, p * 0.0023 + vec2(0.8, 0.1), 0.0).r); cc = mix(cc, cc * vec3(1.1, 1.0, 0.75), season_summer * 0.55); }   // v2: wie Gelände
	cg = mix(cg, cc, comic);
	cg = mix(cg, vec3(0.62, 0.5, 0.16), season_autumn * 0.6);
	cg = mix(cg, mix(vec3(0.78, 0.81, 0.86), vec3(0.6, 0.53, 0.36), look2) / max(gbri, 1.0), season_snow * 0.8);   // v2: trockenes Stroh statt weißer Halme
	gcol = cg * mix(0.9, 1.1, r2);
	// Windwellen, die als hellerer Schimmer über die Wiese laufen
	gust = smoothstep(0.55, 1.0, sin(TIME * 0.9 - p.x * 0.09 - p.y * 0.05 + n * 4.0) * 0.5 + 0.5);
	gn = nrm;
	NORMAL = normalize(mix(nrm, NORMAL, 0.25));
}
void fragment(){
	CLOUD_FRAG
	// Wurzel = Bodenfarbe (kein sichtbarer Teppich-Rand), Spitzen heller und wärmer, Windwellen als Schimmer
	vec3 root = gcol * mix(0.8, 0.94, comic);
	vec3 tip = gcol * 1.16 + vec3(0.035, 0.03, 0.0) * (1.0 - comic);
	vec3 c = mix(root, tip, smoothstep(0.05, 1.0, th));
	c = mix(c, c * 1.18 + vec3(0.03, 0.035, 0.02), gust * th * 0.8);
	c = mix(vec3(dot(c, vec3(0.333))), c, 1.0 - desat * (1.0 - look2));
	c = mix(vec3(dot(c, vec3(0.333))), c, gsat) * gbri * gtint;
	ALBEDO = pow(c * lift, vec3(2.2));
	AO = mix(0.55, 1.0, th); AO_LIGHT_AFFECT = 0.15;
	ROUGHNESS = 0.82; SPECULAR = 0.3;
	
}
