"""
게임(Godot)과 주고받는 UDP. 형식 설명: docs/udp-protocol.md

상태 전체를 매 프레임 보내므로 패킷이 몇 개 사라져도 가드가 켜진 채 남거나 펀치가 빠지지 않는다.
"""
from __future__ import annotations

import json
import os
import socket
import time
from collections import deque
from typing import Optional

HOST, PORT = "127.0.0.1", 4242
VERSION = 3
KEEP_ACTIONS = 4        # 최근 동작을 겹쳐 보낸다. 게임은 번호를 보고 새 것만 쓴다
GAME_TIMEOUT_SEC = 10.0


class GameLink:
    def __init__(self, addr: tuple[str, int] = (HOST, PORT), sid: int = 0) -> None:
        self._addr = addr
        self._sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self._sock.setblocking(False)
        self._sid = sid or int.from_bytes(os.urandom(4), "big") >> 1
        self._next_id = 1
        self._actions: deque = deque(maxlen=KEEP_ACTIONS)
        self._last_reply = time.monotonic()
        self._dismissed = False

    def add_action(self, name: str, power: float = 1.0) -> None:
        self._actions.append([self._next_id, name, round(power * 100)])
        self._next_id += 1

    def set_power(self, power: float) -> None:
        """마지막 동작의 세기를 고친다. 게임은 글러브가 닿는 순간의 값을 쓴다."""
        if self._actions:
            self._actions[-1][2] = round(power * 100)

    def send(self, status: str, guard: bool = False, fps: float = 0.0, pose: Optional[list] = None) -> None:
        msg = {"v": VERSION, "sid": self._sid, "st": status, "guard": int(guard),
               "act": list(self._actions), "fps": round(fps, 1), "pose": pose or []}
        try:
            self._sock.sendto(json.dumps(msg, separators=(",", ":")).encode(), self._addr)
        except OSError:
            pass   # 게임이 아직 안 떴을 때 Windows가 내는 오류. 다음 프레임에 다시 보낸다

    def game_alive(self) -> bool:
        """게임은 1초마다 답장을 보낸다. 한동안 없으면 게임이 꺼진 것이고, bye면 다른 프로그램을 쓰는 것이다."""
        while True:
            try:
                if self._sock.recvfrom(256)[0] == b"bye":
                    self._dismissed = True
                self._last_reply = time.monotonic()
            except BlockingIOError:
                break
            except OSError:
                break
        return not self._dismissed and time.monotonic() - self._last_reply < GAME_TIMEOUT_SEC

    def close(self) -> None:
        self._sock.close()
