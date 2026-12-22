shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform vec3 col:source_color=vec3(1.0,.8,.5); uniform float strength=.3;
void vertex(){MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);}
void fragment(){float d=length(UV-.5)*2.0; float a=max(1.0-d,0.0); ALBEDO=col*strength*(a*a*a*.5+pow(a,9.0));}
