# 학습 데이터 녹화하기

`training/`에 데이터와 도구가 있다. `git lfs pull`로 `pose_data.json`을 먼저 받는다.

```bat
tools\run_python.bat collect.py
tools\run_python.bat collect.py --duration 20
tools\run_python.bat replay.py
tools\run_python.bat delete.py --help
```

| 키 | 동작 |
|---|---|
| `0` | none (쉬는 자세, 공격이 아닌 움직임) |
| `1` | guard |
| `2` / `3` | punch_l / punch_r |
| `4` / `5` | upper_l / upper_r |
| `6` | squat |
| `Backspace` | 마지막 녹화 지우기 |
| `Q` | 끝내기 |

1. 번호를 누르면 1초 뒤부터 2초 동안 녹화한다. 그동안 **그 동작 하나만** 한다. 모든 프레임이 누른 동작으로 저장된다.
2. 녹화할 때마다 바로 저장된다.

## 무엇을 더 모으면 좋은가

* **다른 사람의 플레이.** 지금 데이터는 3명이고, 뻗는 도중의 기록은 1명 것뿐이다.
* 비스듬히 선 자세의 펀치와 어퍼컷, 짧게 올리는 어퍼컷
* `none`에는 가만히 선 자세만 말고 팔을 조금 움직이기, 가드를 올렸다 내리기, 상체 숙이기도 넣는다. 헛공격을 줄이는 데 가장 효과가 있다.

## 다시 학습하기

[`experiments/instant_v13/README.md`](../experiments/instant_v13/README.md)의 "다시 만들기"를 따른다. 결과가 `tools/pose_model.npz`에 저장된다. 기준 확률은 `tools/action_decider.py`의 `SENSITIVITIES`에 있다.
