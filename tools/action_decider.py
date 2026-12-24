"""
프레임마다 나온 동작 확률을 게임 동작(펀치 한 번, 가드 시작/끝, 스쿼트 한 번)으로 바꾼다.

카메라·MediaPipe·소켓을 모르는 순수 로직이라 녹화 데이터로 그대로 재생해 채점할 수 있다.
임계값의 근거: experiments/instant_v13/README.md
"""
from __future__ import annotations

from dataclasses import dataclass
from typing import Optional

import numpy as np

from pose_class_names import POSE_CLASS_NAMES

ATTACKS = ("punch_l", "punch_r", "upper_l", "upper_r")

EMA_NEW = 0.7            # 확률 평활: 새 프레임 비중
HOLD_CONFIDENCE = 0.60   # 이미 켜진 동작은 평활 확률이 이 값 밑으로 내려갈 때까지 유지
SWITCH_MARGIN = 0.05
COOLDOWN_SEC = 0.12      # 어떤 동작이든 직전 동작과의 최소 간격
GUARD_GAP_SEC = 0.15     # 공격 직후 손을 거두는 자세가 가드로 잡히지 않게
GUARD_EXIT_FRAMES = 2
REARM_FRAMES = 2         # 같은 손은 공격이 아닌 프레임이 이만큼 이어져야 다시 나간다
PUNCH_BLOCK_AFTER_UPPER = 4   # 어퍼컷을 거두는 팔이 직선 펀치로 잡히지 않게 (프레임)
OTHER_UPPER_BLOCK = 6         # 어퍼컷 직후 반대손 어퍼컷 금지 (프레임)
UPPER_MOTION_MIN = 0.0020     # 멈춰 있는 준비 자세를 어퍼컷으로 보지 않게
UPPER_L_MOTION_RELAX = 0.65
LOST_RESET_FRAMES = 15        # 사람을 이만큼 놓치면 가드를 풀고 처음부터


@dataclass(frozen=True)
class Sensitivity:
    punch: float
    upper: float
    other: float = 0.95
    attack_frames: int = 1
    squat_frames: int = 3


SENSITIVITIES = {
    "safe": Sensitivity(punch=0.97, upper=0.98),
    "normal": Sensitivity(punch=0.88, upper=0.93),
    "fast": Sensitivity(punch=0.80, upper=0.88),
}


class ActionDecider:
    def __init__(self, sens: Sensitivity) -> None:
        self.sens = sens
        self.guarding = False
        self.confidence = 0.0
        self._frame = 0
        self._last_action_time = -999.0
        self._other_upper_until = 0
        self._last_upper_side = ""
        self._squat_armed = True   # 사람이 사라져도 유지한다. 앉다가 화면을 벗어나면 돌아올 때 한 번 더 나가기 때문
        self.reset()

    def reset(self) -> None:
        self.label = "none"
        self.guarding = False
        self._ema: Optional[np.ndarray] = None
        self._active: Optional[int] = None
        self._lost = 0
        self._cand = ""
        self._cand_n = 0
        self._not_guard_n = 0
        self._none_n = 0
        self._squat_n = 0
        self._sent_side = ""
        self._not_attack_n = 0
        self._punch_block_until = 0

    def lost(self) -> None:
        """이번 프레임에 사람이 안 잡혔다. 잠깐이면 직전 동작을 유지한다(뻗은 팔이 두 번 나가지 않게)."""
        self._ema = None
        self._active = None
        self._lost += 1
        if self._lost == LOST_RESET_FRAMES:
            self.reset()
            self._lost = LOST_RESET_FRAMES

    def step(self, probs: Optional[np.ndarray], motion: float, now: float, in_zone: bool = True) -> Optional[str]:
        """이번 프레임에 게임으로 보낼 공격/스쿼트. 가드는 self.guarding으로 읽는다.
        probs가 None이면 직전 판정을 그대로 쓴다."""
        self._frame += 1
        if probs is not None:
            self._lost = 0
            self.label = self._classify(probs)
        label = self.label
        self._count(label, probs is not None)
        action = self._decide(label, motion, now)
        if action is None or not in_zone:
            return None
        self._last_action_time = now
        if action in ("guard", "guard_end"):
            return None
        if action in ATTACKS:
            self._sent_side = action[-1]
            if action.startswith("upper"):
                self._last_upper_side = action[-1]
                self._other_upper_until = self._frame + OTHER_UPPER_BLOCK
        return action

    # ── 확률 → 라벨 ──

    def _need(self, i: int) -> float:
        name = POSE_CLASS_NAMES[i]
        return self.sens.punch if name.startswith("punch") else self.sens.upper if name.startswith("upper") else self.sens.other

    def _classify(self, p: np.ndarray) -> str:
        self._ema = p.copy() if self._ema is None else EMA_NEW * p + (1.0 - EMA_NEW) * self._ema
        i = int(np.argmax(p))
        self.confidence = float(p[i])
        if i != 0 and p[i] >= self._need(i):
            if self._active is None or p[i] > self._ema[self._active] + SWITCH_MARGIN:
                self._active = i
            return POSE_CLASS_NAMES[i]
        if self._active is not None and self._ema[self._active] >= HOLD_CONFIDENCE:
            self.confidence = float(self._ema[self._active])
            return POSE_CLASS_NAMES[self._active]
        self._active = None
        return "none"

    def _count(self, label: str, fresh: bool) -> None:
        self._none_n = self._none_n + 1 if label == "none" else 0
        if self._none_n >= 3:
            self._punch_block_until = 0
        if label in ATTACKS:
            self._not_attack_n = 0
        else:
            self._not_attack_n += 1
            if self._not_attack_n >= REARM_FRAMES:
                self._sent_side = ""
        if label == "squat":
            self._squat_n += 1
        else:
            self._squat_n = 0
            self._squat_armed = self._squat_armed or fresh
        if label.startswith("upper"):
            self._punch_block_until = max(self._punch_block_until, self._frame + PUNCH_BLOCK_AFTER_UPPER)

    # ── 라벨 → 동작 ──

    def _decide(self, label: str, motion: float, now: float) -> Optional[str]:
        since = now - self._last_action_time
        if label == "guard":
            self._clear_candidate()
            self._not_guard_n = 0
            if not self.guarding and since >= GUARD_GAP_SEC:
                self.guarding = True
                return "guard"
            return None
        if self.guarding:
            self._clear_candidate()
            self._not_guard_n += 1
            if self._not_guard_n < GUARD_EXIT_FRAMES:
                return self._squat(label, since)
            self.guarding = False
            return "guard_end"
        if label in ATTACKS:
            return self._attack(label, motion, since)
        if label == "squat":
            self._clear_candidate()
            return self._squat(label, since)
        return None

    def _squat(self, label: str, since: float) -> Optional[str]:
        if label == "squat" and since >= COOLDOWN_SEC and self._squat_armed and self._squat_n >= self.sens.squat_frames:
            self._squat_armed = False
            return "squat"
        return None

    def _attack(self, label: str, motion: float, since: float) -> Optional[str]:
        if since < COOLDOWN_SEC:
            return None
        side = label[-1]
        if label.startswith("punch"):
            blocked = self._frame < self._punch_block_until
        else:
            need = UPPER_MOTION_MIN * (UPPER_L_MOTION_RELAX if side == "l" else 1.0)
            moving = motion >= need or self._cand == label
            blocked = not moving or (self._frame < self._other_upper_until and self._last_upper_side != side)
        if blocked:
            self._clear_candidate()
            return None
        self._cand_n = self._cand_n + 1 if self._cand == label else 1
        self._cand = label
        if self._cand_n < self.sens.attack_frames:
            return None
        self._clear_candidate()
        return None if side == self._sent_side else label

    def _clear_candidate(self) -> None:
        self._cand = ""
        self._cand_n = 0
