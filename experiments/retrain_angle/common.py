# -*- coding: utf-8 -*-
"""경로와 데이터 준비. 중간 결과는 work/(또는 BH_WORK)에 쓴다."""
import json, os
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
BH = os.path.dirname(os.path.dirname(HERE))
R = os.environ.get("BH_WORK", os.path.join(HERE, "work"))
OUT = os.path.join(R, "out")
os.makedirs(OUT, exist_ok=True)
META = os.path.join(BH, "tools", "pose_recordings_meta.json")


def poses():
    """tools/pose_data.json(Git LFS)의 관절 좌표. 한 번 읽으면 X.npy로 저장해 다시 쓴다."""
    p = os.path.join(R, "X.npy")
    if not os.path.exists(p):
        d = json.load(open(os.path.join(BH, "tools", "pose_data.json"), encoding="utf8"))
        np.save(p, np.asarray([q["landmarks"] for q in d], np.float32))
    return np.load(p)
