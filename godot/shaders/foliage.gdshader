// Baumkronen: weiche Blob-Form, Farbe von innen dunkel nach außen hell, leichtes Wiegen
shader_type spatial;
render_mode diffuse_lambert_wrap;
uniform vec3 dark : source_color = vec3(0.10,0.28,0.08);
uniform vec3 light : source_color = vec3(0.42,0.62,0.18);
uniform sampler2D patch_noise : repeat_enable;
varying vec3 lp;
void vertex(){
	lp=VERTEX;
	vec3 w=(MODEL_MATRIX*vec4(0.0,0.0,0.0,1.0)).xyz;
	float s=sin(TIME*1.1+w.x*0.2+w.z*0.17)*0.05*max(VERTEX.y-1.5,0.0);
	VERTEX.x+=s; VERTEX.z+=s*0.6;
}
void fragment(){
	float n=texture(patch_noise,(lp.xz+lp.y)*0.35).r;
	float up=clamp(dot(NORMAL,(VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz)*0.5+0.5,0.0,1.0);
	ALBEDO=mix(dark,light,clamp(up*0.8+n*0.5-0.15,0.0,1.0));
	ROUGHNESS=0.9; SPECULAR=0.15;
	BACKLIGHT=vec3(0.25,0.35,0.08);
}
