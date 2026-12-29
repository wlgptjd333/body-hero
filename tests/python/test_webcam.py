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
from arm_motion import SHOULDER, WRIST, ArmMotion, PowerMeter  # noqa: E402
from cv_capture import crop_to_4_3  # noqa: E402
from game_link import GameLink  # noqa: E402
from player_tracker import PlayerTracker  # noqa: E402
from pose_class_names import POSE_CLASS_NAMES  # noqa: E402
from pose_model import PoseModel  # noqa: E402

DT = 1 / 30


def probs(name, p=0.99):
    v = np.full(7, (1 - p) / 6, np.float32)
    v[POSE_CLASS_NAMES.index(name)] = p
    return v


def pose(side="l", height=1.3, reach=0.0):
    """때리는 손목이 어깨에서 height만큼 아래(음수면 위), 옆으로 reach인 자세"""
    v = np.zeros((33, 3))
    v[WRIST["l"], 1] = v[WRIST["r"], 1] = 1.3
    v[WRIST[side], :2] = v[SHOULDER[side], :2] + (reach, height)
    return v.reshape(99)


class Arms:
    """움직임만 흉내 낸 ArmMotion"""

    def __init__(self, jitter=0.02, height=1.3, moved=0.0, raised=0.0, rising=0.0):
        self.jitter = jitter
        self._v = height, moved, raised, rising

    def height(self, side):
        return self._v[0]

    def moved(self, side):
        return self._v[1]

    def raised(self, side):
        return self._v[2]

    def rising(self, side):
        return self._v[3]


class Player:
    """동작 이름과 프레임 수를 주면 판정기가 낸 동작을 모은다."""

    def __init__(self, sensitivity="normal"):
        self.d = ActionDecider(SENSITIVITIES[sensitivity])
        self.t = 10.0

    def do(self, name, frames, p=0.99, motion=0.02, in_zone=True):
        out = []
        for _ in range(frames):
            self.t += DT
            a = self.d.step(None if name is None else probs(name, p), Arms(motion), self.t, in_zone)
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


def torn(punch, upper):
    v = np.full(7, (1 - punch - upper) / 5, np.float32)
    v[2], v[4] = punch, upper
    return v


class TornBetweenPunchAndUppercutTest(unittest.TestCase):
    """모델이 펀치와 어퍼컷 사이에서 망설이면 손 높이로 정한다"""

    def run_frames(self, p, arms, n=6):
        d = ActionDecider(SENSITIVITIES["normal"])
        t = 10.0
        out = []
        for i in range(10 + n):
            t += DT
            a = d.step(probs("none") if i < 10 else p, Arms() if i < 10 else arms, t)
            if a:
                out.append(a)
        return out

    def test_hand_above_shoulder_is_an_uppercut(self):
        self.assertEqual(self.run_frames(torn(0.6, 0.35), Arms(height=-0.6, moved=1.6, raised=1.6)), ["upper_l"])

    def test_hand_below_shoulder_is_a_punch(self):
        self.assertEqual(self.run_frames(torn(0.8, 0.12), Arms(height=0.2, moved=1.0, raised=1.0)), ["punch_l"])

    def test_arm_that_did_not_move_is_ignored(self):
        self.assertEqual(self.run_frames(torn(0.6, 0.35), Arms(height=-0.6)), [])

    def test_two_frames_are_not_enough(self):
        self.assertEqual(self.run_frames(torn(0.6, 0.35), Arms(height=-0.6, moved=1.6, raised=1.6), 2), [])


class UnsurePunchTest(unittest.TestCase):
    """확률이 기준에 못 미쳐도 팔이 올라와 멈춘 채 계속 펀치로 보이면 펀치로 인정한다"""

    def run_frames(self, arms, n=3, p=0.7, upper=0.02, sensitivity="normal"):
        d = ActionDecider(SENSITIVITIES[sensitivity])
        t = 10.0
        v = np.full(7, 0.001, np.float32)
        v[2], v[4] = p, upper
        v[0] = 1.0 - v[1:].sum()
        out = []
        for i in range(10 + n):
            t += DT
            a = d.step(probs("none") if i < 10 else v, Arms() if i < 10 else arms, t)
            if a:
                out.append(a)
        return out

    def test_steady_punch_counts_once(self):
        self.assertEqual(self.run_frames(Arms(height=0.3, moved=0.8), 12), ["punch_l"])

    def test_two_frames_are_not_enough(self):
        self.assertEqual(self.run_frames(Arms(height=0.3, moved=0.8), 2), [])

    def test_arm_that_did_not_move_is_ignored(self):
        self.assertEqual(self.run_frames(Arms(height=0.3)), [])

    def test_hanging_arm_is_ignored(self):
        self.assertEqual(self.run_frames(Arms(height=1.0, moved=0.8)), [])

    def test_hand_still_going_up_may_become_an_uppercut(self):
        self.assertEqual(self.run_frames(Arms(height=0.3, moved=0.8, rising=0.3)), [])

    def test_likely_uppercut_is_ignored(self):
        self.assertEqual(self.run_frames(Arms(height=0.3, moved=0.8), upper=0.2), [])

    def test_safe_sensitivity_waits_for_certainty(self):
        self.assertEqual(self.run_frames(Arms(height=0.3, moved=0.8), 12, sensitivity="safe"), [])


class PowerTest(unittest.TestCase):
    def punch(self, meter, arms, speed, t):
        """손목을 speed(어깨 너비/초)로 뻗고, 판정이 난 뒤 두 프레임까지의 세기를 돌려준다"""
        y = 1.3
        for i in range(20):
            arms.update(pose(height=1.3), t + i * DT)
        for i in range(4):
            y -= speed * DT
            arms.update(pose(height=y), t + (20 + i) * DT)
        meter.start("punch_l")
        for i in range(3):
            arms.update(pose(height=y), t + (24 + i) * DT)
            meter.refine()
        return meter.value

    def test_faster_is_stronger(self):
        got = []
        for speed in (3.0, 6.3, 11.0):
            arms = ArmMotion()
            got.append(self.punch(PowerMeter(arms), arms, speed, 10.0))
        self.assertLess(got[0], 0.6)
        self.assertAlmostEqual(got[1], 1.0, delta=0.1)
        self.assertGreater(got[2], 1.5)

    def test_learns_what_is_usual_for_this_player(self):
        arms = ArmMotion()
        m = PowerMeter(arms)
        got = [self.punch(m, arms, 4.0, 10.0 + 2 * i) for i in range(24)]
        self.assertLess(got[0], 0.75)
        self.assertGreater(got[-1], 0.85)

    def test_usual_cannot_be_lowered_without_limit(self):
        arms = ArmMotion()
        m = PowerMeter(arms)
        for i in range(40):
            self.punch(m, arms, 1.0, 10.0 + 2 * i)
        self.assertGreaterEqual(m.usual("punch"), 6.3 / 1.8 - 1e-6)

    def test_speed_after_the_decision_still_counts(self):
        arms = ArmMotion()
        m = PowerMeter(arms)
        for i in range(10):
            arms.update(pose(height=1.3), 10.0 + i * DT)
        first = m.start("punch_l")
        arms.update(pose(height=0.9), 10.0 + 10 * DT)
        self.assertTrue(m.refine())
        self.assertGreater(m.value, first)
        m.refine()
        self.assertFalse(m.refine())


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
                         {"v": 3, "st": "ready", "guard": 1, "act": [], "fps": 30.0, "pose": [1, 2]})

    def test_last_four_actions_are_repeated(self):
        for i in range(6):
            self.link.add_action("punch_l")
        self.link.send("ready")
        self.assertEqual([a[0] for a in json.loads(self.game.recv(2048))["act"]], [3, 4, 5, 6])

    def test_power_of_the_last_action_can_be_corrected(self):
        self.link.add_action("punch_l", 0.8)
        self.link.set_power(1.4)
        self.link.send("ready")
        self.assertEqual(json.loads(self.game.recv(2048))["act"], [[1, "punch_l", 140]])

    def test_notices_when_the_game_is_gone(self):
        self.link.send("ready")
        _, addr = self.game.recvfrom(2048)
        self.link._last_reply -= 100
        self.assertFalse(self.link.game_alive())
        self.game.sendto(b"ok", addr)
        self.assertTrue(self.link.game_alive())

    def test_quits_at_once_when_the_game_has_another_program(self):
        self.link.send("ready")
        _, addr = self.game.recvfrom(2048)
        self.game.sendto(b"bye", addr)
        self.assertFalse(self.link.game_alive())

    def test_uses_the_number_given_by_the_game(self):
        link = GameLink(self.game.getsockname(), sid=77)
        link.send("loading")
        self.assertEqual(json.loads(self.game.recv(2048))["sid"], 77)
        link.close()


class FrameTest(unittest.TestCase):
    def test_wide_camera_is_cropped_not_squeezed(self):
        wide = np.zeros((720, 1280, 3), np.uint8)
        wide[:, 640:] = 255
        out = crop_to_4_3(wide)
        self.assertEqual(out.shape, (720, 960, 3))
        self.assertEqual((int(out[0, 479, 0]), int(out[0, 480, 0])), (0, 255))

    def test_usual_camera_is_untouched(self):
        for h, w in ((480, 640), (360, 480), (960, 1280)):
            f = np.zeros((h, w, 3), np.uint8)
            self.assertIs(crop_to_4_3(f), f)

    def test_tall_camera_is_cropped_too(self):
        self.assertEqual(crop_to_4_3(np.zeros((1280, 720, 3), np.uint8)).shape, (540, 720, 3))


if __name__ == "__main__":
    unittest.main()
