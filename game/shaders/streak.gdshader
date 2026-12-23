shader_type spatial;
// The long smear of a lamp in wet ground: a flat quad laid where the mirror image would be, always pointing at the eye.
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform sampler2D noise:filter_linear_mipmap,repeat_enable; uniform vec3 col:source_color=vec3(1.0,.7,.4); uniform float strength=.4; uniform float high=5.7; uniform float ground=0.0; uniform float wide=.55;
varying vec3 w; varying float f;
void vertex(){
	vec3 L=MODEL_MATRIX[3].xyz; vec3 C=INV_VIEW_MATRIX[3].xyz; float eye=max(C.y-ground,.3); vec2 to=C.xz-L.xz; float d=max(length(to),.001); vec2 dir=to/d; float k=high/(high+eye); vec2 m=L.xz+to*k;
	float len=clamp(d*.42,1.2,11.0); float wd=wide*(1.0+d*.035); vec2 p=m+dir*(UV.y-.5)*len+vec2(-dir.y,dir.x)*(UV.x-.5)*wd*2.0;
	w=vec3(p.x,ground+.022,p.y); f=smoothstep(2.0,6.0,d)*smoothstep(75.0,30.0,d); VERTEX=(VIEW_MATRIX*vec4(w,1.0)).xyz; POSITION=PROJECTION_MATRIX*vec4(VERTEX,1.0); POSITION.z+=.00002*POSITION.w;
}
void fragment(){
	vec2 q=UV*2.0-1.0; float a=exp(-q.x*q.x*5.5)*pow(max(1.0-q.y*q.y,0.0),1.6); float r=texture(noise,w.xz*vec2(.9)+vec2(0,TIME*.02)).r; float br=smoothstep(.32,.62,r+.10*sin(w.x*21.0+TIME*4.0)*sin(w.z*17.0-TIME*3.0));
	float n1=texture(noise,w.xz*.035).r,n2=texture(noise,w.xz*.11+.3).r; float pud=smoothstep(.50,.62,n1*.65+n2*.35); ALBEDO=col*strength*a*f*mix(.22+.45*br,1.5,pud);
}
