shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Fensterscheibe: nah durchsichtig, ab 9 m bis 19 m weich in die dichte Fern-Scheibe (house.glow) übergehend, damit nachts nichts springt
uniform vec4 nah : source_color = vec4(0.74, 0.86, 0.95, 0.16);
uniform vec3 fern = vec3(0.02, 0.012, 0.007);
varying float d;
void vertex() { d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); }
void fragment() {
	float k = smoothstep(9.0, 19.0, d);
	ALBEDO = mix(nah.rgb, fern, k); ALPHA = mix(nah.a, 1.0, k);
}
