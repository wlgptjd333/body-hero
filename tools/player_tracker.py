"""여러 사람 중 플레이어 한 명을 골라 계속 따라간다. 지나가는 사람에게 옮겨 가지 않게 한다."""
from __future__ import annotations

import math
from typing import Optional, Sequence

from pose_normalize import shoulder_center_and_width

MIN_WIDTH, MAX_WIDTH = 0.025, 0.50   # 어깨 너비(화면 비율). 벗어나면 사람으로 보지 않는다
MAX_JUMP = 0.10                      # 한 프레임에 이보다 멀리 움직이면 다른 사람으로 의심
RELOCK_ALONE = 6                     # 화면에 한 명뿐이면 이만큼 이어서 보일 때 그 사람으로 다시 잡는다
RELOCK_CROWD = 45                    # 여러 명이면 더 오래 기다린다
FORGET_FRAMES = 60                   # 아무도 안 보인 지 2초면 처음부터 다시 고른다
ZONE_MARGIN = 0.2                    # 화면 좌우 20%에 있으면 동작을 게임에 보내지 않는다


class PlayerTracker:
    def __init__(self) -> None:
        self.center: Optional[tuple[float, float]] = None
        self.width = 0.0
        self.in_zone = False
        self.anyone = False   # 플레이어가 아니어도 사람이 보이는가
        self._lost = 0
        self._other: Optional[tuple[float, float, float]] = None
        self._other_n = 0

    def update(self, poses: Sequence) -> Optional[Sequence]:
        """이번 프레임의 플레이어 랜드마크. 플레이어가 안 보이거나 다른 사람만 보이면 None."""
        people = []
        for lm in poses or ():
            (cx, cy), w = shoulder_center_and_width(lm)
            if MIN_WIDTH <= w <= MAX_WIDTH:
                people.append((cx, cy, w, lm))
        self.anyone = bool(people)
        if not people:
            self._miss()
            self._other = None
            return None
        if self.center is None:
            return self._lock(min(people, key=lambda p: math.hypot(p[0] - 0.5, p[1] - 0.5)))
        best = min(people, key=self._distance)
        jump = math.hypot(best[0] - self.center[0], best[1] - self.center[1])
        # 가드하면 어깨가 가려져 너비만 갑자기 줄 수 있다. 위치는 따라가되 너비는 그대로 둔다
        if best[2] < self.width * 0.4 and jump < MAX_JUMP * 1.5:
            return self._lock(best, keep_width=True)
        if jump <= MAX_JUMP:
            return self._lock(best)
        self._miss()
        return self._relock(best, len(people))

    def _distance(self, p: tuple) -> float:
        return math.hypot(p[0] - self.center[0], p[1] - self.center[1]) + 2.0 * abs(p[2] - self.width) / self.width

    def _lock(self, p: tuple, keep_width: bool = False) -> Sequence:
        self.center = (p[0], p[1])
        if not keep_width:
            self.width = p[2]
        self._lost = 0
        self._other = None
        self.in_zone = ZONE_MARGIN <= p[0] <= 1.0 - ZONE_MARGIN
        return p[3]

    def _miss(self) -> None:
        self.in_zone = False
        self._lost += 1
        if self._lost > FORGET_FRAMES:
            self.center = None

    def _relock(self, p: tuple, count: int) -> Optional[Sequence]:
        """갑자기 옮겨 간 위치에 같은 사람이 계속 보이면 그쪽으로 옮긴다."""
        o = self._other
        steady = o is not None and math.hypot(p[0] - o[0], p[1] - o[1]) <= MAX_JUMP and abs(p[2] - o[2]) <= 0.4 * o[2]
        self._other_n = self._other_n + 1 if steady else 1
        self._other = p[:3]
        if self.center is None or self._other_n >= (RELOCK_ALONE if count == 1 else RELOCK_CROWD):
            return self._lock(p)
        return None
