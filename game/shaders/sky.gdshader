shader_type sky;
uniform float flash = 0.0;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fb(vec2 p){float a=.5,s=0.0;for(int i=0;i<5;i++){s+=a*n(p);p=p*2.03+17.0;a*=.5;}return s;}
void sky(){
	vec3 d=EYEDIR; float up=max(d.y,0.0); vec2 u=d.xz/(up+.16)*1.3; float t=TIME*.03;
	float c=fb(u+vec2(t,t*.4)+fb(u*1.7-t)*.9); float moon=pow(max(dot(d,normalize(vec3(-.5,.42,-.8))),0.0),14.0);
	vec3 col=mix(vec3(.012,.018,.030),vec3(.050,.066,.094),smoothstep(.3,.85,c))+vec3(.10,.13,.17)*moon*smoothstep(.75,.3,c);
	col+=vec3(.55,.66,.95)*flash*pow(smoothstep(.25,.9,c),1.4)*(.35+.9*fb(u*.5+3.0));
	col=mix(vec3(.020,.028,.040)+vec3(.12,.15,.2)*flash,col,smoothstep(0.0,.22,d.y)); COLOR=col;
}
