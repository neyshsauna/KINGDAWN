shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Fensterscheibe: nah durchsichtig, ab 9 m bis 19 m weich in die dichte Fern-Scheibe (house.glow) übergehend, damit nachts nichts springt.
// Glas spiegelt den Himmel (schräg stärker, Fresnel) und hat schräge Lichtstreifen – sonst wirkt das Fenster wie ein leeres Loch.
uniform vec4 nah : source_color = vec4(0.74, 0.86, 0.95, 0.16);
uniform vec3 fern = vec3(0.02, 0.012, 0.007);
varying float d;
varying vec3 wp;
void vertex() { d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float k = smoothstep(9.0, 19.0, d);
	float fr = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	float st = step(fract((wp.x + wp.z) * 1.1 + wp.y * 1.3), 0.08) * 0.22;   // Lichtstreifen
	vec3 glas = mix(nah.rgb * vec3(0.62, 0.7, 0.78), nah.rgb, fr) + st;
	ALBEDO = mix(glas, fern, k); ALPHA = mix(clamp(nah.a + 0.2 + fr * 0.35 + st, 0.0, 1.0), 1.0, k);
}
