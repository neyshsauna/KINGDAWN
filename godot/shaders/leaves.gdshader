// Blätter/Gras/Blumen der Quaternius-Modelle: Textur mit Alpha, Wind über Vertexfarbe Rot (wie im Original-Kit), Gegenlicht
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float wind = 1.0;
uniform float sway = 0.12;
uniform vec3 tint : source_color = vec3(1.0);
void vertex(){
	vec3 w=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
	float k=COLOR.r*wind;
	float t=TIME*1.6+w.x*0.21+w.z*0.17;
	VERTEX.x+=sin(t)*sway*k+sin(t*2.3+VERTEX.y)*sway*0.35*k;
	VERTEX.z+=cos(t*0.8)*sway*0.6*k;
}
void fragment(){
	vec4 c=texture(tex,UV);
	ALBEDO=c.rgb*tint; ALPHA=c.a; ALPHA_SCISSOR_THRESHOLD=0.45;
	ROUGHNESS=0.85; SPECULAR=0.2;
	BACKLIGHT=c.rgb*0.45;
}
