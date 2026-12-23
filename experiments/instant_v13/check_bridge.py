"""실제 tools/udp_send_webcam_ml.py의 main()을 녹화 랜드마크로 돌려 UDP로 나가는 동작을 모은다.

카메라·MediaPipe·시계만 가짜로 바꾸고 추적, 버퍼, 판정, 전송 로직은 그대로 쓴다.
단독 실행: python check_bridge.py            (인식이 잠깐 끊길 때 공격이 잘못 나가지 않는지 확인)
"""
import os, sys, types
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "generalize_v12"))
from paths import REPO
sys.path.insert(0, os.path.join(REPO, "tools"))
sys.dont_write_bytecode = True
import numpy as np


def run_bridge(records, model, profile="instant", extra=()):
    """records: [(t, 'a'|'c', 99개 좌표|None[, 화면 가로 위치])] → [(t, 동작)]"""
    import udp_send_webcam_ml as U
    clock = [records[0][0] - 1.0]
    pos = [0]
    sent = []

    class Time(types.ModuleType):
        def __getattr__(self, k):
            import time as T
            return getattr(T, k)
    ft = Time("time"); ft.time = lambda: clock[0]
    # 로딩 대기 중에는 실제로 쉬어야 다른 스레드가 끝난다
    import time as T
    ft.sleep = lambda s: T.sleep(0.002) if pos[0] == 0 else None

    class Cap:
        def isOpened(self): return True
        def read(self):
            if pos[0] >= len(records): raise KeyboardInterrupt
            return True, np.zeros((48, 64, 3), np.uint8)
        def release(self): pass

    class LM:
        def detect_for_video(self, img, ts):
            t, k, d, *cx = records[pos[0]]; cx = cx[0] if cx else 0.5; pos[0] += 1; clock[0] = t
            if k != "a": return types.SimpleNamespace(pose_landmarks=[])
            p = np.asarray(d, float).reshape(33, 3) * 0.1
            return types.SimpleNamespace(pose_landmarks=[[types.SimpleNamespace(x=cx + a, y=0.4 + b, z=c, visibility=1.0) for a, b, c in p]])
        def close(self): pass

    class Sock:
        def sendto(self, b, addr): sent.append((clock[0], b.decode()))
        def close(self): pass
    keep = {k: getattr(U, k) for k in ("time", "open_cv_video_capture", "socket", "vision", "make_mp_image") if hasattr(U, k)}
    U.time = ft
    U.open_cv_video_capture = lambda *a, **k: (Cap(), "replay")
    U.socket = types.SimpleNamespace(socket=lambda *a: Sock(), AF_INET=0, SOCK_DGRAM=0)
    V = keep["vision"]
    U.vision = types.SimpleNamespace(PoseLandmarker=types.SimpleNamespace(create_from_options=lambda o: LM()), PoseLandmarkerOptions=lambda **k: None, RunningMode=V.RunningMode)
    U._ema_logits = U._active_state = U._last_pred = None
    argv = sys.argv
    sys.argv = ["bridge", "--headless", "--profile", profile, "--skip-guard-single", "--seq-model", model, *extra]
    out = sys.stdout
    try:
        sys.stdout = open(os.devnull, "w")
        U.main()
    except KeyboardInterrupt:
        pass
    finally:
        sys.stdout = out; sys.argv = argv
        for k, v in keep.items(): setattr(U, k, v)
    assert pos[0] == len(records), f"{pos[0]}/{len(records)} 프레임만 처리됨"
    return sent


def timeline(parts):
    """[(자세 배열|None, 프레임 수, 화면 가로 위치)] → 30 FPS 기록"""
    rec = []; t = 100.0
    for pose, n, cx in parts:
        for i in range(n):
            rec.append((t, "c" if pose is None else "a", None if pose is None else pose[i], cx)); t += 1 / 30
    return rec


if __name__ == "__main__":
    import trainer as T
    m = os.path.join(REPO, "tools", "pose_classifier_instant.npz")
    rest = T.X[np.where(T.Y == 0)[0][0]].reshape(60, 99)
    held = away = n = 0
    for k in (2, 3):
        for r in np.where(T.Y == k)[0][:40]:
            p = T.X[r].reshape(60, 99); n += 1
            # 팔을 뻗고 있는 동안 5프레임 끊김: 한 번 뻗었으니 두 번 나가면 안 된다
            held += len(run_bridge(timeline([(rest, 20, .5), (p, 12, .5), (None, 5, .5), (p, 12, .5)]), m)) > 1
            # 화면 가장자리(판정 구역 밖)에서 펀치 → 사라짐 → 가운데에서 쉬는 자세: 나가면 안 된다
            away += len(run_bridge(timeline([(rest, 20, .15), (p, 12, .15), (None, 70, .5), (rest, 30, .5)]), m)) != 0
    print(f"뻗은 채 끊김에서 2회 이상: {held}/{n}, 구역 밖 펀치가 뒤늦게 나감: {away}/{n}")
