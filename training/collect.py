"""
학습용 자세 녹화: 번호 키를 누르면 1초 뒤부터 녹화하고, 모든 프레임을 그 동작으로 저장한다.

  python collect.py                      2초짜리 녹화
  python collect.py --duration 20        20초를 이어 녹화해 2초씩 나눠 저장
  python collect.py --camera-index 1

키: 0 none, 1 guard, 2 punch_l, 3 punch_r, 4 upper_l, 5 upper_r, 6 squat
    Backspace 마지막 녹화 지우기, Q 끝내기. 녹화할 때마다 바로 저장된다.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import time
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
TOOLS = os.path.join(os.path.dirname(HERE), "tools")
sys.path.insert(0, TOOLS)
os.environ.setdefault("GLOG_minloglevel", "2")

import cv2  # noqa: E402
from mediapipe.tasks import python as mp_tasks  # noqa: E402
from mediapipe.tasks.python import vision  # noqa: E402
from mediapipe.tasks.python.vision.core import image as mp_image  # noqa: E402

from cv_capture import BACKENDS, open_cv_video_capture  # noqa: E402
from pose_class_names import POSE_CLASS_NAMES  # noqa: E402
from pose_normalize import normalize_landmarks_flat  # noqa: E402

DATA = os.path.join(HERE, "pose_data.json")
META = os.path.join(HERE, "pose_recordings_meta.json")
FPS = 30
CLIP = 60            # 녹화 하나 = 60프레임(2초)
DELAY_SEC = 1.0      # 키에서 손을 떼고 자세를 잡는 시간
MAX_PAD = 10         # 사람을 놓친 프레임이 이보다 많으면 버린다
WINDOW = "Body Hero 녹화"
BONES = ((11, 12), (11, 13), (13, 15), (12, 14), (14, 16), (11, 23), (12, 24), (23, 24), (23, 25), (25, 27), (24, 26), (26, 28))


class Store:
    """pose_data.json(프레임)과 pose_recordings_meta.json(녹화 구간)을 짝을 맞춰 읽고 쓴다."""

    def __init__(self, data_path: str = DATA, meta_path: str = META) -> None:
        self.paths = data_path, meta_path
        self.frames: list = []
        self.clips: list = []
        if os.path.exists(data_path) and os.path.exists(meta_path):
            with open(data_path, encoding="utf-8") as f:
                self.frames = json.load(f)
            with open(meta_path, encoding="utf-8") as f:
                self.clips = json.load(f)["recordings"]

    def add(self, label: str, clip: list) -> None:
        self.clips.append({"label": label, "start_index": len(self.frames), "frame_count": len(clip)})
        self.frames += [{"label": label, "landmarks": p} for p in clip]

    def undo(self) -> None:
        if self.clips:
            self.frames = self.frames[:self.clips.pop()["start_index"]]

    def save(self) -> None:
        # 둘 다 임시 파일로 쓴 뒤에 바꿔치기해서, 도중에 꺼져도 기존 파일이 깨지지 않는다
        for path, obj in zip(self.paths, (self.frames, {"recordings": self.clips})):
            with open(path + ".tmp", "w", encoding="utf-8") as f:
                json.dump(obj, f, ensure_ascii=False, indent=2)
        for path in self.paths:
            os.replace(path + ".tmp", path)

    def summary(self) -> str:
        n = Counter(c["label"] for c in self.clips)
        return "  ".join(f"{k}:{n[k]}" for k in POSE_CLASS_NAMES if n[k])


class Camera:
    def __init__(self, index: int, backend: str) -> None:
        self.cap, self.note = open_cv_video_capture(index, backend)
        self.lm = vision.PoseLandmarker.create_from_options(vision.PoseLandmarkerOptions(
            base_options=mp_tasks.BaseOptions(model_asset_path=os.path.join(TOOLS, "pose_landmarker.task")),
            running_mode=vision.RunningMode.VIDEO, num_poses=1))
        self.n = 0

    def read(self):
        """(보여 줄 화면, 정규화한 자세 99개 또는 None)"""
        ok, frame = self.cap.read()
        if not ok:
            time.sleep(0.02)
            return None, None
        img = cv2.resize(cv2.flip(frame, 1), (640, 480))
        self.n += 1
        found = self.lm.detect_for_video(
            mp_image.Image(image_format=mp_image.ImageFormat.SRGB, data=cv2.cvtColor(img, cv2.COLOR_BGR2RGB)),
            self.n * 1000 // FPS).pose_landmarks
        if not found:
            return img, None
        pt = [(int(p.x * 640), int(p.y * 480)) for p in found[0]]
        for a, b in BONES:
            cv2.line(img, pt[a], pt[b], (0, 255, 100), 2)
        return img, normalize_landmarks_flat(found[0])

    def close(self) -> None:
        self.cap.release()
        self.lm.close()


def show(img, text: str, progress: float = 0.0) -> int:
    cv2.putText(img, text, (16, 36), cv2.FONT_HERSHEY_SIMPLEX, 0.7, (255, 255, 255), 2)
    cv2.rectangle(img, (0, 470), (int(640 * progress), 480), (0, 200, 255), -1)
    cv2.imshow(WINDOW, img)
    return cv2.waitKey(1) & 0xFF


def record(cam: Camera, label: str, n: int):
    """n프레임을 녹화한다. Q를 누르거나 사람을 너무 많이 놓치면 None."""
    start = time.monotonic()
    while (gone := time.monotonic() - start) < DELAY_SEC:
        img, _ = cam.read()
        if img is not None and show(img, f"{label}: ready", gone / DELAY_SEC) == ord("q"):
            return None
    out: list = []
    for i in range(n):
        img, pose = cam.read()
        if pose is not None:
            out.append(pose)
        if img is not None and show(img, f"{label}: REC {i + 1}/{n}", (i + 1) / n) == ord("q"):
            return None
    if len(out) < n - MAX_PAD * (n // CLIP):
        print(f"  사람을 놓친 프레임이 많아 버렸습니다 ({len(out)}/{n})")
        return None
    return out + [out[-1]] * (n - len(out))


def main() -> None:
    ap = argparse.ArgumentParser(description="학습용 자세 녹화")
    ap.add_argument("--duration", type=float, default=2.0, help="한 번에 녹화할 시간(초). 2초씩 나눠 저장")
    ap.add_argument("--camera-index", type=int, default=0)
    ap.add_argument("--camera-backend", choices=BACKENDS, default="auto")
    args = ap.parse_args()
    clips = max(1, round(args.duration / 2.0))
    store = Store()
    cam = Camera(args.camera_index, args.camera_backend)
    if not cam.cap.isOpened():
        raise SystemExit(f"카메라 {args.camera_index}번을 열 수 없습니다. --camera-index를 바꿔 보세요.")
    print(f"녹화 {len(store.clips)}개  {store.summary()}")
    print("  ".join(f"[{i}] {n}" for i, n in enumerate(POSE_CLASS_NAMES)) + "  [Backspace] 지우기  [Q] 끝")
    try:
        while True:
            img, _ = cam.read()
            if img is None:
                continue
            key = show(img, f"0-6: record   clips: {len(store.clips)}")
            if key == ord("q"):
                break
            if key == 8:
                store.undo()
            elif 0 <= key - ord("0") < len(POSE_CLASS_NAMES):
                label = POSE_CLASS_NAMES[key - ord("0")]
                got = record(cam, label, clips * CLIP)
                if got is None:
                    continue
                for i in range(clips):
                    store.add(label, got[i * CLIP:(i + 1) * CLIP])
            else:
                continue
            store.save()
            print(f"  저장: {store.summary()}")
    finally:
        cam.close()
        cv2.destroyAllWindows()


if __name__ == "__main__":
    main()
