"""
어깨에서 본 두 손목의 최근 움직임. 판정(action_decider)과 세기(PowerMeter)가 함께 쓴다.

좌표 단위는 어깨 너비, y는 아래가 +. 화면을 거울처럼 뒤집어 처리하므로 사용자의 왼손은 MediaPipe 16번이다.
"""
from __future__ import annotations

import math
from collections import deque
from typing import Optional

WRIST = {"l": 16, "r": 15}
SHOULDER = {"l": 12, "r": 11}
WINDOW = 12              # 이동을 재는 최근 프레임 수 (0.4초)
MIN_FRAME_SEC = 1 / 45   # 프레임 간격이 순간적으로 짧게 재여도 속도가 튀지 않게


class ArmMotion:
    def __init__(self) -> None:
        self._track = {s: deque(maxlen=WINDOW) for s in WRIST}   # (시각, x, y)
        self._speeds = {s: deque(maxlen=WINDOW) for s in WRIST}
        self._prev: Optional[list] = None
        self.jitter = 0.0   # 모든 관절의 평균 이동. 0에 가까우면 멈춰 있는 것

    def clear(self) -> None:
        for s in WRIST:
            self._track[s].clear()
            self._speeds[s].clear()
        self._prev = None
        self.jitter = 0.0

    def update(self, flat, now: float) -> None:
        """flat: 어깨 너비로 정규화한 관절 99개"""
        self.jitter = 1.0 if self._prev is None else sum(abs(a - b) for a, b in zip(flat, self._prev)) / len(flat)
        self._prev = flat
        for s, w in WRIST.items():
            w, o = w * 3, SHOULDER[s] * 3
            tr = self._track[s]
            tr.append((now, flat[w] - flat[o], flat[w + 1] - flat[o + 1]))
            # 한 프레임 간격은 떨림에 약해서 두 프레임 간격으로 잰다
            k = min(2, len(tr) - 1)
            a, b = tr[-1 - k], tr[-1]
            self._speeds[s].append(math.hypot(b[1] - a[1], b[2] - a[2]) / max(b[0] - a[0], k * MIN_FRAME_SEC) if k else 0.0)

    def height(self, side: str) -> float:
        """손목 높이. 0이 어깨, 음수면 어깨보다 위."""
        return self._track[side][-1][2] if self._track[side] else 9.0

    def moved(self, side: str) -> float:
        """최근 0.4초 안에 손목이 가장 멀리 옮겨 온 거리"""
        tr = self._track[side]
        return max((math.hypot(tr[-1][1] - x, tr[-1][2] - y) for _, x, y in tr), default=0.0)

    def raised(self, side: str) -> float:
        """최근 0.4초 안에 손목이 올라온 높이"""
        tr = self._track[side]
        return max((y - tr[-1][2] for _, _, y in tr), default=0.0)

    def rising(self, side: str) -> float:
        """지난 두 프레임 동안 손목이 올라온 높이. 내려가면 음수."""
        tr = self._track[side]
        return tr[-min(3, len(tr))][2] - tr[-1][2] if tr else 0.0

    def peak_speed(self, side: str, frames: int) -> float:
        """최근 frames 프레임의 최고 속도 (어깨 너비/초)"""
        return max(list(self._speeds[side])[-frames:], default=0.0)


class PowerMeter:
    """공격의 세기. 이 사람의 평소 공격이 1.0이고, 손목 최고 속도에 비례한다.

    판정은 팔을 뻗는 도중에 나가므로, 내보낸 뒤에도 두 프레임 더 재서 고친다.
    그 사이에 게임에서는 글러브가 날아가는 중이라 닿는 순간의 피해에 반영된다.
    """

    # 처음 쓰는 기준 속도. 플레이 기록 5회차(1명)의 중앙값
    USUAL = {"punch": 6.3, "upper": 14.0}
    PRIOR_WEIGHT = 4       # 기준 속도가 처음 몇 번의 공격으로 크게 흔들리지 않게
    REMEMBER = 24
    LOOK_BACK = 6
    REFINE_FRAMES = 2
    LOW, HIGH = 0.4, 2.0
    MAX_SHIFT = 1.8        # 기준이 처음 값에서 이 배수 이상 벗어나지 않는다. 일부러 살살 쳐서 기준을 낮추지 못하게

    def __init__(self, arms: ArmMotion) -> None:
        self._arms = arms
        self._past = {k: deque(maxlen=self.REMEMBER) for k in self.USUAL}
        self._kind = ""
        self._side = "l"
        self._age = -1
        self.value = 1.0

    def usual(self, kind: str) -> float:
        prior = self.USUAL[kind]
        logs = [math.log(v) for v in self._past[kind]] + [math.log(prior)] * self.PRIOR_WEIGHT
        return min(prior * self.MAX_SHIFT, max(prior / self.MAX_SHIFT, math.exp(sum(logs) / len(logs))))

    def start(self, action: str) -> float:
        self._finish()
        self._kind, self._side = action[:-2], action[-1]
        self._age = 0
        self._measure()
        return self.value

    def refine(self) -> bool:
        """매 프레임 부른다. 마지막 공격의 세기가 아직 바뀔 수 있으면 True."""
        if self._age < 0:
            return False
        self._age += 1
        self._measure()
        if self._age >= self.REFINE_FRAMES:
            self._finish()
        return True

    def _measure(self) -> None:
        self._speed = max(self._arms.peak_speed(self._side, self.LOOK_BACK + self._age), 0.1)
        self.value = min(self.HIGH, max(self.LOW, self._speed / self.usual(self._kind)))

    def _finish(self) -> None:
        if self._age >= 0:
            self._past[self._kind].append(self._speed)
        self._age = -1
