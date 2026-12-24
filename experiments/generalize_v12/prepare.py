"""training/pose_data.json(Git LFS) -> _work/X.npz"""
import json,numpy as np
from paths import REPO,w
R=REPO+'/'
p=json.load(open(R+'training/pose_data.json'))
X=np.asarray([q['landmarks'] for q in p],np.float32); print(X.shape, {k for q in p[:5] for k in q})
m=json.load(open(R+'training/pose_recordings_meta.json'))['recordings']
C=["none","guard","punch_l","punch_r","upper_l","upper_r","squat"]
lab=np.array([C.index(q.get('label',q.get('action'))) for q in p]) if ('label' in p[0] or 'action' in p[0]) else None
y=np.array([C.index(r['label']) for r in m])
assert all(r['start_index']==60*i and r['frame_count']==60 for i,r in enumerate(m))
X=X.reshape(len(m),60,33,3)
if lab is not None: print('label mismatch',(lab.reshape(-1,60)!=y[:,None]).sum())
print(np.isfinite(X).all(), X.min((0,1,2)),X.max((0,1,2)))
np.savez(w('X.npz'),X=X,y=y)
