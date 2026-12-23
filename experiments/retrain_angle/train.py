# -*- coding: utf-8 -*-
"""재학습 비교. 학습 설정은 run_groupcv.py / run_experiment.py와 같고, 학습 데이터 조건만 바꾼다.
BH_PLAN: cv(묶음 단위 5겹) 또는 fixed(v1.1과 같은 고정 분할)"""
import os, sys, json, time, random, gc
os.environ["TF_CPP_MIN_LOG_LEVEL"] = "3"; os.environ["CUDA_VISIBLE_DEVICES"] = "-1"; os.environ["TF_ENABLE_ONEDNN_OPTS"] = "0"
import numpy as np, tensorflow as tf
tf.config.threading.set_intra_op_parallelism_threads(1); tf.config.threading.set_inter_op_parallelism_threads(1)
tf.config.experimental.enable_op_determinism(); tf.get_logger().setLevel("ERROR")
from common import BH, META, OUT, poses
X_all = poses(); meta = json.load(open(META, encoding="utf8"))["recordings"]
C = ["none", "guard", "punch_l", "punch_r", "upper_l", "upper_r", "squat"]; L = 4
Y = np.array([C.index(r["label"]) for r in meta])
fr = lambda r: X_all[meta[r]["start_index"]:meta[r]["start_index"] + meta[r]["frame_count"]]
LR_PAIRS = [(1, 4), (2, 5), (3, 6), (7, 8), (11, 12), (13, 14), (15, 16), (17, 18), (19, 20), (21, 22), (23, 24), (25, 26), (27, 28), (29, 30), (31, 32)]
FLIP = {2: 3, 3: 2, 4: 5, 5: 4}
KZ = 0.4          # MediaPipe 깊이 과장 보정: 팔 길이가 자세와 무관하게 일정해지는 배율

def broken():
    """관절 추적이 깨진 녹화: 한 프레임에 팔 관절이 어깨너비의 5배 넘게 튀거나 위팔 길이가 중앙값의 4배를 넘음 (모델 예측은 쓰지 않음)"""
    out = []
    for r in range(len(meta)):
        F = fr(r).reshape(-1, 33, 3)
        j = np.percentile(np.linalg.norm(np.diff(F[:, 11:17], axis=0), axis=2).max(1), 95)
        b = max((lambda v: v.max() / np.median(v))(np.linalg.norm(F[:, a] - F[:, c], axis=1)) for a, c in ((13, 11), (14, 12)))
        if j > 5 or b > 4: out.append(r)
    return out
BROKEN = broken()

def yaw(X, deg, rng, p=0.5):
    """창(4프레임) 단위로 몸을 세로축으로 돌린 뒤 게임과 같은 방식(어깨 중심, 어깨너비)으로 다시 정규화한다."""
    V = X.reshape(len(X), L, 33, 3).copy(); th = np.radians(rng.uniform(-deg, deg, len(X))) * (rng.random(len(X)) < p)
    c, s = np.cos(th)[:, None, None], np.sin(th)[:, None, None]
    hip = V[:, :, 23:25, 0].mean(2, keepdims=True); x = V[..., 0] - hip; z = V[..., 2] * KZ
    x2 = x * c + z * s; z2 = (-x * s + z * c) / KZ; y = V[..., 1]
    w = np.hypot(x2[..., 11] - x2[..., 12], y[..., 11] - y[..., 12])[..., None]
    cx = x2[..., 11:13].mean(-1, keepdims=True); cy = y[..., 11:13].mean(-1, keepdims=True)
    N = np.stack([(x2 - cx) / w, (y - cy) / w, z2 / w], -1)
    ok = (th != 0) & (w.min((1, 2)) > 0.4)      # 거의 옆모습이 되면 정규화 값이 폭발하므로 원래 창을 쓴다
    V[ok] = N[ok]
    return V.reshape(X.shape).astype(np.float32)

def seqs(rids):
    X = []; y = []
    for r in rids:
        F = fr(r); X += [F[t - L + 1:t + 1] for t in range(L - 1, len(F))]; y += [Y[r]] * (len(F) - L + 1)
    return np.asarray(X, np.float32), np.asarray(y, np.int64)

def balance(X, y, seed):
    rng = np.random.default_rng(seed); cnt = {c: int((y == c).sum()) for c in range(7) if (y == c).sum()}; mx = int(min(cnt.values()) * 4.0); sel = []
    for c in range(7):
        i = np.where(y == c)[0]
        if len(i) > mx: i = rng.choice(i, size=mx, replace=False)
        sel.extend(i.tolist())
    sel = np.asarray(sel); rng.shuffle(sel); return X[sel], y[sel]

def augment(X, y, seed):
    rng = np.random.default_rng(seed); A = X.copy() + rng.normal(0, .03, size=X.shape).astype(np.float32)
    s = rng.uniform(.8, 1.2, size=(len(A), 1, 1)).astype(np.float32); A[:, :, 0::3] *= s; A[:, :, 1::3] *= s
    Fp = A.copy(); Fp[:, :, 0::3] *= -1
    for a, b in LR_PAIRS:
        t = Fp[:, :, a * 3:a * 3 + 3].copy(); Fp[:, :, a * 3:a * 3 + 3] = Fp[:, :, b * 3:b * 3 + 3]; Fp[:, :, b * 3:b * 3 + 3] = t
    yf = y.copy()
    for a, b in FLIP.items(): yf[y == a] = b
    return np.concatenate([A, Fp]), np.concatenate([y, yf])

def build():
    i = tf.keras.Input(shape=(L, 99)); x = tf.keras.layers.Conv1D(64, 3, padding="same", activation="relu")(i)
    x = tf.keras.layers.BatchNormalization()(x); x = tf.keras.layers.Dropout(.25)(x); x = tf.keras.layers.GlobalAveragePooling1D()(x); x = tf.keras.layers.Dropout(.30)(x)
    m = tf.keras.Model(i, tf.keras.layers.Dense(7, activation="softmax")(x))
    m.compile(tf.keras.optimizers.Adam(1e-3), "sparse_categorical_crossentropy", metrics=["accuracy"], steps_per_execution=100, jit_compile=False); return m

COND = {"base": (0, 0), "clean": (1, 0), "yaw30": (0, 30), "both": (1, 30), "yaw15": (0, 15)}
def run(name, cond, tr, es, te, seed):
    lock = f"{OUT}/{name}.lock"
    try: os.mkdir(lock)
    except FileExistsError: return
    cl, deg = COND[cond]
    if cl: tr = [r for r in tr if r not in BROKEN]
    random.seed(seed); np.random.seed(seed); tf.keras.utils.set_random_seed(seed); tf.keras.backend.clear_session(); gc.collect()
    X, y = seqs(tr); X, y = balance(X, y, seed)
    if deg: X = yaw(X, deg, np.random.default_rng(1000 + seed))
    X, y = augment(X, y, seed); Xe, ye = seqs(es); m = build(); t = time.time()
    h = m.fit(X, y, validation_data=(Xe, ye), epochs=120, batch_size=32, shuffle=True, verbose=0, callbacks=[
        tf.keras.callbacks.EarlyStopping(monitor="val_loss", patience=22, restore_best_weights=True),
        tf.keras.callbacks.ReduceLROnPlateau(monitor="val_loss", factor=.5, patience=7, min_lr=1e-6)])
    Xt, yt = seqs(te); P = m.predict(Xt, batch_size=8192, verbose=0); q = P.argmax(1); i = 0; ra = {}
    for r in te: n = meta[r]["frame_count"] - L + 1; ra[r] = float((q[i:i + n] == Y[r]).mean()); i += n
    cm = np.zeros((7, 7), int); np.add.at(cm, (yt, q), 1); m.save(f"{OUT}/{name}.keras")
    json.dump(dict(name=name, cond=cond, seed=seed, acc=float((q == yt).mean()), rec_acc=ra, cm=cm.tolist(), epochs=len(h.history["loss"]), sec=time.time() - t, n_train=len(X)), open(f"{OUT}/{name}.json", "w"))
    print(name, round(float((q == yt).mean()) * 100, 2), len(h.history["loss"]), "epoch", round(time.time() - t), "s", flush=True)

if __name__ == "__main__":
    plan = os.environ.get("BH_PLAN", "fixed"); seeds = range(42, 47)
    if plan == "info":
        print("추적 깨짐", len(BROKEN), [(r, C[Y[r]]) for r in BROKEN]); X, y = seqs(range(700, 720)); Z = yaw(X, 30, np.random.default_rng(0), 1.0).reshape(-1, 4, 33, 3)
        print("회전 뒤 어깨 깊이차 5/50/95", np.percentile(Z[..., 11, 2] - Z[..., 12, 2], [5, 50, 95]).round(2), "어깨 폭", np.hypot(Z[..., 11, 0] - Z[..., 12, 0], Z[..., 11, 1] - Z[..., 12, 1]).mean().round(3)); 
        assert np.allclose(yaw(X, 0, np.random.default_rng(0), 1.0), X); sys.exit()
    if plan == "fixed":
        s = json.load(open(BH + "/experiments/fixed_split/results/recording_split.json")); tr, va = s["train_record_ids"], s["validation_record_ids"]
        for sd in seeds:
            for c in COND: run(f"fixed_{c}_s{sd}", c, tr, va, va, sd)
    else:
        s = json.load(open(BH + "/experiments/extra_v15/results_groupcv/groupcv_split.json")); g = s["groups"]; ids = lambda q: sorted(i for k in q for i in g[k])
        for sd in seeds:
            for f in range(5):
                for c in ("base", "yaw30", "clean", "both"): run(f"cv_{c}_f{f}_s{sd}", c, ids(s["inner"][str(f)]["train_groups"]), ids(s["inner"][str(f)]["early_stop_groups"]), ids(s["folds"][f]), sd * 10 + f)
