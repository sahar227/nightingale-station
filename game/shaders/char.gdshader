shader_type spatial;
// Layered character surface. COLOR: r=occlusion g=1-edge wear b=1-cavity a=height (all baked in tools/rig.py)
uniform sampler2D alb:source_color,filter_linear_mipmap_anisotropic; uniform sampler2D nrm:hint_normal,filter_linear_mipmap_anisotropic; uniform sampler2D rgh:filter_linear_mipmap_anisotropic; uniform sampler2D noise:filter_linear_mipmap,repeat_enable;
uniform vec3 tint:source_color=vec3(.5); uniform float use_col=1.0; uniform float scale=4.0; uniform float rough=.8; uniform float metal=0.0; uniform float nscale=1.0; uniform vec3 wear_col:source_color=vec3(.6); uniform float wear=0.0; uniform float wear_metal=0.0; uniform vec3 grime_col:source_color=vec3(.035,.030,.022); uniform float grime=.6; uniform float coat=0.0; uniform float sheen=0.0; uniform float wet=.5; instance uniform float rim_e=0.0; uniform vec3 rim_col:source_color=vec3(.62,.80,1.0);
varying vec3 wn;
void vertex(){wn=(MODEL_MATRIX*vec4(NORMAL,0.0)).xyz;}
instance uniform float near_f=.95;
void fragment(){
	float nd=length(VERTEX); if(nd<near_f&&fract(52.9829189*fract(dot(floor(FRAGCOORD.xy),vec2(.06711056,.00583715))))>smoothstep(near_f*.42,near_f,nd)) discard;   // whoever stands in the lens dissolves
	vec2 u=UV*scale; float n1=texture(noise,UV*.9).r, n2=texture(noise,UV*vec2(3.1,.45)+.37).r, n3=texture(noise,UV*5.0).r;
	vec3 t=texture(alb,u).rgb; float l=dot(t,vec3(.333)); vec3 a=mix(vec3(mix(1.0,l*2.2,.35)),t*1.25,use_col)*tint; a*=.70+.62*n1; float r=clamp(texture(rgh,u).r*rough*(.78+.45*n2),.08,1.0); float m=metal;
	float w=smoothstep(.35,.95,(1.0-COLOR.g)*1.25+(n3-.5)*.8)*wear; a=mix(a,wear_col*(.7+.5*n3),w); m=mix(m,wear_metal,w); r=mix(r,.38,w);
	float g=clamp((1.0-COLOR.b)*1.1+smoothstep(.22,.02,COLOR.a)*(.45+n1)+smoothstep(.62,.85,n2)*.35,0.0,1.0)*grime; a=mix(a,grime_col,g*.75); r=mix(r,.82,g*.6); m*=1.0-g*.8;
	float up=smoothstep(.25,.95,normalize(wn).y); float beads=smoothstep(.60,.72,texture(noise,UV*22.0).r)*wet; r=mix(r,r*.55,clamp(up*wet+smoothstep(.55,.75,n2)*wet*.6,0.0,1.0)); a*=1.0-.22*wet*up;
	ALBEDO=a; ROUGHNESS=clamp(r,.07,1.0); METALLIC=m; SPECULAR=.5; AO=COLOR.r; AO_LIGHT_AFFECT=.55; NORMAL_MAP=texture(nrm,u).xyz; NORMAL_MAP_DEPTH=nscale*(1.0+beads*.8); CLEARCOAT=coat; CLEARCOAT_ROUGHNESS=.18+.25*n2; RIM=sheen; RIM_TINT=.6;
	vec3 V=normalize(VIEW); float fr=pow(1.0-clamp(dot(normalize(NORMAL),V),0.0,1.0),3.2); vec3 wv=(INV_VIEW_MATRIX*vec4(normalize(NORMAL),0.0)).xyz; EMISSION=rim_col*fr*rim_e*(.35+.65*clamp(wv.y+.35,0.0,1.0))*COLOR.r;
}
