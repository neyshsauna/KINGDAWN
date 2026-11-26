// Wasser: halbtransparent, Tiefe → Farbe (wenn Tiefenpuffer da), Wellen-Normalen, Glanz, Uferschaum
shader_type spatial;
render_mode cull_disabled, depth_draw_always;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D wave_noise : repeat_enable;
uniform vec3 shallow : source_color = vec3(0.20,0.78,0.70);
uniform vec3 deep : source_color = vec3(0.03,0.30,0.45);
varying vec3 wp;
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
	vec2 a=wp.xz*0.05+vec2(TIME*0.012,TIME*0.008), b=wp.xz*0.09-vec2(TIME*0.01,-TIME*0.015);
	vec3 n1=texture(wave_noise,a).rgb, n2=texture(wave_noise,b).rgb;
	NORMAL_MAP=normalize(mix(vec3(0.5,0.5,1.0),(n1+n2)*0.5,0.55));
	float d=texture(depth_tex,SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float nz=d*2.0-1.0;
#else
	float nz=d;
#endif
	vec4 up=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.0-1.0,nz,1.0); up.xyz/=up.w;
	float th=VERTEX.z-up.z; if(d>=0.99999||d<=0.0) th=8.0;
	float dep=clamp(th*0.3,0.0,1.0);
	float foam=smoothstep(0.25,0.0,th+(n1.r-0.5)*0.2);
	ALBEDO=mix(shallow,deep,dep)*mix(0.9,1.1,n2.g)+foam*0.75;
	EMISSION=shallow*0.12*(1.0-dep);
	ALPHA=clamp(0.55+dep*0.4+foam,0.0,1.0);
	ROUGHNESS=0.05; SPECULAR=0.7;
}
