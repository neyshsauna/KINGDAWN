shader_type spatial;
// Schnee auf Dächern (Overlay): nur flache, nach oben zeigende Flächen oberhalb der Traufe (min_h über dem Haus-Ursprung)
render_mode blend_mix, depth_draw_never, cull_back;
global uniform float season_snow;
instance uniform float min_h = 3.0;
varying vec3 wn;
varying vec3 wp;
varying float rh;
varying float stufe;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rh = wp.y - NODE_POSITION_WORLD.y;
	stufe = abs(NORMAL.x);   // Dach fällt nach ±X: senkrechte Seiten der Dachstufen (Giebel zeigen nach ±Z und bleiben frei)
}
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float n = h21(floor(wp.xz * 4.0)) * 0.5 + h21(floor(wp.xz * 1.3)) * 0.5;
	float m = season_snow * max(smoothstep(0.3, 0.6, wn.y), step(0.9, stufe) * step(0.3, fract(rh * 4.0))) * step(min_h, rh);   // Würfeldach: Schnee hängt über die 0,25-m-Stufen, unten schaut ein Streifen Ziegel heraus
	m *= smoothstep(0.15, 0.45, n + season_snow * 0.35);
	ALBEDO = vec3(0.66, 0.69, 0.74);
	ROUGHNESS = 0.85;
	ALPHA = m;
}
