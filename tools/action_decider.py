"""
프레임마다 나온 동작 확률을 게임 동작(펀치 한 번, 가드 시작/끝, 스쿼트 한 번)으로 바꾼다.

카메라·MediaPipe·소켓을 모르는 순수 로직이라 녹화 데이터로 그대로 재생해 채점할 수 있다.
임계값의 근거: experiments/instant_v13/README.md
"""
from __future__ import annotations

from collections import deque
from dataclasses import dataclass
from typing import Optional

import numpy as np

from arm_motion import ArmMotion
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
# 모델이 "이 팔이 공격 중"인 건 확신하는데 펀치와 어퍼컷 사이에서 망설일 때는 손의 높이와 움직임으로 정한다
BLEND_MASS = 0.85             # 같은 팔의 펀치 + 어퍼컷 확률
BLEND_NONE_MAX = 0.10
BLEND_MOVED = 0.3             # 손목이 이만큼은 실제로 움직였어야 한다 (어깨 너비)
BLEND_FRAMES = 3              # 이어져야 하는 프레임
BLEND_UPPER_HEIGHT = -0.4     # 손목이 어깨보다 이만큼 위이고
BLEND_UPPER_RAISED = 0.8      # 이만큼 올라왔으면 어퍼컷
BLEND_UPPER_MIN = 0.20
BLEND_PUNCH_HEIGHT = -0.2     # 이보다 아래이고 어퍼컷 확률이 낮으면 펀치
BLEND_PUNCH_MIN = 0.60
BLEND_OTHER_MAX = 0.15
# 펀치로 보이지만 확률이 기준에 못 미칠 때: 팔이 올라와 멈춘 채 몇 프레임 계속 그렇게 보이면 인정한다
STEADY_FRAMES = 3
STEADY_PUNCH = 0.60           # 그동안의 평균 확률
STEADY_DIP = 0.15             # 한 프레임이 이만큼까지는 평균 기준보다 낮아도 된다
STEADY_UPPER_MAX = 0.15       # 어퍼컷일 수도 있으면 기다린다
STEADY_MOVED = 0.3
STEADY_HEIGHT = 0.8           # 내린 팔이 아니어야 한다 (어깨 아래로, 어깨 너비)
STEADY_RISING = 0.1           # 손이 아직 올라가는 중이면 어퍼컷이 될 수 있다
LOST_RESET_FRAMES = 15        # 사람을 이만큼 놓치면 가드를 풀고 처음부터


@dataclass(frozen=True)
class Sensitivity:
    punch: float
    upper: float
    other: float = 0.95
    attack_frames: int = 1
    squat_frames: int = 3
    steady_punch: bool = True   # 확신이 덜해도 이어지면 펀치로 인정


SENSITIVITIES = {
    "safe": Sensitivity(punch=0.97, upper=0.98, steady_punch=False),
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
        self._blend: Optional[int] = None
        self._blend_n = 0
        self._recent: deque = deque(maxlen=STEADY_FRAMES)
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
        self._blend_n = 0
        self._recent.clear()
        self._lost += 1
        if self._lost == LOST_RESET_FRAMES:
            self.reset()
            self._lost = LOST_RESET_FRAMES

    def step(self, probs: Optional[np.ndarray], arms: ArmMotion, now: float, in_zone: bool = True) -> Optional[str]:
        """이번 프레임에 게임으로 보낼 공격/스쿼트. 가드는 self.guarding으로 읽는다.
        probs가 None이면 직전 판정을 그대로 쓴다."""
        self._frame += 1
        if probs is not None:
            self._lost = 0
            self.label = self._classify(self._steady(self._settle(probs, arms), probs, arms))
        label = self.label
        self._count(label, probs is not None)
        action = self._decide(label, arms.jitter, now)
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

    def _settle(self, p: np.ndarray, arms: ArmMotion) -> np.ndarray:
        """펀치와 어퍼컷 사이에서 갈린 확률을 한쪽으로 모은다. 해당하지 않으면 그대로 돌려준다."""
        j = 0 if p[2] + p[4] >= p[3] + p[5] else 1
        side, punch, upper = "lr"[j], 2 + j, 4 + j
        mass = p[punch] + p[upper]
        pick = None
        if mass >= BLEND_MASS and p[0] <= BLEND_NONE_MAX and arms.moved(side) >= BLEND_MOVED:
            y = arms.height(side)
            if y <= BLEND_UPPER_HEIGHT and arms.raised(side) >= BLEND_UPPER_RAISED and p[upper] >= BLEND_UPPER_MIN:
                pick = upper
            elif y >= BLEND_PUNCH_HEIGHT and p[punch] >= BLEND_PUNCH_MIN and p[upper] <= BLEND_OTHER_MAX:
                pick = punch
        self._blend_n = self._blend_n + 1 if pick is not None and pick == self._blend else int(pick is not None)
        self._blend = pick
        if pick is None or self._blend_n < BLEND_FRAMES:
            return p
        p = p.copy()
        p[punch] = p[upper] = 0.0
        p[pick] = 1.0
        return p

    def _steady(self, settled: np.ndarray, p: np.ndarray, arms: ArmMotion) -> np.ndarray:
        """기준에 조금 못 미치는 펀치가 이어지면 확실한 펀치로 바꾼다. 해당하지 않으면 settled를 그대로 돌려준다."""
        self._recent.append(p)
        if not self.sens.steady_punch or settled is not p or len(self._recent) < STEADY_FRAMES:
            return settled
        mean = np.mean(self._recent, axis=0)
        j = 0 if mean[2] >= mean[3] else 1
        side, punch, upper = "lr"[j], 2 + j, 4 + j
        if (
            mean[punch] < STEADY_PUNCH
            or min(q[punch] for q in self._recent) < STEADY_PUNCH - STEADY_DIP
            or max(mean[upper], p[upper]) > STEADY_UPPER_MAX
            or arms.moved(side) < STEADY_MOVED
            or arms.height(side) > STEADY_HEIGHT
            or arms.rising(side) > STEADY_RISING
        ):
            return settled
        p = p.copy()
        p[0] = 0.0
        p[punch] = 1.0
        return p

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
