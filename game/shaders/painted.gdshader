shader_type spatial;
// Weathered industrial paint: base coat, sun-faded blotches, rust blooms with vertical runs, soot, rain film.
uniform sampler2D alb:source_color,filter_linear_mipmap_anisotropic; uniform sampler2D nrm:hint_normal,filter_linear_mipmap_anisotropic; uniform sampler2D rgh:filter_linear_mipmap_anisotropic; uniform sampler2D rust:source_color,filter_linear_mipmap_anisotropic; uniform sampler2D noise:filter_linear_mipmap,repeat_enable;
uniform vec3 tint:source_color=vec3(.4); uniform float amount=.5; uniform float scale=.5; uniform float gloss=.45; uniform float wet=1.0; uniform float metal=0.0;
varying vec3 w; varying vec3 wn; varying float seed;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;wn=normalize((MODEL_MATRIX*vec4(NORMAL,0.0)).xyz);seed=fract(dot(MODEL_MATRIX[3].xyz,vec3(.137,.271,.193)));}
void fragment(){
	vec2 u=UV+seed*7.3; float side=1.0-smoothstep(.5,.8,abs(wn.y)); vec3 t=texture(alb,u*scale).rgb; float l=dot(t,vec3(.333));
	float n1=texture(noise,u*.13).r,n2=texture(noise,u*.55).r,n3=texture(noise,u*2.7).r; float run=texture(noise,vec2(u.x*2.3,u.y*.09)).r;
	float rm=n1*.35+n2*.35+n3*.18+run*.24*side; float th=mix(.80,.50,amount); float rs=smoothstep(th,th+.05,rm); float halo=smoothstep(th-.10,th+.02,rm)-rs;
	vec3 a=tint*(.62+.62*n1)*(.72+.42*l); a=mix(a,a*vec3(.80,.50,.30),halo*.75); float soot=smoothstep(.50,.80,run)*.55*side; a*=1.0-soot; a*=1.0-.30*smoothstep(.5,.7,n3);
	vec3 rc=texture(rust,u*.8).rgb*vec3(.30,.235,.21); a=mix(a,rc,rs);
	float r=mix(gloss*(.7+.6*n2),.88,rs); float film=wet*(side*smoothstep(.40,.66,texture(noise,vec2(u.x*5.0,u.y*.35-TIME*.03)).r)*.6+(1.0-side)*.75); r=mix(r,.14,film*(1.0-rs*.5));
	ALBEDO=a; ROUGHNESS=clamp(r,.06,1.0); METALLIC=mix(metal,0.0,rs); SPECULAR=.5; NORMAL_MAP=mix(texture(nrm,u*scale).xyz,vec3(.5,.5,1.0),.35); NORMAL_MAP_DEPTH=mix(.7,1.6,rs);
}
