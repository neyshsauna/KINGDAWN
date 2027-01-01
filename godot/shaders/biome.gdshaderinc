// Biome (27.12.): Bodenfarben für Schneeland, Wüste und Dschungel. Wird von scripts/biome.gd in vox_ground.gdshader eingehängt
// (die Grundfarben dort bleiben unverändert). biome_map: R = Schneeland, G = Wüste, B = Dschungel. Übergang blockweise ausgefranst.
uniform sampler2D biome_map : filter_linear, repeat_disable;
vec3 biome_w(vec2 xz, float size, float jit, float gross) {
	vec3 w = texture(biome_map, xz / size + 0.5).rgb;
	return step(vec3(0.5), w + (jit - 0.5) * 0.07 + (gross - 0.5) * 0.35);   // 01.01.: Block-Zufall klein (0,22 gab ein breites Schachbrett aus weißen und grünen Blöcken)
}
// Schneerand: vor der Schneegrenze pixelweise angeschneit (feines Korn statt ganzer Blöcke), zur Grenze hin dichter
float biome_staub(vec2 xz, float size, float korn, float gross) {
	float r = texture(biome_map, xz / size + 0.5).r + (gross - 0.5) * 0.35;
	return step(korn, smoothstep(0.3, 0.5, r) * 0.85);
}
vec3 biome_boden(vec3 base, vec3 bw, bool top, bool weg, bool strand, bool steil, bool erde, float block, float korn, float tiefe, float gross) {
	if (bw.g > 0.5) {
		vec3 sand = mix(vec3(0.76, 0.64, 0.42), vec3(0.80, 0.70, 0.49), gross) * mix(0.95, 1.04, block);
		vec3 fels = mix(vec3(0.70, 0.50, 0.33), vec3(0.78, 0.60, 0.41), block);   // Sandstein
		if (top) base = weg ? vec3(0.68, 0.54, 0.36) * mix(0.92, 1.05, block) : (steil ? fels : sand);
		else base = tiefe > 1.5 + block ? fels * (mod(floor(tiefe), 3.0) < 1.0 ? 0.88 : 1.0) : sand * 0.93;
		return base * mix(0.94, 1.05, korn);
	}
	if (bw.r > 0.5 && !top)   // Schneeland: Stufenkanten verschneit statt grün, darunter grauer Fels
		return (tiefe < 1.0 ? vec3(0.74, 0.77, 0.82) : vec3(0.52, 0.53, 0.56)) * mix(0.92, 1.05, block) * mix(0.95, 1.04, korn);
	if (bw.b > 0.5 && !weg && !strand && !erde) return base * vec3(0.66, 0.90, 0.62);
	return base;
}
