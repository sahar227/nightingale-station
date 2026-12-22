shader_type spatial;
render_mode cull_disabled;
varying vec3 w; void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){vec2 u=vec2(w.x+w.z,w.y)*9.0;vec2 r=vec2(u.x+u.y,u.x-u.y)*.7071;vec2 f=abs(fract(r)-.5);float d=min(f.x,f.y);float fw=max(fwidth(r.x),fwidth(r.y));float a=1.0-smoothstep(.055,.055+fw*1.2,d);a=mix(a,.13,smoothstep(.30,.9,fw));ALPHA=a;ALBEDO=vec3(.22,.23,.24);METALLIC=.8;ROUGHNESS=.4;}
