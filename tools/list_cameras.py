"""열리는 카메라 번호를 한 줄씩 출력한다. 게임 설정의 '카메라 찾기'가 실행한다."""
import os
import sys

os.environ.setdefault("OPENCV_LOG_LEVEL", "SILENT")

from cv_capture import open_cv_video_capture

MAX_INDEX = 6

for i in range(MAX_INDEX):
    cap, _ = open_cv_video_capture(i)
    if cap.isOpened():
        print(i)
    cap.release()
sys.stdout.flush()
