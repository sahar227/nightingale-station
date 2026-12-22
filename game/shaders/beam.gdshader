shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform vec3 col:source_color=vec3(1.0,.93,.78); uniform float strength=.22;
void fragment(){float f=abs(dot(normalize(NORMAL),normalize(VIEW)));ALBEDO=col*strength*pow(COLOR.a,1.6)*pow(f,2.4);}
