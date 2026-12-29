"""
웹캠 → MediaPipe 자세 → 동작 판정 → 게임(Godot)에 UDP로 전송.

게임이 알아서 실행한다. 손으로 켤 때:
  python webcam_bridge.py --preview              미리보기 창 (Q로 종료)
  python webcam_bridge.py --preview --debug      확률 상위 3개도 표시
  python webcam_bridge.py --log play.jsonl       자세와 판정을 파일로 기록
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import threading
import time
from collections import deque
from typing import Optional

os.environ.setdefault("GLOG_minloglevel", "2")

import cv2
import numpy as np
from mediapipe.tasks import python as mp_tasks
from mediapipe.tasks.python import vision
from mediapipe.tasks.python.vision.core import image as mp_image

from action_decider import ATTACKS, SENSITIVITIES, ActionDecider
from arm_motion import ArmMotion, PowerMeter
from cv_capture import BACKENDS, crop_to_4_3, open_cv_video_capture
from game_link import GameLink
from player_tracker import ZONE_MARGIN, PlayerTracker
from pose_class_names import POSE_CLASS_NAMES
from pose_model import PoseModel
from pose_normalize import normalize_landmarks_flat

HERE = os.path.dirname(os.path.abspath(__file__))
FPS = 30
BLINK_SEC = 1.0          # 화면이 이보다 짧게 끊긴 것은 알리지 않는다
LOAD_SEC = 60.0          # 자세 모델을 이만큼 못 열면 끝낸다. 게임이 다시 켠다
FIRST_FRAME_SEC = 15.0   # 카메라가 열리고도 첫 화면이 이만큼 안 오면 다시 연다
STUCK_SEC = 5.0          # 잘 나오던 화면이 이만큼 끊기면 다시 연다
WIDTH, HEIGHT = 480, 360
WINDOW = "Body Hero Webcam"
# 게임 화면에 그릴 상반신: 코, 어깨, 팔꿈치, 손목, 골반 (게임의 pose_view.gd와 순서가 같아야 한다)
POSE_POINTS = (0, 11, 12, 13, 14, 15, 16, 23, 24)
BONES = ((11, 12), (11, 13), (13, 15), (12, 14), (14, 16), (11, 23), (12, 24), (23, 24), (23, 25), (25, 27), (24, 26), (26, 28))


class LatestFrame:
    """카메라를 계속 읽어 가장 새 프레임만 남긴다. 처리가 밀려도 옛 화면이 쌓여 늦어지지 않는다."""

    def __init__(self, cap) -> None:
        self._cap = cap
        self._cond = threading.Condition()
        self._frame = None
        self._run = True
        self.failed = False
        self._thread = threading.Thread(target=self._loop, daemon=True)
        self._thread.start()

    def _loop(self) -> None:
        misses = 0
        while self._run:
            ok, frame = self._cap.read()
            if ok:
                misses = 0
                with self._cond:
                    self._frame = frame
                    self._cond.notify()
                continue
            misses += 1
            if misses > 60:
                self.failed = True
                return
            time.sleep(0.03)

    def get(self, timeout: float = 0.2):
        with self._cond:
            if self._frame is None:
                self._cond.wait(timeout)
            frame, self._frame = self._frame, None
            return frame

    def close(self) -> None:
        self._run = False
        self._thread.join(timeout=1.0)
        self._cap.release()


class Recognizer:
    """자세 랜드마크 목록을 받아 동작을 낸다. 카메라 없이도 그대로 돌릴 수 있다."""

    def __init__(self, model, sensitivity: str = "normal") -> None:
        self.model = model
        self.tracker = PlayerTracker()
        self.decider = ActionDecider(SENSITIVITIES[sensitivity])
        self.probs: Optional[np.ndarray] = None
        self.player = None
        self.flat: Optional[list] = None
        self._window: deque = deque(maxlen=model.seq_len)
        self.arms = ArmMotion()
        self.power = PowerMeter(self.arms)
        self.power_changed = False   # 직전에 보낸 공격의 세기가 이번 프레임에 고쳐졌다

    def step(self, poses, now: float) -> Optional[str]:
        self.player = self.tracker.update(poses)
        self.probs = None
        if self.player is not None:
            self.flat = normalize_landmarks_flat(self.player)
            self.arms.update(self.flat, now)
            self._window.append(self.flat)
            if len(self._window) == self.model.seq_len:
                self.probs = self.model.predict(np.asarray([self._window], np.float32))[0]
        elif not self.tracker.anyone:
            self._window.clear()
            self.arms.clear()
            self.decider.lost()
        self.power_changed = self.power.refine()
        action = self.decider.step(self.probs, self.arms, now, self.tracker.in_zone)
        if action in ATTACKS:
            self.power.start(action)
            self.power_changed = False
        return action

    @property
    def status(self) -> str:
        if self.tracker.in_zone:
            return "ready"
        return "no_person" if self.player is None else "off_center"


def create_landmarker():
    # 경로를 넘기면 Windows에서 한글이 든 폴더(사용자 이름 등)의 파일을 열지 못하므로 내용을 넘긴다
    with open(os.path.join(HERE, "pose_landmarker.task"), "rb") as f:
        model = f.read()
    opts = vision.PoseLandmarkerOptions(
        base_options=mp_tasks.BaseOptions(model_asset_buffer=model),
        running_mode=vision.RunningMode.VIDEO,
        num_poses=3,
        min_pose_detection_confidence=0.55,
        min_tracking_confidence=0.7,
        min_pose_presence_confidence=0.5,
    )
    return vision.PoseLandmarker.create_from_options(opts)


def to_square(small: np.ndarray) -> np.ndarray:
    """MediaPipe는 정사각형을 기대한다. 위아래를 검게 채운다."""
    pad = (WIDTH - HEIGHT) // 2
    return cv2.copyMakeBorder(small, pad, pad, 0, 0, cv2.BORDER_CONSTANT, value=(0, 0, 0))


def pose_for_game(lm) -> list:
    return [v for i in POSE_POINTS for v in (int(lm[i].x * 1000), int(lm[i].y * 1000))]


def draw_preview(img: np.ndarray, rec: Recognizer, debug: bool) -> None:
    pad = (WIDTH - HEIGHT) // 2
    ok = rec.tracker.in_zone
    for x in (ZONE_MARGIN, 1.0 - ZONE_MARGIN):
        cv2.line(img, (int(x * WIDTH), 0), (int(x * WIDTH), HEIGHT), (0, 255, 200) if ok else (80, 80, 180), 1)
    if rec.player is not None:
        pt = [(int(p.x * WIDTH), int(p.y * WIDTH) - pad) for p in rec.player]
        for a, b in BONES:
            cv2.line(img, pt[a], pt[b], (0, 255, 100), 2)
    label = rec.decider.label
    cv2.putText(img, label, (12, 36), cv2.FONT_HERSHEY_DUPLEX, 1.1, (255, 255, 255) if label == "none" else (0, 255, 0), 2)
    if debug and rec.probs is not None:
        for n, i in enumerate(np.argsort(rec.probs)[::-1][:3]):
            cv2.putText(img, f"{POSE_CLASS_NAMES[i]} {rec.probs[i]:.2f}", (12, 64 + 20 * n), cv2.FONT_HERSHEY_SIMPLEX, 0.5, (200, 200, 255), 1)


class PlayLog:
    """프레임(f), 자세(a), 끊김(c), 보낸 동작(s)을 한 줄씩. experiments/의 채점 코드가 읽는 형식."""

    def __init__(self, path: Optional[str]) -> None:
        self._f = open(path, "a", encoding="utf-8") if path else None

    def write(self, kind: str, i: int, data=None) -> None:
        if self._f is None:
            return
        rec = {"k": kind, "t": time.perf_counter(), "i": i}
        if data is not None:
            rec["d"] = data
        self._f.write(json.dumps(rec, separators=(",", ":")) + "\n")

    def close(self) -> None:
        if self._f:
            self._f.close()


def wait_and_report(link: GameLink, status: str, seconds: float) -> None:
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        link.send(status)
        time.sleep(0.2)


def run(args, link: GameLink, log: PlayLog) -> int:
    link.send("loading")
    loaded: dict = {}

    def load() -> None:
        try:
            loaded["lm"] = create_landmarker()
        except BaseException as e:  # 스레드 밖에서 다시 던진다
            loaded["err"] = e

    loader = threading.Thread(target=load, daemon=True)
    loader.start()
    cap, note = open_cv_video_capture(args.camera_index, args.camera_backend)
    if not cap.isOpened():
        print(f"카메라 {args.camera_index}번을 열 수 없습니다.", flush=True)
        wait_and_report(link, "no_camera", 1.0)
        return 3
    print(f"카메라 {args.camera_index}번 열림 ({note})", flush=True)
    rec = Recognizer(PoseModel(os.path.join(HERE, "pose_model.npz")), args.sensitivity)
    began = time.monotonic()
    while loader.is_alive():
        if time.monotonic() - began > LOAD_SEC:
            print("자세 모델을 여는 데 너무 오래 걸려 끝냅니다.", flush=True)
            os._exit(4)   # 멈춘 스레드가 있어 보통 방법으로는 끝나지 않을 수 있다
        link.send("loading")
        loader.join(0.2)
    if "err" in loaded:
        raise loaded["err"]
    landmarker = loaded["lm"]
    frames = LatestFrame(cap)
    times: deque = deque(maxlen=30)
    i = 0
    last_frame = time.monotonic()
    print("준비 완료", flush=True)
    try:
        while True:
            if args.exit_with_game and not link.game_alive():
                print("게임이 꺼져 종료합니다.", flush=True)
                return 0
            frame = frames.get()
            if frame is None:
                gap = time.monotonic() - last_frame
                if frames.failed or gap > (STUCK_SEC if i else FIRST_FRAME_SEC):
                    wait_and_report(link, "no_camera", 1.0)
                    return 3
                if i == 0:
                    link.send("loading")   # 카메라가 켜지는 데 몇 초 걸리기도 한다
                elif gap > BLINK_SEC:
                    link.send("no_camera")
                continue
            last_frame = time.monotonic()
            small = cv2.resize(cv2.flip(crop_to_4_3(frame), 1), (WIDTH, HEIGHT))
            img = mp_image.Image(image_format=mp_image.ImageFormat.SRGB, data=cv2.cvtColor(to_square(small), cv2.COLOR_BGR2RGB))
            # 학습·실측 데이터를 모은 때와 같게, 시각은 프레임 번호로 준다 (MediaPipe의 좌표 평활이 이 값을 쓴다)
            poses = landmarker.detect_for_video(img, int(i * 1000 / FPS)).pose_landmarks
            i += 1
            now = time.monotonic()
            times.append(now)
            action = rec.step(poses, now)
            if rec.power_changed:
                link.set_power(rec.power.value)
            if action:
                link.add_action(action, rec.power.value if action in ATTACKS else 1.0)
            fps = (len(times) - 1) / (times[-1] - times[0]) if len(times) > 1 and times[-1] > times[0] else 0.0
            link.send(rec.status, rec.decider.guarding and rec.tracker.in_zone, fps, pose_for_game(rec.player) if rec.player is not None else None)
            log.write("f", i)
            if rec.player is not None:
                log.write("a", i, [round(float(v), 5) for v in rec.flat])
            elif not rec.tracker.anyone:
                log.write("c", i)
            if action:
                log.write("s", -1, action)
                print(f"  [동작] {action} 세기 {rec.power.value:.2f}", flush=True)
            if args.preview:
                draw_preview(small, rec, args.debug)
                cv2.imshow(WINDOW, small)
                if cv2.waitKey(1) & 0xFF == ord("q"):
                    return 0
    finally:
        frames.close()
        landmarker.close()
        if args.preview:
            cv2.destroyAllWindows()


def main() -> int:
    ap = argparse.ArgumentParser(description="Body Hero 웹캠 동작 인식")
    ap.add_argument("--camera-index", type=int, default=0)
    ap.add_argument("--camera-backend", choices=BACKENDS, default="auto")
    ap.add_argument("--sensitivity", choices=list(SENSITIVITIES), default="normal")
    ap.add_argument("--preview", action="store_true", help="미리보기 창")
    ap.add_argument("--debug", action="store_true", help="미리보기에 확률 상위 3개 표시")
    ap.add_argument("--log", metavar="FILE", help="자세와 판정을 JSONL로 기록")
    ap.add_argument("--sid", type=int, default=0, help="패킷에 넣을 번호 (게임이 켤 때 씀)")
    ap.add_argument("--exit-with-game", action="store_true", help="게임이 꺼지면 따라서 종료 (게임이 켤 때 씀)")
    args = ap.parse_args()
    for out in (sys.stdout, sys.stderr):
        if out is not None:
            out.reconfigure(errors="replace")   # 한글을 못 쓰는 콘솔에서도 멈추지 않게
    link, log = GameLink(sid=args.sid), PlayLog(args.log)
    try:
        return run(args, link, log)
    except KeyboardInterrupt:
        return 0
    finally:
        log.close()
        link.close()


if __name__ == "__main__":
    sys.exit(main())
