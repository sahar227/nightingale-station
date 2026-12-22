shader_type spatial;
// Fake volumetric light: additive cone, soft at the silhouette, fading with distance from the lamp and close to the camera.
render_mode unshaded,blend_add,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform vec3 col:source_color=vec3(1.0,.8,.5); uniform float strength=.1; varying float k; varying vec3 vp;
void vertex(){k=UV.y; vp=(MODELVIEW_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){float f=abs(dot(normalize(NORMAL),normalize(VIEW))); float a=smoothstep(.05,1.0,f)*f*f*pow(1.0-k,1.9)*smoothstep(0.0,.03,k)*smoothstep(.4,2.6,length(vp)); ALBEDO=col*strength*a;}
