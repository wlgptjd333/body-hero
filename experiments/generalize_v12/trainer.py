"""JAX trainer: same architecture as the game model (Conv1D64-BN-GAP-Dense7, 19,783 params)."""
import os,sys,json,time
os.environ.setdefault('XLA_FLAGS','--xla_cpu_multi_thread_eigen=false intra_op_parallelism_threads=1')
import numpy as np, jax, jax.numpy as jnp
jax.config.update('jax_default_prng_impl','unsafe_rbg')
from paths import w,h,CV_SPLIT
D=np.load(w('X.npz')); X,Y=D['X'],D['y']
SP=json.load(open(CV_SPLIT))
G=SP['groups'];GL=np.array([['none','guard','punch_l','punch_r','upper_l','upper_r','squat'].index(c) for c in SP['group_label']])
PAIRS=[(1,4),(2,5),(3,6),(7,8),(9,10)]+[(a,a+1) for a in range(11,33,2)]
PAIRS_OLD=[p for p in PAIRS if p!=(9,10)]
FY=jnp.array([0,1,3,2,5,4,6])
BASE=dict(online=False,batch=32,epochs=120,lr=1e-3,es=22,lrp=7,noise=.03,smin=.8,smax=1.2,znoise=0.,zs=0.,yaw=0.,roll=0.,pitch=0.,zf=.3,
  leg=0.,face=0.,shift=0.,clip=0.,zw=1.,wd=0.,ls=0.,mix=0.,stride=0.,ema=0.,cos=False,drop1=.25,drop2=.3,offz=0.,mouth=False,L=4,ldrop=0.,frac=1.,kd=0.,legfix=False,nw=1.,hip=0.,hs=0.)
def swapidx(m):
    p=np.arange(33)
    for a,b in (PAIRS if m else PAIRS_OLD): p[a],p[b]=b,a
    return jnp.array(p)
def init(key,L=4):
    k1,k2=jax.random.split(key); r=lambda k,s,fi,fo: jax.random.uniform(k,s,minval=-1,maxval=1)*np.sqrt(6/(fi+fo))
    return dict(k=r(k1,(3,99,64),297,192),b=jnp.zeros(64),ga=jnp.ones(64),be=jnp.zeros(64),W=r(k2,(64,7),64,7),B=jnp.zeros(7)),(jnp.zeros(64),jnp.ones(64))
def fwd(p,st,x,key=None,c=None):
    xp=jnp.pad(x,((0,0),(1,1),(0,0))); N,L=x.shape[:2]; h=jax.nn.relu((jnp.concatenate([xp[:,:-2],xp[:,1:-1],xp[:,2:]],-1).reshape(N*L,297)@p['k'].reshape(297,64)).reshape(N,L,64)+p['b'])
    if key is not None:
        mu=h.mean((0,1));va=h.var((0,1)); st=(.99*st[0]+.01*mu,.99*st[1]+.01*va)
    else: mu,va=st
    h=(h-mu)/jnp.sqrt(va+1e-3)*p['ga']+p['be']
    if key is not None:
        a,b=jax.random.split(key); h=h*jax.random.bernoulli(a,1-c['drop1'],h.shape)/(1-c['drop1'])
    h=h.mean(1)
    if key is not None: h=h*jax.random.bernoulli(b,1-c['drop2'],h.shape)/(1-c['drop2'])
    return h@p['W']+p['B'],st
def prep(x,c):  # deterministic input transform (x: N,L,33,3)
    if c['clip']: x=jnp.clip(x,-c['clip'],c['clip'])
    if c['zw']!=1: x=x*jnp.array([1,1,c['zw']])
    return x.reshape(x.shape[0],x.shape[1],99)
def renorm(x):
    l,r=x[:,:,11],x[:,:,12]; cen=(l+r)/2; w=jnp.maximum(jnp.hypot(l[...,0]-r[...,0],l[...,1]-r[...,1]),.25)[...,None,None]
    return (x-cen[:,:,None]*jnp.array([1,1,0]))/w
def aug(x,y,key,c,geo=True):
    K=jax.random.split(key,14); N=x.shape[0]; U=lambda k,a,b,s=(N,1,1):jax.random.uniform(k,s,minval=a,maxval=b)
    if c['yaw'] or c['roll'] or c['pitch']:
        hip=(x[:,:,23]+x[:,:,24])[:,:,None]/2*jnp.array([1,1,0]); q=x-hip; f=c['zf']
        th=U(K[0],-c['yaw'],c['yaw'],(N,1,1))*np.pi/180; X_,Y_,Z_=q[...,0],q[...,1],q[...,2]*f
        X_,Z_=X_*jnp.cos(th)+Z_*jnp.sin(th),Z_*jnp.cos(th)-X_*jnp.sin(th)
        th=U(K[1],-c['pitch'],c['pitch'])*np.pi/180; Y_,Z_=Y_*jnp.cos(th)-Z_*jnp.sin(th),Z_*jnp.cos(th)+Y_*jnp.sin(th)
        th=U(K[2],-c['roll'],c['roll'])*np.pi/180; X_,Y_=X_*jnp.cos(th)-Y_*jnp.sin(th),Y_*jnp.cos(th)+X_*jnp.sin(th)
        x=renorm(jnp.stack([X_,Y_,Z_/f],-1))
    x=x+c['noise']*jax.random.normal(K[3],x.shape)
    if c['znoise']: x=x.at[...,2].add(c['znoise']*jax.random.normal(K[4],x.shape[:3]))
    if c['offz']: x=x.at[...,2].add(c['offz']*jax.random.normal(K[5],(N,1,33)))
    if c['zs']: x=x.at[...,2].multiply(jnp.exp(U(K[6],-c['zs'],c['zs'])))
    s=U(K[7],c['smin'],c['smax'],(N,1,1,1)); x=x*jnp.concatenate([s,s,jnp.ones_like(s)],-1)
    if c['shift']: x=x.at[...,:2].add(c['shift']*jax.random.normal(K[8],(N,1,33,2)))
    if c['leg']:
        d=jax.random.bernoulli(K[9],c['leg'],(N,)); perm=jax.random.permutation(K[10],N)
        if c['legfix']: d=d&(y!=6)&(y[perm]!=6)
        x=jnp.where((d[:,None,None,None]&(jnp.arange(33)>=25)[None,None,:,None]),x[perm],x)
    if c['hip']:   # 골반을 다른 녹화 것으로 교환 + 비율 흔들기 (스쿼트 제외)
        k1,k2,k3=jax.random.split(jax.random.fold_in(key,99),3); d=jax.random.bernoulli(k1,c['hip'],(N,)); perm=jax.random.permutation(k2,N); d=d&(y!=6)&(y[perm]!=6)
        x=jnp.where((d[:,None,None,None]&((jnp.arange(33)==23)|(jnp.arange(33)==24))[None,None,:,None]),x[perm]*jnp.exp(U(k3,-c['hs'],c['hs'],(N,1,1,1))),x)
    if c['face']:
        d=jax.random.bernoulli(K[11],c['face'],(N,)); perm=jax.random.permutation(K[12],N)
        x=jnp.where((d[:,None,None,None]&(jnp.arange(33)<11)[None,None,:,None]),x[perm],x)
    if c['ldrop']:
        x=x*jax.random.bernoulli(K[13],1-c['ldrop'],(N,1,33,1))
    return x
def flip(x,y,m): return (x*jnp.array([-1,1,1]))[:,:,swapidx(m)],FY[y]
def loss(p,st,x,y1,key,c):
    z,st=fwd(p,st,x,key,c); y1=y1*(1-c['ls'])+c['ls']/7
    w=1+(c['nw']-1)*y1[:,0]
    return -((y1*jax.nn.log_softmax(z)).sum(1)*w).sum()/w.sum(),st
def train(tr,es,c,seed,extra=None,teacher=None,verbose=False):
    c={**BASE,**c}; L=c['L']; key=jax.random.PRNGKey(seed); rng=np.random.default_rng(seed)
    XX,YY=X[tr],Y[tr]
    if extra is not None: XX=np.concatenate([XX,extra[0]]);YY=np.concatenate([YY,extra[1]])
    R,T=np.meshgrid(np.arange(len(XX)),np.arange(60-L+1),indexing='ij'); R,T=R.ravel(),T.ravel()
    cnt=np.bincount(YY[R],minlength=7); mx=int(cnt[cnt>0].min()*4)
    keep=np.concatenate([rng.permutation(np.where(YY[R]==k)[0])[:mx] for k in range(7)]); R,T=R[keep],T[keep]
    XJ=jnp.asarray(XX); YJ=jnp.asarray(YY)
    TJ=None if teacher is None else jnp.asarray(teacher)  # rec,win,7 (logits probs)
    key,k=jax.random.split(key); p,st=init(k); mu=jax.tree.map(jnp.zeros_like,p); nu=mu; ep=p; est=st
    n=len(R); B=c['batch']
    if not c['online']:
        xw=np.stack([XX[R,T+i] for i in range(L)],1); key,k=jax.random.split(key)
        A=np.concatenate([np.asarray(aug(jnp.asarray(xw[i:i+8192]),None,jax.random.fold_in(k,i),c)) for i in range(0,n,8192)])
        fx,fy=flip(jnp.asarray(A),jnp.asarray(YY[R]),c['mouth']); AX=prep(jnp.concatenate([A,fx]),c); AY=jnp.concatenate([YY[R],fy]); n=2*n
    spe=n//B if not c['online'] else int(2*n*c['frac'])//B
    tot=c['epochs']*spe
    def step(s,inp):
        p,st,mu,nu,t,ep,lr0=s; bi,k=inp; k1,k2,k3,k4,k5=jax.random.split(k,5)
        if c['online']:
            r,tt=bi; idx=tt[:,None]+jnp.arange(L)
            if c['stride']:
                sd=jax.random.bernoulli(k3,c['stride'],r.shape); idx=jnp.minimum(tt[:,None]+jnp.arange(L)*(1+sd[:,None]),59)
            x=XJ[r[:,None],idx]; y=YJ[r]; x=aug(x,y,k1,c); fx,fy=flip(x,y,c['mouth']); m=jax.random.bernoulli(k4,.5,y.shape)
            x=prep(jnp.where(m[:,None,None,None],fx,x),c); y1=jax.nn.one_hot(jnp.where(m,fy,y),7)
            if TJ is not None:
                q=TJ[r,tt]; q=jnp.where(m[:,None],q[:,FY],q); y1=c['kd']*q+(1-c['kd'])*y1
            if c['mix']:
                l=jax.random.beta(k5,c['mix'],c['mix'],(x.shape[0],)); l=jnp.maximum(l,1-l); x=l[:,None,None]*x+(1-l)[:,None,None]*x[::-1]; y1=l[:,None]*y1+(1-l)[:,None]*y1[::-1]
        else: x=AX[bi]; y1=jax.nn.one_hot(AY[bi],7)
        (ls,st),g=jax.value_and_grad(loss,has_aux=True)(p,st,x,y1,k2,c); t=t+1
        lr=lr0*(jnp.minimum(1.,t/(2*spe))*.5*(1+jnp.cos(jnp.pi*jnp.minimum(t/tot,1))) if c['cos'] else 1.)
        mu=jax.tree.map(lambda m,g:.9*m+.1*g,mu,g); nu=jax.tree.map(lambda v,g:.999*v+.001*g*g,nu,g)
        a=jnp.sqrt(1-.999**t)/(1-.9**t)
        dec={k:(c['wd'] if k in('k','W') else 0.) for k in p}
        p={k:p[k]-lr*(a*mu[k]/(jnp.sqrt(nu[k])+1e-7)+dec[k]*p[k]) for k in p}
        if c['ema']: ep=jax.tree.map(lambda e,q:c['ema']*e+(1-c['ema'])*q,ep,p)
        return (p,st,mu,nu,t,ep,lr0),ls
    ef=jax.jit(lambda s,b: jax.lax.scan(step,s,b)); lr=c['lr']
    s=(p,st,mu,nu,jnp.array(0.),p,jnp.array(lr))
    if len(es): xe=prep(jnp.asarray(np.stack([X[es][:,t:t+L] for t in range(60-L+1)],1).reshape(-1,L,33,3)),c); ye=np.repeat(Y[es],60-L+1)
    val=jax.jit(lambda p,st: -(jax.nn.log_softmax(fwd(p,st,xe)[0])[jnp.arange(len(ye)),ye]).mean())
    best=(9e9,None,0); wl=0; bl=9e9
    for e in range(c['epochs']):
        key,k=jax.random.split(key)
        if c['online']:
            o=np.concatenate([rng.permutation(n),rng.permutation(n)])[:spe*B].reshape(spe,B); b=(jnp.asarray(R[o]),jnp.asarray(T[o]))
        else: b=jnp.asarray(rng.permutation(n)[:spe*B].reshape(spe,B))
        s,l=ef(s,(b,jax.random.split(k,spe)))
        if c['es']:
            v=float(val(s[0],s[1]))
            if v<best[0]: best=(v,(s[0],s[1]),e)
            if v<bl-1e-4: bl=v;wl=0
            else:
                wl+=1
                if wl>=c['lrp']: lr=max(lr*.5,1e-6); s=s[:6]+(jnp.array(lr),); wl=0
            if e-best[2]>=c['es']: break
        if verbose: print(e,float(l.mean()),flush=True)
    p,st=best[1] if c['es'] else ((s[5] if c['ema'] else s[0]),s[1])
    return p,st,c
def predict(m,Q):
    p,st,c=m; L=c['L']; n=60-L+1
    x=np.stack([Q[:,t:t+L] for t in range(n)],1).reshape(-1,L,33,3)
    return np.asarray(jax.nn.softmax(fwd(p,st,prep(jnp.asarray(x),c))[0])).reshape(len(Q),n,7)
rec=lambda gs: sorted(i for g in gs for i in G[g])
def split(f,part='dev'):
    S=SP if part=='dev' else json.load(open(h(f'split_{part}.json')))
    return rec(S['inner'][str(f)]['train_groups']),rec(S['inner'][str(f)]['early_stop_groups']),rec(S['folds'][f])
