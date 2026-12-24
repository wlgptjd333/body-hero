"""OpenCV 카메라 열기. Windows는 DirectShow가 USB 카메라 번호를 덜 헷갈려서 먼저 시도한다."""
from __future__ import annotations

import sys

BACKENDS = ("auto", "dshow", "msmf")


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
