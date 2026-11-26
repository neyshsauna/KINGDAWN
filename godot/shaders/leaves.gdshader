// Blätter/Gras/Blumen der Quaternius-Modelle: Textur mit Alpha, Wind über Vertexfarbe Rot (wie im Original-Kit), Gegenlicht
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/paint.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float wind = 1.0;
uniform float sway = 0.12;
uniform float lift = 1.0;
uniform vec3 tint : source_color = vec3(1.0);
varying float ly;
void vertex(){
	ly=VERTEX.y;
	vec3 w=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
	float k=COLOR.r*wind;
	float t=TIME*1.6+w.x*0.21+w.z*0.17;
	VERTEX.x+=sin(t)*sway*k+sin(t*2.3+VERTEX.y)*sway*0.35*k;
	VERTEX.z+=cos(t*0.8)*sway*0.6*k;
}
void fragment(){
	vec4 c=texture(tex,UV);
	vec3 a=c.rgb*tint; float l=dot(a,vec3(0.333)); a=mix(vec3(l),a,1.25);
	a*=mix(0.74,1.08,smoothstep(1.0,7.0,ly)*lift+(1.0-lift)*0.6);
	ALBEDO=a*vec3(1.02,1.04,0.92); ALPHA=c.a; ALPHA_SCISSOR_THRESHOLD=0.45;
	ROUGHNESS=0.85; SPECULAR=0.2;
}
