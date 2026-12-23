"""전체 자료로 학습해 tools/pose_classifier_instant.npz를 만든다."""
import os,json,numpy as np,early as E
H=os.path.dirname(os.path.abspath(__file__))
c=json.load(open(os.path.join(H,'ev.json')))['flat2_4']; p,st,cc=E.train(E.ALL,c,0)
k=np.array(p['k']).reshape(3,33,3,64);k[:,:,2]*=cc['zw'];k=k.reshape(297,64)
sd=np.sqrt(st[1]+1e-3);g=p['ga']/sd
# z 비중과 BN을 배열에 합친다: h=relu(x@K+b)*g+o → relu(h@W1+b1)@W+B
o=dict(K=k,b=p['b'],g=g,o=p['be']-st[0]*g,W1=p['W1'],b1=p['b1'],W=p['W'],B=p['B'],seq_len=np.int32(4))
o={a:np.asarray(v,np.int32 if a=='seq_len' else np.float32) for a,v in o.items()}
np.savez(os.path.join(H,'..','..','tools','pose_classifier_instant.npz'),**o)
