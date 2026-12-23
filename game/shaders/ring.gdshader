shader_type spatial;
// A sound spreading over the ground: how far it carries, and who is inside it.
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform vec3 col:source_color=vec3(1.0,.66,.26); uniform float k=0.0; uniform float a=1.0;
void fragment(){float d=length(UV-.5)*2.0; float e=smoothstep(k-.10,k,d)*smoothstep(k+.012,k,d); float e2=smoothstep(k-.30,k-.18,d)*smoothstep(k-.17,k-.18,d); float lim=smoothstep(.985,.992,d)*smoothstep(1.0,.994,d); ALBEDO=col*(e*.8+e2*.35+lim*.35)*a;}
