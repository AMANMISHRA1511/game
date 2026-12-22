shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D strands : source_color, filter_linear_mipmap, repeat_disable;
uniform bool silver = false;
void fragment(){
 vec4 t=texture(strands,UV);
 float lum=dot(t.rgb,vec3(.2126,.7152,.0722));
 ALBEDO=silver?mix(vec3(.21,.23,.25),vec3(.90,.92,.96),smoothstep(.015,.55,lum)):t.rgb*.70;
 ALPHA=t.a;
 ALPHA_SCISSOR_THRESHOLD=.31;
 ROUGHNESS=.47;
 SPECULAR=.36;
 ANISOTROPY=.35;
}
