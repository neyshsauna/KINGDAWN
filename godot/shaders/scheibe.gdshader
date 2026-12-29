shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Fensterscheibe: nah klar durchsichtig (man sieht hinein und hinaus), nur im flachen Winkel ein leichter Himmelsschimmer (Fresnel).
// Ab 9 m bis 19 m weich in die dichte Fern-Scheibe (house.glow) übergehend, damit nachts nichts springt.
uniform vec4 nah : source_color = vec4(0.74, 0.86, 0.95, 0.16);
uniform vec3 fern = vec3(0.02, 0.012, 0.007);
varying float d;
void vertex() { d = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz); }
void fragment() {
	float k = smoothstep(9.0, 19.0, d);
	float fr = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = mix(mix(nah.rgb * 0.85, vec3(0.86, 0.92, 0.98), fr), fern, k);
	ALPHA = mix(0.06 + fr * 0.32, 1.0, k);
}
