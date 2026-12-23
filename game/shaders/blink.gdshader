shader_type spatial;
render_mode unshaded,shadows_disabled,fog_disabled;
uniform vec3 col:source_color=vec3(1.0,.08,.04); uniform float e=5.0; uniform float rate=.55; varying float ph;
void vertex(){ph=fract((MODEL_MATRIX*vec4(VERTEX,1.0)).x*.037+(MODEL_MATRIX*vec4(VERTEX,1.0)).z*.021);}
void fragment(){float t=fract(TIME*rate+floor(ph*8.0)/8.0); ALBEDO=col*e*(.06+smoothstep(.0,.06,t)*smoothstep(.55,.30,t));}
