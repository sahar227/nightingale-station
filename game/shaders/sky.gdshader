shader_type sky;
// Storm sky: torn cloud deck lit by a hidden moon, a pale band of weather on the horizon, a few far lights on the mainland.
uniform float flash = 0.0;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fb(vec2 p){float a=.5,s=0.0;for(int i=0;i<5;i++){s+=a*n(p);p=p*2.03+17.0;a*=.5;}return s;}
void sky(){
	vec3 d=EYEDIR; float up=max(d.y,0.0); vec2 u=d.xz/(up+.14)*1.15; float t=TIME*.03;
	float w=fb(u*1.7-t); float c=fb(u+vec2(t,t*.4)+w*.9); float c2=fb(u*2.3+vec2(t*1.6,-t)+c*1.4);
	float md=max(dot(d,normalize(vec3(-.42,.40,-.82))),0.0); float glow=pow(md,9.0); float core=pow(md,90.0);
	float thin=smoothstep(.74,.34,c); float edge=smoothstep(.30,.52,c)*smoothstep(.74,.52,c);
	vec3 col=mix(vec3(.034,.050,.078),vec3(.082,.112,.156),smoothstep(.28,.84,c)*(.55+.75*c2));
	col+=vec3(.17,.23,.31)*glow*(thin*.8+edge*.9)+vec3(.75,.88,1.0)*core*thin*thin*1.1;
	col+=vec3(.55,.66,.95)*flash*pow(smoothstep(.25,.9,c),1.4)*(.35+.9*fb(u*.5+3.0));
	float az=atan(d.x,-d.z); vec3 hor=vec3(.060,.088,.122)*(.85+.5*n(vec2(az*3.0,TIME*.02)))+vec3(.055,.050,.040)*smoothstep(1.3,.2,abs(abs(az)-1.45));
	col=mix(hor+vec3(.12,.15,.2)*flash,col,smoothstep(-.02,.26,d.y+.03*c));
	float cell=az*95.0; float lit=step(.80,h(vec2(floor(cell),3.0)))*smoothstep(.55,.15,abs(abs(az)-1.45))*smoothstep(.32,.05,abs(fract(cell)-.5))*smoothstep(.0035,.0,abs(d.y-.012-.006*h(vec2(floor(cell),8.0))));
	col+=mix(vec3(1.0,.62,.28),vec3(.75,.9,1.0),step(.7,h(vec2(floor(cell),5.0))))*lit*.9*(.8+.2*sin(TIME*3.0+cell));
	COLOR=col;
}
