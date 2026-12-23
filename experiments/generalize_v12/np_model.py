import zipfile,io,h5py,numpy as np
def load(path):
    f=h5py.File(io.BytesIO(zipfile.ZipFile(path).read('model.weights.h5')),'r'); w={}
    f.visititems(lambda n,o: w.__setitem__(n,o[()]) if isinstance(o,h5py.Dataset) else None)
    w={k:v for k,v in w.items() if 'optimizer' not in k}
    g=lambda s,i:next(v for k,v in w.items() if s in k and k.endswith(f'vars/{i}'))
    return dict(k=g('conv1d',0),b=g('conv1d',1),ga=g('batch_norm',0),be=g('batch_norm',1),mu=g('batch_norm',2),va=g('batch_norm',3),W=g('layers/dense',0),B=g('layers/dense',1))
def pred(m,x):
    # x: N,L,99
    x=np.pad(x,((0,0),(1,1),(0,0))); L=x.shape[1]-2
    h=sum(x[:,i:i+L]@m['k'][i] for i in range(3))+m['b']; h=np.maximum(h,0)
    h=(h-m['mu'])/np.sqrt(m['va']+1e-3)*m['ga']+m['be']
    z=h.mean(1)@m['W']+m['B']; z-=z.max(1,keepdims=True); e=np.exp(z); return (e/e.sum(1,keepdims=True)).astype(np.float32)
