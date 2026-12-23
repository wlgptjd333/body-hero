"""l8f6 시드 0을 게임 모델과 같은 구조의 .keras로 저장(게임 embed와 같은 Keras 3.12에서 실행)."""
import os,sys;os.environ['TF_CPP_MIN_LOG_LEVEL']='3'
import numpy as np,tensorflow as tf,np_model as npm
from paths import *
E=CANDIDATE
m=tf.keras.models.load_model(GAME_MODEL,compile=False)
q=dict(np.load(w('full','l8f6_s0.npz')));W=[q[k].astype(np.float32) for k in('k','b','ga','be','mu','va','W','B')]
assert [x.shape for x in m.get_weights()]==[x.shape for x in W],[x.shape for x in m.get_weights()]
m.set_weights(W);m.save(E);n=tf.keras.models.load_model(E,compile=False)
x=np.load(w('X.npz'))['X'][:,20:24].reshape(-1,4,99);P=n.predict(x,verbose=0)
print('keras',tf.keras.__version__,'params',n.count_params(),'input',n.input_shape,'max diff vs numpy',np.abs(P-npm.pred(q,x)).max(),[ (l.name,l.__class__.__name__) for l in n.layers],os.path.getsize(E))
