// Himmel: Verlauf + Sonne + ziehende Wolken, Tag/Nacht über Sonnenstand
shader_type sky;
uniform sampler2D cloud_noise : repeat_enable;
void sky(){
	vec3 sd=LIGHT0_DIRECTION; float day=smoothstep(-0.15,0.25,sd.y);
	float y=max(EYEDIR.y,0.0);
	vec3 zen=mix(vec3(0.02,0.03,0.08),vec3(0.22,0.45,0.85),day), hor=mix(vec3(0.06,0.07,0.13),vec3(0.70,0.82,0.95),day);
	float dusk=(1.0-abs(sd.y-0.05)*4.0); dusk=clamp(dusk,0.0,1.0);
	hor=mix(hor,vec3(1.0,0.55,0.3),dusk*0.7*pow(max(dot(normalize(EYEDIR.xz+1e-4),normalize(sd.xz+1e-4)),0.0),2.0));
	vec3 c=mix(hor,zen,pow(y,0.55));
	if(EYEDIR.y<0.0) c=mix(hor*0.85,vec3(0.25,0.3,0.25)*day+0.02,clamp(-EYEDIR.y*3.0,0.0,1.0));
	float sun=pow(max(dot(EYEDIR,sd),0.0),900.0)*8.0+pow(max(dot(EYEDIR,sd),0.0),12.0)*0.25*day;
	c+=vec3(1.0,0.9,0.7)*sun;
	if(EYEDIR.y>0.0){ vec2 p=EYEDIR.xz/(EYEDIR.y+0.15); float cl=texture(cloud_noise,p*0.25+vec2(TIME*0.004,0.0)).r*0.65+texture(cloud_noise,p*0.6-vec2(0.0,TIME*0.003)).r*0.35; cl=smoothstep(0.48,0.75,cl)*smoothstep(0.0,0.15,EYEDIR.y);
		vec3 cc=mix(vec3(0.1,0.1,0.15),mix(vec3(1.0,0.75,0.6),vec3(1.0),day),max(day,dusk*0.6)); c=mix(c,cc,cl*0.9); }
	if(day<0.5){ float st=step(0.9985,fract(sin(dot(floor(EYEDIR*400.0),vec3(12.9898,78.233,45.164)))*43758.5453)); c+=st*(1.0-day*2.0)*y; }
	COLOR=c;
}
