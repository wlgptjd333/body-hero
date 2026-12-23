# Body Hero

웹캠 하나로 하는 2D 복싱 게임입니다. 펀치, 어퍼컷, 가드, 스쿼트를 인식해 몬스터와 싸웁니다.
전용 컨트롤러도, VR 장비도, GPU도 필요 없습니다.

[![release](https://img.shields.io/github/v/release/wlgptjd333/body-hero?style=flat-square&label=release&color=555)](https://github.com/wlgptjd333/body-hero/releases/latest)
![Windows 10 | 11](https://img.shields.io/badge/Windows-10%20%7C%2011-555?style=flat-square)
![Godot 4.6](https://img.shields.io/badge/Godot-4.6-555?style=flat-square)
[![MIT](https://img.shields.io/badge/license-MIT-555?style=flat-square)](LICENSE)

**[게임 다운로드 (Windows)](https://github.com/wlgptjd333/body-hero/releases/latest)**

| 동작 분류 정확도 | 처리 시간 | 모델 크기 | 어퍼컷 인식 |
|:---:|:---:|:---:|:---:|
| **99.03%**<br/><sub>녹화 단위 홀드아웃</sub> | **11 ms**<br/><sub>프레임당 · 30 FPS · CPU</sub> | **19,783**<br/><sub>파라미터 (269 KB)</sub> | **37.3 → 91.0%**<br/><sub>v1.0 → v1.1 · 같은 기록 재생</sub> |

## 동작 7가지

| | | |
|:---:|:---:|:---:|
| <img src="docs/images/actions/guard.jpg" width="250"><br/>**가드** · 받는 피해 감소 | <img src="docs/images/actions/punch_l.jpg" width="250"><br/>**왼손 펀치** | <img src="docs/images/actions/punch_r.jpg" width="250"><br/>**오른손 펀치** |
| <img src="docs/images/actions/upper_l.jpg" width="250"><br/>**왼손 어퍼컷** · 강한 피해 | <img src="docs/images/actions/upper_r.jpg" width="250"><br/>**오른손 어퍼컷** · 강한 피해 | <img src="docs/images/actions/squat.jpg" width="250"><br/>**스쿼트** · 체력 회복 |

나머지 하나는 아무 동작도 하지 않는 **대기**입니다. 어퍼컷은 팔꿈치를 직각에 가깝게 유지한 채 올리면 더 잘 인식됩니다.

## 시작하기

1. [Releases](https://github.com/wlgptjd333/body-hero/releases/latest)에서 `BodyHero-v1.1.0.zip`을 받아 압축을 풉니다.
2. `Body Hero.exe`를 실행합니다. 설치 과정은 없습니다.
3. **설정 → 웹캠**에서 카메라를 고르고 **적용**을 누릅니다. 스테이지에 들어가면 인식이 자동으로 켜집니다.

Windows가 실행을 막으면 **추가 정보 → 실행**을 누릅니다. 웹캠 없이 키보드만으로도 할 수 있습니다.

| 키 | 동작 | 키 | 동작 |
|---|---|---|---|
| `A` / `Z` | 왼손 펀치 | `D` / `C` | 오른손 펀치 |
| `Q` | 왼손 어퍼컷 | `E` | 오른손 어퍼컷 |
| `Space` | 가드 (누르는 동안) | `S` | 스쿼트 |

권장 사양: Windows 10/11 64비트, RAM 8 GB, Intel 8세대 i5 이상, 저장공간 2 GB.

## 동작 원리

```mermaid
flowchart LR
    A["웹캠<br/>480×360 · 30 FPS"] --> B["MediaPipe Pose<br/>관절 33개"]
    B --> C["어깨 중심 정규화<br/>4프레임 × 99"]
    C --> D["Conv1D + GAP<br/>동작 7가지"]
    D --> E["입력 확정<br/>평활화 · 확정 프레임 · 쿨다운"]
    E -->|UDP| F["Godot 4.6<br/>60 FPS"]
```

모델은 `Conv1D(64, k=3) → BatchNorm → GAP → Dense(7)`로 작습니다. 0.13초(4프레임)만 보고 판단해 반응이 빠르고, GPU 없이 게임과 함께 돌아갑니다.
인식은 별도 Python 프로세스에서 하고 결과만 UDP로 보냅니다. 웹캠이 없어도 게임은 키보드로 동작합니다.

## 어퍼컷 인식을 고친 과정

v1.0은 어퍼컷을 셋 중 하나꼴로만 맞혔습니다. 플레이 기록을 프레임 단위로 되돌려 보니, **어퍼컷을 올리는 도중 직선 펀치가 먼저 확정**되고 있었습니다. 같은 손의 연속 입력을 막는 규칙 때문에 뒤따라온 어퍼컷은 버려졌습니다.

그래서 두 가지를 바꿨습니다. 같은 구조의 모델을 다시 학습했고, 직선 펀치를 확정하는 데 필요한 프레임을 2에서 3으로 늘렸습니다.

| 같은 기록 재생 | 어퍼컷 정답 | 다른 공격이 먼저 나감 |
|---|:---:|:---:|
| v1.0 | 37.3% | 24.8% |
| 확정 프레임만 변경 | 56.7% | 17.6% |
| 모델만 변경 | 73.1% | 12.8% |
| **둘 다 변경 (v1.1)** | **91.0%** | **4.0%** |

대신 펀치 발동이 약 20 ms 늦어졌습니다. 더 빠른 반응을 원하면 설정에서 **균형** 프로필(2프레임)을 고르면 됩니다. 자세한 내용은 [`tools/MODEL_v1.1.md`](tools/MODEL_v1.1.md)에 있습니다.

## 한계

- 99.03%는 녹화 단위로 나눈 홀드아웃 결과입니다. 녹화 묶음을 통째로 빼고 평가한 5겹 교차검증에서는 **87~91%** 입니다.
- 어퍼컷 수치는 **실험자 1명**의 플레이 기록을 재생한 결과입니다. 이 사람은 학습 데이터도 녹화했습니다.

## 게임

스테이지 6개와 훈련 모드가 있습니다. 불고기 햄버거, 콜라, 감자튀김, 피자, 치킨을 차례로 이기면 마라탕 보스가 나옵니다. 보스전에는 페이즈와 버프 선택이 있고, 상점 · 업그레이드 · 업적 · 운동 기록을 지원합니다.

## 개발

```bash
git clone https://github.com/wlgptjd333/body-hero.git
```

Godot 4.6에서 `project.godot`을 열고 `F5`로 실행합니다. 처음 실행할 때 Python 환경을 Releases에서 자동으로 받습니다.

모델을 다시 학습하려면 `tools/`에서 녹화 → 학습 → 게임 연결 순서로 실행합니다.

```bat
python_embed\python.exe collect_pose_data.py
python_embed\python.exe train_pose_classifier_seq.py
python_embed\python.exe udp_send_webcam_ml.py
```

테스트는 [GUT](https://github.com/bitwes/Gut)로 돌립니다.

```bash
godot --headless -s addons/gut/gut_cmdln.gd -d --path .
```

```text
games/boxing/   스테이지 · 적 FSM · 전투 판정
scripts/        전역 상태(GameState)와 UI
tools/          데이터 수집 · 학습 · 추론 · UDP 연결
experiments/    모델 비교 실험과 실플레이 기록
tests/          적 FSM · GameState 단위 테스트
docs/           구조 · UDP 규격 · 설계 기록
```

## 만든 사람

3인 팀 프로젝트입니다. 팀장 [지혜성](https://github.com/wlgptjd333)이 동작 인식 모델과 게임 대부분을 개발했습니다.

[MIT](LICENSE) © 2026 JiHyesung
