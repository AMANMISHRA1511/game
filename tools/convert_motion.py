"""Retarget source: CC0 Quaternius Universal Animation Library normalized VRMA clips.
Usage: python tools/convert_motion.py path/to/vrma assets/animations/combat_motion.json
"""
import json, struct, sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R, Slerp

bones = [
    ('hips','Hips',''),('spine','Spine',''),('chest','Spine1',''),('upperChest','Spine2',''),
    ('neck','Neck',''),('head','Head',''),
]
for side in ('left','right'):
    p=side.title()
    bones += [(side+'Shoulder',p+'Shoulder',side+'UpperArm'),(side+'UpperArm',p+'Arm',side+'LowerArm'),(side+'LowerArm',p+'ForeArm',side+'Hand'),(side+'Hand',p+'Hand',''),(side+'UpperLeg',p+'UpLeg',side+'LowerLeg'),(side+'LowerLeg',p+'Leg',side+'Foot'),(side+'Foot',p+'Foot','')]
clips={}
directions={}
for name in ['punch','cast','hit','jog','death','idle','jump-start','jump-land']:
    path=Path(sys.argv[1])/(name+'.vrma')
    raw=path.read_bytes(); n=struct.unpack_from('<I',raw,12)[0]; j=json.loads(raw[20:20+n]); blob=raw[28+n:]
    nodes=j['nodes']; parents={kid:i for i,a in enumerate(nodes) for kid in a.get('children',[])}
    lookup={k:v['node'] for k,v in j['extensions']['VRMC_vrm_animation']['humanoid']['humanBones'].items()}
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; size={'SCALAR':1,'VEC3':3,'VEC4':4}[a['type']]
        assert a['componentType']==5126 and v.get('byteStride',size*4)==size*4
        return np.frombuffer(blob,dtype='<f4',count=a['count']*size,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],size).copy()
    anim=j['animations'][0]; tracks={}; duration=0
    for ch in anim['channels']:
        if ch['target']['path']!='rotation': continue
        s=anim['samplers'][ch['sampler']]; t=acc(s['input']).ravel(); v=acc(s['output'])
        assert s.get('interpolation','LINEAR')=='LINEAR'
        tracks[ch['target']['node']]=(t,v)
        duration=max(duration,float(t[-1]))
    count=max(2,round(duration*24)+1); ts=np.linspace(0,duration,count); global_r={}; global_p={}
    def calc(i):
        if i in global_r: return
        p=parents.get(i); 
        if p is not None: calc(p)
        if i in tracks:
            t,v=tracks[i]
            if len(t)>1: local=Slerp(t,R.from_quat(v))(np.clip(ts,t[0],t[-1]))
            else: local=R.from_quat(np.tile(v,(count,1)))
        else: local=R.from_quat(np.tile(nodes[i].get('rotation',[0,0,0,1]),(count,1)))
        off=np.tile(nodes[i].get('translation',[0,0,0]),(count,1))
        global_r[i]=global_r[p]*local if p is not None else local
        global_p[i]=global_p[p]+global_r[p].apply(off) if p is not None else off
    for source,target,child in bones:
        calc(lookup[source])
        if child:
            v=np.array(nodes[lookup[child]]['translation']); directions[target]=np.round(v/np.linalg.norm(v),5).tolist()
    data=np.stack([global_r[lookup[source]].as_quat() for source,_,_ in bones],axis=1)
    # Find forward wrist extension, then hit at the game's collision moment.
    r=global_p[lookup['rightHand']]-global_p[lookup['hips']]
    l=global_p[lookup['leftHand']]-global_p[lookup['hips']]
    peak=float(np.argmax(np.maximum(r[:,2],l[:,2]))/(count-1))
    clips[name]={'frames':np.round(data,4).tolist(),'seconds':round(duration,4),'peak':round(float(np.clip(peak,.20,.82)),3)}
    print(name,duration,count,peak)
Path(sys.argv[2]).write_text(json.dumps({'bones':[b[1] for b in bones],'directions':directions,'clips':clips},separators=(',',':')))
