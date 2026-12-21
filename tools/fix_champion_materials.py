import json,struct
from pathlib import Path
p=Path(__file__).resolve().parents[1]/'assets/characters'
pal=[('58b4ef','131e29','202629','a9734f','a8aaa8','b69a69'),('f54b31','3d2020','272729','925b3b','25201b','957247')]
for idx,(acc,cloth,armor,skin,hair,trim) in enumerate(pal):
 path=p/('hero_%d.glb'%idx);b=path.read_bytes();n,t=struct.unpack_from('<II',b,12);d=json.loads(b[20:20+n])
 h=[hair,'c0b5a2' if idx==0 else '30221c','ece3d1' if idx==0 else '49342b','8f969a' if idx==0 else '15110f']
 cols={'Skin':skin,'Fabric':cloth,'Leather':'292421','Armor':armor,'Trim':trim,'Element':acc,'DarkSteel':'161719','Lip':'85564a','EyeWhite':'dfd1c1','Iris':acc,'Pupil':'151718',**{'Hair%d'%i:c for i,c in enumerate(h)}}
 for m in d['materials']:
  c=cols[m['name']];m['pbrMetallicRoughness']['baseColorFactor']=[(int(c[i:i+2],16)/255)**2.2 for i in (0,2,4)]+[1]
 # Keep COLOR_0 (vertex shading) and avoid unused second color imports.
 for mesh in d['meshes']:
  for prim in mesh['primitives']:prim['attributes'].pop('COLOR_1',None)
 j=json.dumps(d,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
 tail=b[20+n:];path.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(j)+len(tail))+struct.pack('<II',len(j),0x4e4f534a)+j+tail)
