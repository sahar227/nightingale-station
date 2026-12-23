shader_type spatial;
// World-projected ground and wall surface: puddles + rain ripples on floors, streaks + rising damp on walls.
uniform sampler2D alb:source_color,filter_linear_mipmap_anisotropic; uniform sampler2D nrm:hint_normal,filter_linear_mipmap_anisotropic; uniform sampler2D rgh:filter_linear_mipmap_anisotropic; uniform sampler2D noise:filter_linear_mipmap,repeat_enable;
uniform vec3 tint:source_color=vec3(.4); uniform float scale=.25; uniform float puddle=.5; uniform float rmul=.62; uniform float streak=1.0; uniform float nd=1.0; varying vec3 w; varying vec3 gn; uniform vec3 sky_h:source_color=vec3(.36,.44,.52); uniform float refl=1.0; uniform float dirt=1.0;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;gn=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz);}
vec2 h2(vec2 p){return fract(sin(vec2(dot(p,vec2(127.1,311.7)),dot(p,vec2(269.5,183.3))))*43758.5);}
vec2 rip(vec2 p,float s){vec2 i=floor(p*s),f=fract(p*s)-.5;vec2 r=h2(i);float t=fract(TIME*1.1+r.x*7.0);vec2 o=f-(r-.5)*.5;float d=length(o);float a=sin((d-t*.5)*46.0)*smoothstep(.12,0.0,abs(d-t*.5))*(1.0-t);return normalize(o+1e-4)*a;}
void fragment(){
	float fl=step(.6,abs(gn.y)); vec2 u=fl>.5?w.xz:(abs(gn.x)>.6?vec2(w.z,-w.y):vec2(w.x,-w.y));
	float n1=texture(noise,w.xz*.035+w.y*.021).r,n2=texture(noise,u*.11+.3).r,n3=texture(noise,u*.9).r; float m=n1*.65+n2*.35; float pe=m+(n3-.5)*.10+(texture(noise,u*2.6).r-.5)*.035; float p=puddle>0.0?smoothstep(.625-puddle*.16,.665-puddle*.12,pe)*step(.6,gn.y):0.0; float moist=puddle>0.0?smoothstep(.44-puddle*.10,.66-puddle*.14,pe)*step(.6,gn.y):0.0;
	vec3 t=mix(texture(alb,u*scale).rgb,texture(alb,u*scale*.37+.21).rgb,.35); float r=texture(rgh,u*scale).r;
	vec3 a=t*tint*mix(vec3(1.0),vec3((.62+.76*n1)*(.82+.36*n3)),dirt); float wall=1.0-fl; float s=smoothstep(.46,.78,texture(noise,vec2(u.x*.9,u.y*.045)).r*.7+texture(noise,vec2(u.x*3.7,u.y*.10)).r*.35)*wall*streak; float damp=smoothstep(1.1,.0,w.y+n2*.8-.3)*wall*streak;
	a*=1.0-.55*s; a=mix(a,a*vec3(.50,.56,.44),damp*.8); a*=1.0-.4*smoothstep(.55,.75,n2)*fl*.7*dirt; r=clamp(r*rmul*mix(.8,1.2,n2),.16,1.0); r=mix(r,r*.55,max(s*.6,damp));
	a*=mix(1.0,.66,moist); r=mix(r,r*.62,moist); ALBEDO=a*mix(1.0,.55,p); ROUGHNESS=mix(r,.09,p); SPECULAR=.5; vec3 nm=mix(texture(nrm,u*scale).xyz,texture(nrm,u*scale*.37+.21).xyz,.35); vec2 rr=p>0.01?(rip(w.xz,2.3)+rip(w.xz+7.7,3.1))*.5:vec2(0.0); NORMAL_MAP=mix(nm,vec3(.5+rr*.45,1.0),p); NORMAL_MAP_DEPTH=mix(nd*1.25,.6,p);
	float fr=pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),4.0); vec2 wob=texture(noise,w.xz*.35+TIME*.015).rg-.5; EMISSION=pow(sky_h,vec3(2.2))*refl*(p*(.05+fr*(.75+wob.x*.9))+moist*fr*.16);
}
