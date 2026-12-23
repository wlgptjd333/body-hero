import play,numpy as np;tf=play.tf
def load(ps): return [tf.keras.models.load_model(p,compile=False) for p in ps]
G={'새 기준':[f'{play.R}/out/fixed_base_s{s}.keras' for s in range(42,47)],'예전 기준':[f'{play.BH}/experiments/fixed_split/results/model_gap_seq4_seed{s}.keras' for s in range(42,47)],'회전30':[f'{play.R}/out/fixed_yaw30_s{s}.keras' for s in range(42,47)]}
for n,ps in G.items():
    ms=load(ps);f=lambda w:np.mean([m.predict(w,batch_size=8192,verbose=0) for m in ms],0)
    o,fa=play.trials(f);q=play.summ(o,fa);print(n,'5개 평균:',{k:q[k] for k in('angle_upR','angle_upL','angle_punch','cued_first','upper_first','fast','lat','rest_pm','idle_n')},flush=True)
