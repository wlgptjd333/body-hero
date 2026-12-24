"""웹캠 쪽 시험: 동작 판정, 사람 추적, UDP. 카메라와 MediaPipe 없이 numpy만 있으면 돈다.

실행 (저장소 맨 위에서): python -m unittest discover tests/python
"""
import json
import os
import socket
import sys
import unittest
from types import SimpleNamespace

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, os.path.join(ROOT, "tools"))

from action_decider import SENSITIVITIES, ActionDecider  # noqa: E402
from game_link import GameLink  # noqa: E402
from player_tracker import PlayerTracker  # noqa: E402
from pose_class_names import POSE_CLASS_NAMES  # noqa: E402
from pose_model import PoseModel  # noqa: E402

DT = 1 / 30


def probs(name, p=0.99):
    v = np.full(7, (1 - p) / 6, np.float32)
    v[POSE_CLASS_NAMES.index(name)] = p
    return v


class Player:
    """동작 이름과 프레임 수를 주면 판정기가 낸 동작을 모은다."""

    def __init__(self, sensitivity="normal"):
        self.d = ActionDecider(SENSITIVITIES[sensitivity])
        self.t = 10.0

    def do(self, name, frames, p=0.99, motion=0.02, in_zone=True):
        out = []
        for _ in range(frames):
            self.t += DT
            a = self.d.step(None if name is None else probs(name, p), motion, self.t, in_zone)
            if a:
                out.append(a)
        return out


class DeciderTest(unittest.TestCase):
    def test_one_punch_is_one_action_on_the_first_frame(self):
        g = Player()
        g.do("none", 10)
        self.assertEqual(g.do("punch_l", 1), ["punch_l"])
        self.assertEqual(g.do("punch_l", 20), [])

    def test_same_hand_can_punch_again_after_pulling_back(self):
        g = Player()
        g.do("none", 10)
        self.assertEqual(g.do("punch_r", 5) + g.do("none", 5) + g.do("punch_r", 5), ["punch_r", "punch_r"])

    def test_one_two(self):
        g = Player()
        g.do("none", 10)
        self.assertEqual(g.do("punch_l", 5) + g.do("punch_r", 5), ["punch_l", "punch_r"])

    def test_pulling_back_an_uppercut_is_not_a_punch(self):
        g = Player()
        g.do("none", 10)
        self.assertEqual(g.do("upper_l", 6) + g.do("punch_l", 2) + g.do("none", 5), ["upper_l"])

    def test_standing_still_is_not_an_uppercut(self):
        g = Player()
        g.do("none", 10, motion=0.0)
        self.assertEqual(g.do("upper_r", 30, motion=0.0), [])

    def test_guard_holds_and_releases(self):
        g = Player()
        g.do("none", 10)
        g.do("guard", 90)
        self.assertTrue(g.d.guarding)
        g.do("none", 10)
        self.assertFalse(g.d.guarding)

    def test_squat_once_per_squat(self):
        g = Player()
        g.do("none", 10)
        self.assertEqual(g.do("squat", 40) + g.do("none", 10) + g.do("squat", 10), ["squat", "squat"])

    def test_nothing_outside_the_zone(self):
        g = Player()
        g.do("none", 10)
        self.assertEqual(g.do("punch_l", 10, in_zone=False), [])

    def test_sensitivity_levels_differ(self):
        got = {}
        for s in SENSITIVITIES:
            got[s] = []
            for p in (0.84, 0.92, 0.99):
                g = Player(s)
                g.do("none", 10)
                got[s].append(len(g.do("punch_l", 1, p=p)))
        self.assertEqual(got, {"safe": [0, 0, 1], "normal": [0, 1, 1], "fast": [1, 1, 1]})

    def test_guard_drops_when_the_player_disappears(self):
        g = Player()
        g.do("guard", 30)
        for _ in range(16):
            g.d.lost()
        self.assertFalse(g.d.guarding)


def person(x, size=0.1):
    lm = [SimpleNamespace(x=x, y=0.5, z=0.0, visibility=1.0, presence=1.0) for _ in range(33)]
    for i, dx, y in ((0, 0, 0.3), (11, size, 0.4), (12, -size, 0.4), (23, size * 0.7, 0.7), (24, -size * 0.7, 0.7)):
        lm[i].x, lm[i].y = x + dx, y
    return lm


class TrackerTest(unittest.TestCase):
    def test_follows_the_same_person_when_order_changes(self):
        t = PlayerTracker()
        me, other = person(0.5), person(0.85, 0.06)
        t.update([me, other])
        self.assertIs(t.update([other, me]), me)

    def test_nobody(self):
        t = PlayerTracker()
        self.assertIsNone(t.update([]))
        self.assertFalse(t.in_zone)

    def test_off_center(self):
        t = PlayerTracker()
        t.update([person(0.08)])
        self.assertFalse(t.in_zone)


class ModelTest(unittest.TestCase):
    def test_shipped_model_gives_probabilities(self):
        m = PoseModel(os.path.join(ROOT, "tools", "pose_model.npz"))
        p = m.predict(np.random.default_rng(0).normal(size=(3, m.seq_len, 99)).astype(np.float32))
        self.assertEqual(p.shape, (3, 7))
        np.testing.assert_allclose(p.sum(1), 1.0, atol=1e-4)


class LinkTest(unittest.TestCase):
    def setUp(self):
        self.game = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        self.game.bind(("127.0.0.1", 0))
        self.game.settimeout(1.0)
        self.link = GameLink(self.game.getsockname())

    def tearDown(self):
        self.link.close()
        self.game.close()

    def test_packet_format(self):
        self.link.send("ready", True, 29.97, [1, 2])
        d = json.loads(self.game.recv(2048))
        self.assertEqual({k: d[k] for k in ("v", "st", "guard", "act", "fps", "pose")},
                         {"v": 2, "st": "ready", "guard": 1, "act": [], "fps": 30.0, "pose": [1, 2]})

    def test_last_four_actions_are_repeated(self):
        for i in range(6):
            self.link.add_action("punch_l")
        self.link.send("ready")
        self.assertEqual([a[0] for a in json.loads(self.game.recv(2048))["act"]], [3, 4, 5, 6])

    def test_notices_when_the_game_is_gone(self):
        self.link.send("ready")
        _, addr = self.game.recvfrom(2048)
        self.link._last_reply -= 100
        self.assertFalse(self.link.game_alive())
        self.game.sendto(b"ok", addr)
        self.assertTrue(self.link.game_alive())


if __name__ == "__main__":
    unittest.main()
