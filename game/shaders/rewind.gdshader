shader_type canvas_item;
uniform sampler2D screen:hint_screen_texture,filter_linear; uniform float k=0.0; uniform float hurt=0.0; uniform float rec=0.0; uniform float focus=0.0;
float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5);}
void fragment(){
	vec2 u=SCREEN_UV;float b=floor(u.y*46.0);float j=(h(vec2(b,floor(TIME*22.0)))-.5)*.10*k;float bar=smoothstep(.05,.0,abs(fract(u.y*1.0-TIME*1.7)-.5))*k;u.x+=j+bar*.06;
	vec3 c=vec3(texture(screen,u+vec2(.006*k,0)).r,texture(screen,u).g,texture(screen,u-vec2(.006*k,0)).b);
	c=mix(c,vec3(dot(c,vec3(.3,.59,.11))),k*.7);c+=(h(u*vec2(900,700)+TIME)-.5)*(.22*k+.028);c+=bar*.25;c*=1.0-.13*k*step(.5,fract(FRAGCOORD.y*.25));
	vec2 v=SCREEN_UV-.5;float d=dot(v,v);if(focus>0.0){vec2 q=v*.015*focus*smoothstep(.0625,.16,d);c.r=mix(c.r,texture(screen,SCREEN_UV-q).r,focus);c.b=mix(c.b,texture(screen,SCREEN_UV+q).b,focus);c=mix(c,vec3(dot(c,vec3(.3,.59,.11)))*vec3(1.10,.95,.92),.55*focus);c*=1.0-1.3*d*focus;}c*=1.0-d*.85;c=mix(c,vec3(.45,.01,.0),min(hurt*smoothstep(.07,.40,d),.62));COLOR=vec4(c,1.0);
}
