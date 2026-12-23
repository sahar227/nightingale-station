shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise:filter_linear_mipmap,repeat_enable; uniform vec3 deep:source_color=vec3(.008,.017,.022); uniform float waves=0.0; uniform float ripple=1.0; uniform float alpha=1.0; uniform vec3 sky_h:source_color=vec3(.36,.44,.52); uniform float refl=1.0; varying vec3 w;
float hh(vec2 p){return texture(noise,p*.012+TIME*.006).r*1.1+texture(noise,p*.031-TIME*.011).r*.5;}
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; if(waves>0.0){VERTEX.y+=(hh(w.xz)-.8)*waves;}}
vec2 h2(vec2 p){return fract(sin(vec2(dot(p,vec2(127.1,311.7)),dot(p,vec2(269.5,183.3))))*43758.5);}
vec2 rip(vec2 p,float s){vec2 i=floor(p*s),f=fract(p*s)-.5;vec2 r=h2(i);float t=fract(TIME*1.2+r.x*7.0);vec2 o=f-(r-.5)*.5;float d=length(o);return normalize(o+1e-4)*sin((d-t*.5)*46.0)*smoothstep(.12,0.0,abs(d-t*.5))*(1.0-t);}
void fragment(){
	float e=.12;vec2 q=w.xz*(waves>0.0?1.0:6.0);float a=hh(q),b=hh(q+vec2(e*8.0,0)),c=hh(q+vec2(0,e*8.0));vec2 g=vec2(a-b,a-c)*(waves>0.0?1.7:.30);
	float dist=length(VERTEX);vec2 r=(rip(w.xz,2.1)+rip(w.xz+4.2,2.9))*.35*ripple*smoothstep(22.0,4.0,dist);
	NORMAL_MAP=vec3(.5+g+r,1.0);NORMAL_MAP_DEPTH=1.0;ALBEDO=deep+(waves>0.0?vec3(.10,.12,.13)*smoothstep(1.02,1.16,a)*smoothstep(.45,.75,texture(noise,w.xz*.25+TIME*.01).r):vec3(0.0));ROUGHNESS=waves>0.0?mix(.16,.42,smoothstep(5.0,70.0,dist)):.17;SPECULAR=.3;
	vec3 V=normalize(VIEW);vec3 N=normalize((VIEW_MATRIX*vec4(normalize(vec3((g+r).x*1.4,1.0,(g+r).y*1.4)),0.0)).xyz);float fr=pow(1.0-clamp(dot(N,V),0.0,1.0),4.0);float band=texture(noise,w.xz*.045+TIME*.004).r;EMISSION=pow(sky_h,vec3(2.2))*refl*(.03+fr*(.35+.95*band));ALPHA=clamp(alpha+fr*.3,0.0,1.0);
}
