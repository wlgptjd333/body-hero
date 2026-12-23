"""처음 보는 녹화 묶음의 정지 자세에서 헛공격·공격 검출 비율. generalize_v12/run_cv.py의 base 결과가 필요하다."""
import os,sys
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','generalize_v12'))
import numpy as np,trainer as T
def al(P,th,pc):
    a=np.where((P[:,:,2:6].max(-1)>=th)&np.isin(P.argmax(-1),[2,3,4,5]),P.argmax(-1),0); r=a>0
    for k in range(1,pc): r[:,k:]&=(a[:,k:]==a[:,:-k]);r[:,:k]=False
    return r.any(1)
def hit(P,y,th,pc):
    a=np.where((P.max(-1)>=th),P.argmax(-1),0)==y[:,None]; r=a.copy()
    for k in range(1,pc): r[:,k:]&=a[:,:-k];r[:,:k]=False
    return r.any(1)
def rep(tag,get,th,pc):
    for p in('c1','c2'):
        f=n=h=m=0;w=0
        for k in range(5):
            te=T.split(k,p)[2];P=get(p,k);y=T.Y[te]; q=(y==0)|(y==1)|(y==6);f+=al(P[q],th,pc).sum();n+=q.sum();q=~q;h+=hit(P[q],y[q],th,pc).sum();m+=q.sum();
        print(tag,p,f'false attack recordings {f}/{n} ({100*f/n:.1f}%), attack found {h}/{m} ({100*h/m:.1f}%)')
rep('v1.1-arch c3 .88',lambda p,k:np.load(f'out/{p}_base_f{k}_s0.npz')['P'],.88,3)
rep('instant c1 .93',lambda p,k:np.load(f'ecv/{p}_flat2_4_f{k}_s0.npy'),.93,1)
