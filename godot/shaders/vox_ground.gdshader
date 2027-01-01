// Würfelgelände (26.12.): 0,5-m-Blöcke mit 8×8-Pixelflächen, Farben je Block leicht verschieden (alles selbst erzeugt, keine fremde Textur)
// Oben Gras / Weg / Sand / Fels / Schnee, Seiten Erde mit grünem Grasrand, tiefer Stein. UV2.x = Absturz zum tiefsten Nachbarn (Blöcke), UV2.y = Tiefe unter der Oberkante (Blöcke)
shader_type spatial;
#include "res://shaders/paint.gdshaderinc"
uniform sampler2D patch_noise : repeat_enable;
uniform float water_h = 0.0;
uniform sampler2D road_mask : filter_linear;
uniform float world_size = 320.0;
global uniform float season_autumn;
global uniform float season_snow;
global uniform float season_summer;
global uniform float gsat;
global uniform float gbri;
global uniform vec3 gtint;
const float VX = 0.5;
varying vec3 wp;
varying vec3 wn;
varying vec2 info;
varying float ao;
void vertex(){
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; info = UV2; ao = COLOR.r;
}
float hash2(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hash3(vec3 p){ return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void fragment(){
	CLOUD_FRAG
	bool top = wn.y > 0.5;
	vec3 inw = wp - wn * 0.01;                                // Punkt sicher im Block
	vec3 cell = floor(inw / VX);                              // Block
	float bj = hash3(cell);                                   // Farbzufall je Block
	// 8×8 Pixel je Blockfläche
	vec2 fuv = top ? inw.xz : (abs(wn.x) > 0.5 ? inw.zy : inw.xy);
	vec2 pix = floor(fuv / VX * 8.0);
	float pj = hash3(vec3(pix, top ? cell.y * 7.0 : dot(cell.xz, vec2(3.0, 5.0))));
	vec2 pin = fract(fuv / VX);                               // Lage im Block 0..1
	float n = texture(patch_noise, cell.xz * VX * 0.006).r;   // große Flecken (Wiesen, Erde)
	float n2 = texture(patch_noise, cell.xz * VX * 0.031 + vec2(0.3, 0.7)).r;
	float topy = top ? wp.y : wp.y + info.y * VX;             // Höhe der Oberkante dieses Blockstapels
	float sand = step(topy - water_h, 0.75 + n2 * 0.5);
	float steep = step(2.0, info.x);
	float road = texture(road_mask, (cell.xz * VX + VX * 0.5 + world_size * 0.5) / world_size).r;
	road = step(0.45, road + (bj - 0.5) * 0.25);              // Weg blockweise, Rand leicht ausgefranst
	// Grundfarben (sRGB)
	vec3 grass = mix(vec3(0.32, 0.48, 0.19), vec3(0.42, 0.55, 0.22), n) * mix(0.97, 1.03, bj);
	grass = mix(grass, grass * vec3(1.12, 1.0, 0.7), season_summer * 0.5);
	grass = mix(grass, vec3(0.5, 0.47, 0.2) * mix(0.85, 1.1, n2), season_autumn * 0.4);   // Herbst: olivbraun statt Senfgelb
	vec3 dirt = vec3(0.47, 0.34, 0.22) * mix(0.96, 1.04, bj);
	vec3 stone = vec3(0.50, 0.50, 0.50) * mix(0.85, 1.1, bj);
	vec3 sandc = vec3(0.8, 0.72, 0.52) * mix(0.92, 1.05, bj);
	vec3 path = vec3(0.58, 0.46, 0.31) * mix(0.9, 1.06, bj);
	vec3 base;
	if (top) {
		base = grass;
		if (n > 0.7 && n2 > 0.55) base = mix(grass, dirt, 0.65);          // kahle Stellen
		if (steep > 0.5) base = stone;
		if (sand > 0.5) base = sandc;
		if (road > 0.5 && sand < 0.5) base = path;
		base *= mix(0.9, 1.08, pj);                                       // Pixelkörnung
	} else {
		float d = info.y;                                                // Blöcke unter der Kante
		base = d > 2.0 + bj * 1.5 ? stone : dirt;
		if (sand > 0.5) base = sandc * 0.95;
		bool grassy = sand < 0.5 && steep < 0.5 && road < 0.5;
		// 1-Block-Stufen ganz grün (sonst zieht jede Stufe eine braune Linie übers Land), höhere Kanten mit gezacktem Grasüberhang
		if (grassy && info.x <= 1.01) base = grass * mix(0.9, 0.97, pj);
		else if (grassy && d < 1.0 && floor(d * 8.0) < 1.0 + floor(pj * 2.5)) base = grass * 0.95;
		base *= mix(0.86, 1.06, pj);
	}
	// Schnee: oben weiß, an den Seiten ein Schneerand
	float snow = season_snow * smoothstep(-0.2, 0.4, topy - water_h);
	vec3 snc = vec3(0.73, 0.76, 0.81) * mix(0.88, 1.04, pj) * mix(0.96, 1.02, bj);   // 01.01.: nicht reinweiß (in der Sonne ausgebrannt, ohne Struktur), Körnung sichtbar
	if (top) base = mix(base, snc, snow * (road > 0.5 ? 0.6 : 1.0));
	else if (info.y < 0.25) base = mix(base, snc, snow);
	// keine Kantenabdunklung: Flächen gehen nahtlos ineinander über (27.12. Besitzer: Umrandung stört), Stufen liest man über Licht/Schatten
	base = mix(vec3(dot(base, vec3(0.333))), base, gsat) * gbri * gtint;
	ALBEDO = pow(max(base, vec3(0.0)), vec3(2.2)) * ao;   // Kehlen-AO am Fuß von Stufen
	ROUGHNESS = 0.95 - snow * 0.25; SPECULAR = 0.25;
}
