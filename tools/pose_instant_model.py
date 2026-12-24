"""
instant 프로필용 분류 모델 (numpy 전용).

작은 모델 여러 개의 확률을 평균 낸다. 모델마다 Conv1D(64, k=3, same) → BatchNorm 뒤에
flat(4프레임을 이어 붙여 Dense 64) 또는 gru(프레임을 차례로 읽는 GRU 64)가 붙는다.
전부 합쳐도 1 ms가 안 걸려서 별도 스레드 없이 같은 프레임에서 바로 판정한다.
학습 방법: experiments/instant_v13/README.md
"""
from __future__ import annotations

import numpy as np


def _sigmoid(x: np.ndarray) -> np.ndarray:
    return 1.0 / (1.0 + np.exp(-x))


class InstantModel:
    def __init__(self, path: str) -> None:
        with np.load(path, allow_pickle=False) as d:
            self.seq_len: int = int(d["seq_len"])
            n = int(d["n_models"])
            self.members = [
                {k.split("/", 1)[1]: d[k] for k in d.files if k.startswith("%d/" % i)} for i in range(n)
            ]
        self.input_shape = (None, self.seq_len, 99)

    @staticmethod
    def _member(w: dict, x3: np.ndarray) -> np.ndarray:
        n, t, _ = x3.shape
        h = np.maximum(x3 @ w["K"] + w["b"], 0.0) * w["g"] + w["o"]
        if "Wh" in w:  # GRU
            a = np.zeros((n, 64), dtype=np.float32)
            for i in range(t):
                zx, rx, cx = np.split(h[:, i] @ w["Wx"] + w["bh"], 3, axis=1)
                zh, rh = np.split(a @ w["Wh"][:, :128], 2, axis=1)
                z = _sigmoid(zx + zh)
                a = z * a + (1.0 - z) * np.tanh(cx + (_sigmoid(rx + rh) * a) @ w["Wh"][:, 128:])
        else:
            a = np.maximum(h.reshape(n, -1) @ w["W1"] + w["b1"], 0.0)
        y = a @ w["W"] + w["B"]
        e = np.exp(y - y.max(axis=1, keepdims=True))
        return e / e.sum(axis=1, keepdims=True)

    def predict(self, x, verbose: int = 0, **_kw) -> np.ndarray:
        """x: (N, seq_len, 99) → 확률 (N, 7). Keras 모델의 predict와 같은 방식으로 부른다."""
        p = np.pad(np.asarray(x, dtype=np.float32), ((0, 0), (1, 1), (0, 0)))
        x3 = np.concatenate([p[:, :-2], p[:, 1:-1], p[:, 2:]], axis=2)
        return sum(self._member(w, x3) for w in self.members) / len(self.members)
