shader_type spatial;
// Obst: wächst im Sommer grün heran, färbt sich zum Herbst, ist im Winter/Frühling weg (Blüte übernimmt der Blätter-Shader)
global uniform float season_spring;
global uniform float season_summer;
global uniform float season_autumn;
global uniform float gsat;
uniform vec3 ripe_col : source_color = vec3(0.8, 0.1, 0.07);
uniform bool early = false;   // Kirschen: wachsen im Frühling, reif im Sommer, im Herbst weg
varying float stem;
varying float hl;
void vertex(){
	float grow = early ? clamp(season_spring * 0.5 + season_summer, 0.0, 1.0) : clamp(season_summer * 0.7 + season_autumn, 0.0, 1.0);
	VERTEX *= grow;
	stem = UV.x;
	hl = VERTEX.y;
}
void fragment(){
	float ripe = early ? season_summer : clamp(season_autumn * 1.1 - 0.05, 0.0, 1.0);
	vec3 green = vec3(0.62, 0.78, 0.26);   // hellgrün: hebt sich vom Laub ab
	vec3 c = mix(green, ripe_col, ripe);
	c = mix(c, c * 1.25 + vec3(0.04, 0.03, 0.0), smoothstep(0.0, 0.06, hl) * 0.5);   // Sonnenseite oben heller
	c = mix(c, vec3(0.3, 0.22, 0.1), stem);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, mix(1.0, 1.0 / max(gsat, 0.3), 0.3));   // im Web gegen die Entsättigung etwas kräftiger
	ALBEDO = c;
	ROUGHNESS = mix(0.35, 0.9, stem);
	SPECULAR = 0.6;
}
