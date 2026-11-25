// Grasbüschel: Farbverlauf unten dunkel → Spitze hell, Wind
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform vec3 base_col : source_color = vec3(0.16,0.32,0.07);
uniform vec3 tip_col : source_color = vec3(0.50,0.66,0.20);
uniform float wind = 1.0;
varying float h;
void vertex(){
	h=clamp(VERTEX.y/0.55,0.0,1.0);
	vec3 w=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
	float s=sin(TIME*1.8+w.x*0.35+w.z*0.21)*0.6+sin(TIME*3.1+w.x*1.3)*0.25;
	VERTEX.x+=s*h*h*0.22*wind; VERTEX.z+=cos(TIME*1.3+w.z*0.4)*h*h*0.1*wind;
	NORMAL=vec3(0.0,1.0,0.0);
}
void fragment(){
	vec3 c=mix(base_col,tip_col,h)*mix(0.85,1.15,COLOR.r);
	ALBEDO=c; ROUGHNESS=0.85; SPECULAR=0.2;
	BACKLIGHT=vec3(0.35,0.45,0.1)*h;
}
