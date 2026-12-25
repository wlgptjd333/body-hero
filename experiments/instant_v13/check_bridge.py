"""실제 tools/webcam_bridge.py의 Recognizer를 녹화 랜드마크로 돌려 나가는 동작을 모은다 (카메라·MediaPipe만 뺀 전체).

단독 실행: python check_bridge.py            (인식이 잠깐 끊길 때 공격이 잘못 나가지 않는지 확인)
"""
import os, sys, types
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "generalize_v12"))
from paths import REPO
sys.path.insert(0, os.path.join(REPO, "tools"))
sys.dont_write_bytecode = True
import numpy as np


def run_bridge(records, model, sensitivity="normal", powers=None):
    """records: [(t, 'a'|'c', 99개 좌표|None[, 화면 가로 위치])] → [(t, 동작)]. 가드는 guard / guard_end로 나온다.
    powers에 목록을 주면 공격마다 (이름, 내보낼 때 세기, 두 프레임 뒤 고친 세기)를 담는다."""
    import webcam_bridge as W
    rec = W.Recognizer(W.PoseModel(model), sensitivity); out = []; g = False
    for t, k, d, *cx in records:
        cx = cx[0] if cx else 0.5; poses = []
        if k == "a":
            poses = [[types.SimpleNamespace(x=cx + a, y=0.4 + b, z=c) for a, b, c in np.asarray(d, float).reshape(33, 3) * 0.1]]
        a = rec.step(poses, t)
        if rec.decider.guarding != g:
            g = not g; out.append((t, "guard" if g else "guard_end"))
        if powers is not None:
            if rec.power_changed and powers:
                powers[-1][2] = rec.power.value
            if a in W.ATTACKS:
                powers.append([a, rec.power.value, rec.power.value])
        if a: out.append((t, a))
    return out


def timeline(parts):
    """[(자세 배열|None, 프레임 수, 화면 가로 위치)] → 30 FPS 기록"""
    rec = []; t = 100.0
    for pose, n, cx in parts:
        for i in range(n):
            rec.append((t, "c" if pose is None else "a", None if pose is None else pose[i], cx)); t += 1 / 30
    return rec


if __name__ == "__main__":
    import trainer as T
    m = os.path.join(REPO, "tools", "pose_model.npz")
    rest = T.X[np.where(T.Y == 0)[0][0]].reshape(60, 99)
    held = away = n = 0
    for k in (2, 3):
        for r in np.where(T.Y == k)[0][:40]:
            p = T.X[r].reshape(60, 99); n += 1
            # 팔을 뻗고 있는 동안 5프레임 끊김: 한 번 뻗었으니 두 번 나가면 안 된다
            held += len(run_bridge(timeline([(rest, 20, .5), (p, 12, .5), (None, 5, .5), (p, 12, .5)]), m)) > 1
            # 화면 가장자리(판정 구역 밖)에서 펀치 → 사라짐 → 가운데에서 쉬는 자세: 나가면 안 된다
            away += len(run_bridge(timeline([(rest, 20, .1), (p, 12, .1), (None, 70, .5), (rest, 30, .5)]), m)) != 0
    print(f"뻗은 채 끊김에서 2회 이상: {held}/{n}, 구역 밖 펀치가 뒤늦게 나감: {away}/{n}")
