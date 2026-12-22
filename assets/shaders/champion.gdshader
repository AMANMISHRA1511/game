shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec4 tint: source_color=vec4(.4,.31,.23,1.);
uniform vec4 element_color: source_color=vec4(.1,.5,1.,1.);
uniform int surface_kind=0; // skin 0, fabric 1, leather 2, metallic 3, hair 4, eyes 5
uniform float metalness=0.0;
uniform float energy_level=0.0;
uniform float base_roughness=.65;
uniform sampler2D skin_albedo:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D detail_albedo: source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D detail_normal: hint_normal,filter_linear_mipmap,repeat_enable;
varying vec3 objectpos;
float hash(vec3 p) {return fract(sin(dot(p,vec3(12.9898,78.233,37.719)))*43758.5453);}
float noise3(vec3 x) {
 vec3 i=floor(x), f=fract(x);f=f*f*(3.-2.*f);
 return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex(){objectpos=VERTEX;}
void fragment(){
 vec3 p=objectpos;float n=noise3(p*18.);float grain=noise3(p*150.);
 vec3 col=tint.rgb;float rough=base_roughness;
 if(surface_kind==0){
  // Photo-derived MakeHuman skin in its native UV layout: lips, pores,
  // brows, nails, chest and cheek coloration are sampled from the map.
  vec3 photo=texture(skin_albedo,UV).rgb;
  col=photo*vec3(.61,.51,.45)*(.93+.07*grain);
  rough=.49+grain*.20;
  float pore=smoothstep(.72,.96,grain);
  col*=1.-pore*.042;
  float branching=sin(p.x*29.+p.y*37.+p.z*21.+noise3(p*18.)*6.);
  float veins=pow(1.-abs(branching),42.);
  float lower=1.-smoothstep(1.52,1.68,p.y);
  float awake=smoothstep(.29,.86,energy_level)*(.60+.30*sin(TIME*9.+p.y*18.));
  EMISSION=element_color.rgb*veins*lower*awake*1.9;
  col=mix(col,element_color.rgb,veins*lower*awake*.22);

 }else if(surface_kind==1){
  float weave=sin(p.x*510.+p.y*420.)*sin(p.z*490.+p.y*410.);
  col*=.60+n*.61+weave*.083+grain*.13;
  rough=.76;
 }else if(surface_kind==2){
  float crack=pow(1.-abs(sin(p.y*190.+p.x*75.+n*13.)),20.);
  col*=.58+n*.74+grain*.22-crack*.115;
  rough=.69+grain*.15;
 }else if(surface_kind==3){
  float scratches=pow(abs(sin(p.y*185.+p.x*70.+noise3(p*40.)*8.)),28.);
  col*=.64+n*.68+grain*.27+scratches*.18;
  rough=clamp(base_roughness+.19*(n-.5)+scratches*.15,.28,.83);
 }else if(surface_kind==4){
  float strand=sin(p.x*210.+p.y*400.+p.z*185.);
  col*=.66+n*.48+strand*.10+grain*.07;
  rough=.55;
 }
 if(surface_kind>=1 && surface_kind<=3){
  vec3 detail=texture(detail_albedo,UV*3.).rgb;
  col*=.65+detail*.80;
  NORMAL_MAP=texture(detail_normal,UV*3.).rgb;
  NORMAL_MAP_DEPTH=.66;
 }
 ALBEDO=max(vec3(.015),col); ROUGHNESS=rough; METALLIC=metalness; SPECULAR=.40;
}
