"""동작 도중(펀치가 뻗는 중) 프레임까지 학습하는 모델. 정지 자세 자료와 실플레이 전환 구간을 절반씩 섞는다."""
import os,sys
os.environ.setdefault('XLA_FLAGS','--xla_cpu_multi_thread_eigen=false intra_op_parallelism_threads=1')
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','generalize_v12'))
import numpy as np,jax,jax.numpy as jnp
import trainer as T,realplay_gate as R,np_model as npm
from realplay_gate import sess,L,S,CF
from paths import w
_bs={}   # 회차별 공격 지시 직전의 팔 자세(어깨 기준)
ALL=[n for v in R.SESS.values() for n in v]; CI={c:i for i,c in enumerate(L.C)}
V12=dict(np.load(w('full','l8f6_s0.npz')))
def label(n):
    recs,blocks,cues,on,sp=sess(n); A=[];ta=[];seg=[];g=0
    for r in recs:
        if r['k']=='c': g+=1
        elif r['k']=='a': A.append(r['d']);ta.append(r['t']);seg.append(g)
    D=np.array(A,np.float32).reshape(-1,33,3);ta=np.array(ta);seg=np.array(seg); y=np.zeros(len(ta),int);w=np.zeros(len(ta),np.float32)
    P=npm.pred(V12,np.stack([D[np.maximum(np.arange(len(D))-k,0)].reshape(-1,99) for k in(3,2,1,0)],1)); pc=P.argmax(1);pm=P.max(1)
    bs=np.full((len(ta),6,3),np.nan,np.float32)
    for c in cues:
        if c['cue'] in L.ATTACK and not c.get('flag') and not c.get('auto'):
            p=(ta>=c['t_cue']-.3)&(ta<c['t_cue']); a=ARM[int(c['cue'][-1]=='r')]
            if p.any(): bs[(ta>=c['t_cue'])&(ta<c['t_end'])]=D[p][:,a].mean(0)-D[p][:,a[:1]].mean(0)
    _bs[n]=bs
    for b in blocks:
        if b['kind']=='idle': m=(ta>=b['t_start'])&(ta<b['t_end']);w[m]=1
    for c in cues:
        if c.get('flag') or c.get('auto') or c['cue'] not in CI or c['block']=='flash': continue
        q=(ta>=c['t_cue']-.3)&(ta<c['t_end']); idx=np.where(q)[0]; k=CI[c['cue']]; o=on.get(c['idx'])
        if k in(1,6):
            for i in idx:
                if pc[i]==k and pm[i]>.9: y[i]=k;w[i]=1
                elif pc[i]==0 and pm[i]>.95: w[i]=1
            continue
        if o is None or k==0: continue
        j=16 if c['cue'][-1]=='l' else 15; i0=np.searchsorted(ta,o); pre=D[(ta>=c['t_cue']-.3)&(ta<c['t_cue']),j,:2].mean(0)
        ie=np.searchsorted(ta,min(o+1.0,c['t_end'])); d=np.hypot(*(D[i0:ie,j,:2]-pre).T)
        if len(d)<3: continue
        mx=d.max(); ip=int(np.argmax(d>=.9*mx)); r=ip
        while r<len(d) and d[r]>=.8*mx: r+=1
        z=r
        while z<len(d) and d[z]>.35*mx: z+=1
        for i in idx:
            if i<i0-2: w[i]=1
            elif i0<=i<i0+r: y[i]=k;w[i]=1
            elif i>=i0+z+2: w[i]=1
    return D,ta,seg,y,w
_l={}
def lab(n):
    if n not in _l: _l[n]=label(n)
    return _l[n]
# ---- architectures
def ini(key,arch,L_):
    ks=jax.random.split(key,8); u=lambda k,s:jax.random.uniform(k,s,minval=-1,maxval=1)*np.sqrt(6/(s[0]+s[1]))
    p=dict(k=u(ks[0],(297,64)),b=jnp.zeros(64),ga=jnp.ones(64),be=jnp.zeros(64),B=jnp.zeros(7))
    if arch=='gap': p['W']=u(ks[1],(64,7))
    if arch=='flat': p['W']=u(ks[1],(64*L_,7))
    if arch=='flat2': p.update(W1=u(ks[2],(64*L_,64)),b1=jnp.zeros(64),W=u(ks[1],(64,7)))
    if arch=='lstm': p.update(Wx=u(ks[2],(64,256)),Wh=u(ks[3],(64,256)),bh=jnp.concatenate([jnp.zeros(64),jnp.ones(64),jnp.zeros(128)]),W=u(ks[1],(64,7)))
    if arch=='gru': p.update(Wx=u(ks[2],(64,192)),Wh=u(ks[3],(64,192)),bh=jnp.zeros(192),W=u(ks[1],(64,7)))
    return p,(jnp.zeros(64),jnp.ones(64))
def fw(p,st,x,arch,key=None):
    N,L_=x.shape[:2]; xp=jnp.pad(x,((0,0),(1,1),(0,0)))
    h=jax.nn.relu((jnp.concatenate([xp[:,:-2],xp[:,1:-1],xp[:,2:]],-1).reshape(N*L_,297)@p['k']).reshape(N,L_,64)+p['b'])
    if key is not None: mu=h.mean((0,1));va=h.var((0,1));st=(.99*st[0]+.01*mu,.99*st[1]+.01*va)
    else: mu,va=st
    h=(h-mu)/jnp.sqrt(va+1e-3)*p['ga']+p['be']
    dr=lambda h,k,r:h if key is None else h*jax.random.bernoulli(k,1-r,h.shape)/(1-r)
    k1,k2=(None,None) if key is None else jax.random.split(key); h=dr(h,k1,.25)
    if arch=='gap': h=h.mean(1)
    elif arch=='flat': h=h.reshape(N,-1)
    elif arch=='flat2': h=jax.nn.relu(h.reshape(N,-1)@p['W1']+p['b1'])
    elif arch=='lstm':
        a=jnp.zeros((N,64));c=a
        for t in range(L_):
            i,f,g,o=jnp.split(h[:,t]@p['Wx']+a@p['Wh']+p['bh'],4,1); c=jax.nn.sigmoid(f)*c+jax.nn.sigmoid(i)*jnp.tanh(g); a=jax.nn.sigmoid(o)*jnp.tanh(c)
        h=a
    elif arch=='gru':
        a=jnp.zeros((N,64))
        for t in range(L_):
            zx,rx,cx=jnp.split(h[:,t]@p['Wx']+p['bh'],3,1); zh,rh,_=jnp.split(a@p['Wh'],3,1); z=jax.nn.sigmoid(zx+zh); r=jax.nn.sigmoid(rx+rh); a=z*a+(1-z)*jnp.tanh(cx+(r*a)@p['Wh'][:,128:])
        h=a
    return dr(h,k2,.3)@p['W']+p['B'],st
ARM=[[12,14,16,18,20,22],[11,13,15,17,19,21]]
def synth(rng,n,sid,L_,fast=3.,body=.5,safe=False,amp=0.,uamp=0.,uw=1,ulo=.65):
    """멈춘 자세 녹화로 '쉬는 자세 -> 뻗는 중 -> 다 뻗음' 구간을 만든다. 라벨 -1은 애매해서 쓰지 않는 프레임."""
    y0=T.Y[sid]; at=[sid[y0==k] for k in range(2,6)]; k=rng.integers(0,4,n) if uw==1 else np.array([0,1]+[2,3]*uw)[rng.integers(0,2+2*uw,n)]; r=np.array([at[q][rng.integers(len(at[q]))] for q in k]); no,gu=sid[y0==0],sid[y0==1]
    g=rng.random(n)<.25; b=np.where(g,gu[rng.integers(len(gu),size=n)],no[rng.integers(len(no),size=n)]); f=np.arange(L_)
    A=T.X[r[:,None],rng.integers(0,61-L_,n)[:,None]+f]; Q=T.X[b[:,None],rng.integers(0,61-L_,n)[:,None]+f]; S0=A.copy()
    for side in(0,1):
        m=np.where(k%2==side)[0]; a=ARM[side]; S0[np.ix_(m,f,a)]=A[np.ix_(m,f,a[:1])]+Q[np.ix_(m,f,a)]-Q[np.ix_(m,f,a[:1])]
    if amp or uamp:   # 펀치는 뻗는 폭을 35~100%로, 어퍼컷은 올리는 폭을 ulo~100%로 줄인다
        al=np.where((k<2)&(rng.random(n)<amp),rng.uniform(.35,1,n),1.)
        if uamp: al=np.where((k>1)&(rng.random(n)<uamp),rng.uniform(ulo,1,n),al)
        al=al.astype(np.float32)[:,None,None,None]
        for side in(0,1):
            m=np.where(k%2==side)[0]; a=np.ix_(m,f,ARM[side]); A[a]=S0[a]+al[m]*(A[a]-S0[a])
    S0=np.where((rng.random(n)<body)[:,None,None,None],Q,S0); D=rng.uniform(3,9,n) if fast>=3 else np.exp(rng.uniform(np.log(fast),np.log(9),n)); e=rng.uniform(-3,D+5); back=rng.random(n)<.25
    u=np.clip((e[:,None]-(L_-1-f))/D[:,None],0,1); p=u**3*(10-15*u+6*u*u); p=np.where(back[:,None],1-p,p)
    j=np.where(k%2==0,16,15); i=np.arange(n); d=np.hypot(*(A[i,-1,j,:2]-S0[i,-1,j,:2]).T); on=np.minimum(.5,.3/np.maximum(d,1e-3)); q=p[:,-1]
    lo=np.where(back,.35,on*.5); hi=np.where(back,.7,on)
    if safe: lo=np.where(d<.5,0,np.minimum(lo,.1))   # 팔이 거의 다 돌아오거나 아직 안 움직인 프레임만 대기로 가르친다
    y=np.where(q>=hi,k+2,np.where(q<=lo,g.astype(int),-1)); p=p[...,None,None].astype(np.float32)
    return S0*(1-p)+A*p,y
CF0=dict(syn=0.,amp=0.,uamp=0.,uw=1,ulo=.65,hip=0.,hs=0.,body=.5,safe=False,fast=3.,zs=0.,arch='gap',L=4,steps=3000,B=256,real=.5,zw=.3,noise=.03,yaw=20.,pitch=10.,roll=8.,leg=.8,face=.6,lr=.002,nw=1.,stretch=1.6)
def train(names,c,seed,sid=None):
    sid=np.arange(1105) if sid is None else np.array(sid)
    c={**CF0,**c}; L_=c['L']; rng=np.random.default_rng(seed); key=jax.random.PRNGKey(seed); ac={**T.BASE,**{k:c[k] for k in('noise','yaw','pitch','roll','leg','face','zs','hip','hs')},'legfix':True}
    Ds,ys,ws,lo=[],[],[],[];o=0
    for n in names:
        D,ta,seg,y,w=lab(n); st=np.maximum.accumulate(np.where(np.r_[True,seg[1:]!=seg[:-1]],np.arange(len(seg)),0)); Ds.append(D);ys.append(y);ws.append(w);lo.append(st+o);o+=len(D)
    D=np.concatenate(Ds) if Ds else None
    if Ds:
        y=np.concatenate(ys);w=np.concatenate(ws);lo=np.concatenate(lo); ok=np.where((w>0)&(np.arange(len(w))-lo>=L_-1))[0]
        cls=[ok[y[ok]==k] for k in range(7)]; pr=np.array([.4,.06,.12,.12,.12,.12,.06])*np.array([len(k)>0 for k in cls]);pr/=pr.sum()
    BS=np.concatenate([_bs[n] for n in names]) if Ds else None
    key,k=jax.random.split(key); p,st=ini(k,c['arch'],L_); opt=(jax.tree.map(jnp.zeros_like,p),)*2; tot=c['steps']
    def loss(p,st,x,yy,k,ok):
        z,st=fw(p,st,x,c['arch'],k); l=-jax.nn.log_softmax(z)[jnp.arange(len(yy)),yy]; w=jnp.where(yy==0,c['nw'],1.)*ok; return (l*w).sum()/w.sum(),st
    @jax.jit
    def step(p,st,mu,nu,t,x,yy,k):
        ok=1.*(yy>=0); yy=jnp.maximum(yy,0); a,b,d=jax.random.split(k,3); x=T.aug(x,yy,a,ac); fx,fy=T.flip(x,yy,False); m=jax.random.bernoulli(b,.5,yy.shape); x=jnp.where(m[:,None,None,None],fx,x)*jnp.array([1,1,c['zw']]);yy=jnp.where(m,fy,yy)
        (l,st),g=jax.value_and_grad(loss,has_aux=True)(p,st,x.reshape(x.shape[0],L_,99),yy,d,ok); t=t+1; lr=c['lr']*jnp.minimum(1,t/300)*.5*(1+jnp.cos(jnp.pi*t/tot))
        mu=jax.tree.map(lambda m,g:.9*m+.1*g,mu,g);nu=jax.tree.map(lambda v,g:.999*v+.001*g*g,nu,g);s=jnp.sqrt(1-.999**t)/(1-.9**t)
        return jax.tree.map(lambda p,m,v:p-lr*s*m/(jnp.sqrt(v)+1e-7),p,mu,nu),st,mu,nu,t,l
    mu,nu=opt;t=jnp.array(0.);nr=int(c['B']*c['real']) if Ds else 0; ny=int(c['B']*c['syn']); ns=c['B']-nr-ny
    for i in range(tot):
        r=sid[rng.integers(0,len(sid),ns)];tt=rng.integers(L_-1,60,ns); xb=T.X[r[:,None],tt[:,None]-np.arange(L_)[::-1]];yb=T.Y[r]
        if nr:
            e=np.array([cls[k][rng.integers(len(cls[k]))] for k in rng.choice(7,nr,p=pr)]); s=np.exp(rng.uniform(-np.log(c['stretch']),np.log(c['stretch']),nr)); f=np.maximum(e[:,None]-np.arange(L_)[::-1]*s[:,None],lo[e][:,None]); a=np.floor(f).astype(int);u=(f-a)[...,None,None].astype(np.float32); b=np.minimum(a+1,e[:,None])
            xr=D[a]*(1-u)+D[b]*u; yr=y[e].copy()
            for k0,am,lw in((2,c['amp'],.35),(4,c['uamp'],c['ulo'])):
                if not am: continue
                m=np.where(((yr==k0)|(yr==k0+1))&~np.isnan(BS[e][:,0,0])&(rng.random(nr)<am))[0]; al=rng.uniform(lw,1,len(m)).astype(np.float32); f4=np.arange(L_)
                for side in(0,1):
                    q=np.where(yr[m]==k0+side)[0]; i=m[q]; g=np.ix_(i,f4,ARM[side]); sh=xr[np.ix_(i,f4,ARM[side][:1])]; z=BS[e[i]][:,None]; xr[g]=sh+z+al[q][:,None,None,None]*(xr[g]-sh-z)
                    w1=xr[i,-1][:,ARM[side][2]]-sh[:,-1,0]-BS[e[i]][:,2]; yr[i[np.hypot(w1[:,0],w1[:,1])<.2]]=-1
            xb=np.concatenate([xb,xr]);yb=np.concatenate([yb,yr])
        if ny:
            a,b=synth(rng,ny,sid,L_,c['fast'],c['body'],c['safe'],c['amp'],c['uamp'],c['uw'],c['ulo']); xb=np.concatenate([xb,a]);yb=np.concatenate([yb,b])
        key,k=jax.random.split(key);p,st,mu,nu,t,l=step(p,st,mu,nu,t,jnp.asarray(xb),jnp.asarray(yb),k)
    return jax.tree.map(np.asarray,p),tuple(np.asarray(s) for s in st),c
def fn(m):
    p,st,c=m; f=jax.jit(lambda x:jax.nn.softmax(fw(p,st,(x.reshape(*x.shape[:2],33,3)*jnp.array([1,1,c['zw']])).reshape(x.shape),c['arch'])[0])); return lambda x:np.asarray(f(jnp.asarray(x)))
def probs(m,n):
    f,p=S.frames_and_probs(sess(n)[0],R.M(fn(m)),m[2]['L']); return p
