shader_type spatial;
// Station monitor: a voice trace crawling over a graticule. seed picks the picture.
render_mode unshaded,shadows_disabled;
uniform vec3 col:source_color=vec3(.25,1.0,.55); uniform float e=1.3; uniform float seed=0.0; uniform float on=1.0;
float h(float x){return fract(sin(x*91.7)*43758.5);}
void fragment(){
	vec2 u=UV; float t=TIME*(.6+.3*h(seed)); float a=0.0; float k=floor(mod(seed,3.0));
	if(k<1.0){float x=u.x*9.0+t; float amp=.05+.33*pow(abs(sin(x*.7+seed)*sin(x*1.9)),2.0); float y=.5+amp*sin(x*31.0)*sin(x*7.3); a=smoothstep(.030,.0,abs(u.y-y))+smoothstep(.12,.0,abs(u.y-y))*.25;}
	else if(k<2.0){float c=floor(u.x*22.0); float v=.12+.75*abs(sin(c*1.7+t*2.1+seed)*sin(c*.63-t*1.3)); a=step(1.0-u.y,v)*step(.22,fract(u.x*22.0))*step(.25,fract(u.y*18.0))*.75;}
	else{float r=floor(u.y*15.0+floor(t*2.0)); float w=.2+.7*h(r+seed); a=step(u.x,w)*step(.06,u.x)*step(.35,fract(u.y*15.0+floor(t*2.0)))*step(.3,h(floor(u.x*38.0)+r*7.0))*.7;}
	vec2 g=abs(fract(u*vec2(8.0,6.0))-.5); a+=.07*step(.47,max(g.x,g.y)); a+=.035; a*=.80+.20*sin(u.y*340.0); a*=smoothstep(0.0,.04,u.x)*smoothstep(1.0,.96,u.x)*smoothstep(0.0,.05,u.y)*smoothstep(1.0,.95,u.y);
	ALBEDO=mix(vec3(.004),col*e*a,on);
}
