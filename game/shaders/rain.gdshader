shader_type spatial;
// Browser rain: every streak is a quad moved in the vertex shader inside a box that follows the camera.
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform vec3 eye; uniform float flash=0.0; varying float a;
const vec3 BOX=vec3(26.0,13.0,26.0);
void vertex(){
	vec3 s=VERTEX; vec3 v=vec3(2.6,-19.0,.9)*(.88+.24*fract(s.x*91.7)); vec3 p=s*BOX+v*TIME; p=mod(p-eye+BOX*.5,BOX)-BOX*.5+eye;
	vec3 to=CAMERA_POSITION_WORLD-p; float d=length(to); vec3 dir=normalize(v); float w=max(.0055,d*.0011);
	p+=dir*(UV.y-.5)*.46+normalize(cross(dir,to))*(UV.x-.5)*w; a=smoothstep(.8,2.6,d)*(1.0-smoothstep(9.0,13.0,d))*(.0055/w);
	VERTEX=(VIEW_MATRIX*vec4(p,1.0)).xyz; POSITION=PROJECTION_MATRIX*vec4(VERTEX,1.0);
}
void fragment(){ALBEDO=vec3(.42,.52,.70)*(.16+flash*1.2)*a*(1.0-abs(UV.y*2.0-1.0));}
