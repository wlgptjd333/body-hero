"""OpenCV 카메라 열기. Windows는 DirectShow가 USB 카메라 번호를 덜 헷갈려서 먼저 시도한다."""
from __future__ import annotations

import sys

BACKENDS = ("auto", "dshow", "msmf")


def crop_to_4_3(frame):
    """가로로 긴 카메라(16:9)는 양옆을 잘라 4:3으로 맞춘다. 그냥 줄이면 몸이 홀쭉해져 자세가 달라진다."""
    h, w = frame.shape[:2]
    if w * 3 > h * 4 + 3:
        cut = h * 4 // 3
        return frame[:, (w - cut) // 2:(w - cut) // 2 + cut]
    if w * 3 < h * 4 - 3:
        cut = w * 3 // 4
        return frame[(h - cut) // 2:(h - cut) // 2 + cut]
    return frame


def open_cv_video_capture(index: int, backend: str = "auto"):
    """(VideoCapture, 쓴 방식)"""
    import cv2

    order = {"dshow": ["CAP_DSHOW"], "msmf": ["CAP_MSMF"]}.get(backend, ["CAP_DSHOW", "CAP_MSMF"])
    if sys.platform == "win32":
        for name in order:
            cap = cv2.VideoCapture(index, getattr(cv2, name))
            if cap.isOpened():
                cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
                return cap, name
            cap.release()
    return cv2.VideoCapture(index), "기본"
