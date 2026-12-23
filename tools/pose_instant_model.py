"""
instant 프로필용 분류 모델 (numpy 전용).

구조: Conv1D(64, k=3, same) → BatchNorm → Flatten → Dense(64) → Dense(7).
한 번 계산하는 데 약 0.06 ms라서 별도 스레드 없이 같은 프레임에서 바로 판정한다.
학습 방법: experiments/instant_v13/README.md
"""
from __future__ import annotations

import numpy as np


class InstantModel:
    def __init__(self, path: str) -> None:
        with np.load(path, allow_pickle=False) as d:
            self.w = {k: d[k] for k in d.files}
        self.seq_len: int = int(self.w["seq_len"])
        self.input_shape = (None, self.seq_len, 99)

    def predict(self, x, verbose: int = 0, **_kw) -> np.ndarray:
        """x: (N, seq_len, 99) → 확률 (N, 7). Keras 모델의 predict와 같은 방식으로 부른다."""
        w = self.w
        x = np.asarray(x, dtype=np.float32)
        n, t, _ = x.shape
        p = np.pad(x, ((0, 0), (1, 1), (0, 0)))
        h = np.maximum(np.concatenate([p[:, :-2], p[:, 1:-1], p[:, 2:]], axis=2) @ w["K"] + w["b"], 0.0)
        h = (h * w["g"] + w["o"]).reshape(n, t * h.shape[2])
        z = np.maximum(h @ w["W1"] + w["b1"], 0.0) @ w["W"] + w["B"]
        z = z - z.max(axis=1, keepdims=True)
        e = np.exp(z)
        return e / e.sum(axis=1, keepdims=True)
