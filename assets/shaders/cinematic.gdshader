shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture,repeat_disable,filter_linear_mipmap;
uniform float intensity=1.0;
void fragment() {
 vec2 uv=SCREEN_UV;
 vec3 c=texture(frame,uv).rgb;
 vec3 blur=textureLod(frame,uv,3.3).rgb;
 vec3 wide=textureLod(frame,uv,5.0).rgb;
 vec3 glow=max(vec3(0.0),blur-.48)*.36+max(vec3(0.0),wide-.60)*.14;
 c+=glow*intensity;
 float lum=dot(c,vec3(.2126,.7152,.0722));
 c=mix(vec3(lum),c,1.05);
 c=pow(clamp(c,0.,1.),vec3(1.06,.99,.94));
 vec2 v=uv-.5;
 float vign=smoothstep(.23,.74,length(v*vec2(1.0,.86)));
 c*=1.-vign*.27;
 COLOR=vec4(clamp(c,0.,1.),1.);
}
