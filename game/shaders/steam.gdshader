shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never,shadows_disabled;
uniform sampler2D noise:filter_linear_mipmap,repeat_enable; uniform vec3 col:source_color=vec3(.55,.6,.68); uniform float strength=.22; varying vec3 vp;
void vertex(){vec3 r=normalize(vec3(INV_VIEW_MATRIX[0].x,0.0,INV_VIEW_MATRIX[0].z)); vec3 o=MODEL_MATRIX[3].xyz; float hgt=length(MODEL_MATRIX[1].xyz),wd=length(MODEL_MATRIX[0].xyz); vec3 p=o+r*VERTEX.x*wd+vec3(0,(VERTEX.y+.5)*hgt,0)+vec3(.35,0,.1)*pow(VERTEX.y+.5,2.0)*hgt; vp=(VIEW_MATRIX*vec4(p,1.0)).xyz; VERTEX=vp; POSITION=PROJECTION_MATRIX*vec4(vp,1.0);}
void fragment(){vec2 u=UV; float y=1.0-u.y; float s=MODEL_MATRIX[3].x; float a=texture(noise,vec2(u.x*.35+s*.13,y*.0-u.y*-.30+TIME*.09)).r; float b=texture(noise,vec2(u.x*.8+a*.2,u.y*.7+TIME*.17+s)).r; float sh=smoothstep(.5,.12,abs(u.x-.5)*(1.6-.9*y)); ALBEDO=col; ALPHA=strength*sh*smoothstep(.34,.80,a*.6+b*.5)*smoothstep(0.0,.12,y)*pow(1.0-y,1.3)*smoothstep(.6,2.0,-vp.z);}
