<picture><source media="(prefers-reduced-motion: reduce) and (prefers-color-scheme: dark)" srcset="docs/images/pose-replay-b9a2d38f-still-dark.webp"/><source media="(prefers-reduced-motion: reduce)" srcset="docs/images/pose-replay-b9a2d38f-still-light.webp"/><source media="(prefers-color-scheme: dark)" srcset="docs/images/pose-replay-b9a2d38f-dark.webp"/><img src="docs/images/pose-replay-b9a2d38f-light.webp" width="100%" alt="Body Hero. 웹캠 하나로 하는 2D 복싱 게임. 실제 플레이 기록으로 움직이는 버거집 직원 캐릭터와, 같은 순간 모델이 낸 동작 확률 그래프"/></picture>

[![release](https://img.shields.io/github/v/release/wlgptjd333/body-hero?style=flat-square&color=555&label=release)](https://github.com/wlgptjd333/body-hero/releases/latest)
![platform](https://img.shields.io/badge/Windows-10%20%7C%2011-555?style=flat-square)
![engine](https://img.shields.io/badge/Godot-4.6-478cbf?style=flat-square)
![license](https://img.shields.io/badge/license-MIT-555?style=flat-square)

밤마다 야식이 찾아옵니다. 노트북 웹캠 앞에서 펀치, 어퍼컷, 가드, 스쿼트를 해서 돌려보내세요. 게임패드도 VR 장비도 필요 없습니다.

<table>
<tr>
<td><img src="docs/images/game/menu.webp" alt="첫 화면. 밤 9시의 불고기 버거가 기다리고, 오른쪽에 오늘의 운동과 도전이 있다"/></td>
<td><img src="docs/images/game/hit.webp" alt="감자튀김에게 강타를 맞힌 순간. 타격 효과는 불닭, 글러브는 단무지"/></td>
</tr>
<tr>
<td><img src="docs/images/game/warn.webp" alt="치킨의 강한 공격을 알리는 붉은 두 겹 고리"/></td>
<td><img src="docs/images/game/ko.webp" alt="치킨을 쓰러뜨린 순간. 왼쪽 위에 새로 연 업적이 뜬다"/></td>
</tr>
</table>

**[게임 받기](https://github.com/wlgptjd333/body-hero/releases/latest)** · [하는 법](#하는-법) · [인식 원리](#인식-원리) · [성능](#성능) · [개발](#개발)

| 99.6% | 97 ms | 517회 | 1대 |
|:---:|:---:|:---:|:---:|
| 플레이 기록 재생 정답률 | 동작 시작 → 판정 (중앙값) | 시험한 동작 지시 (1명) | 필요한 장비: 웹캠 |

<sub>3인 팀 프로젝트 · 팀장 지혜성: 개발 총괄 (동작 인식 모델, 게임, 배포). 위 그림의 캐릭터는 실제 플레이에서 저장한 관절 좌표로 움직이고, 그래프는 같은 순간 v1.1 모델이 낸 확률입니다 (인식이 잘된 기록에서 동작 6개 발췌, 자세와 흔들림 보정).</sub>

## 시작하기

[Releases](https://github.com/wlgptjd333/body-hero/releases/latest)에서 `BodyHero-v2.0.1.zip`을 받아 풀고 `Body Hero.exe`를 켭니다. 설치할 것은 없습니다. Windows가 "PC 보호" 창을 띄우면 **추가 정보 → 실행**을 누르세요. 서명하지 않은 프로그램이라 나오는 창입니다.

1. 카메라에서 1~2 m 떨어져 머리부터 골반까지 보이게 섭니다. 첫 화면 오른쪽 아래에 뼈대가 보이고 '인식 중'이라고 나오면 준비가 끝났습니다.
2. **싸우기**를 누릅니다. 창이 떠 있을 때는 왼손·오른손 주먹으로도 단추를 고를 수 있습니다.
3. 잘 안 되면 **설정 → 웹캠**에서 카메라와 민감도를 바꿉니다.

웹캠이 없어도 키보드로 모두 할 수 있고, 키는 설정에서 바꿉니다.

| A / Z | D / C | Q | E | Space | S | Esc |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| 왼손 펀치 | 오른손 펀치 | 왼손 어퍼컷 | 오른손 어퍼컷 | 가드 (누르는 동안) | 스쿼트 | 쉬기 |

Windows 10·11(64비트)에서 쓰도록 만들었습니다. 그래픽 카드는 필요 없습니다.

## 하는 법

<table>
<tr>
<td align="center"><img src="docs/images/actions/none.jpg" width="380" alt="대기 (None)"/><br/><b>대기 (None)</b></td>
<td align="center"><img src="docs/images/actions/guard.jpg" width="380" alt="가드 (Guard)"/><br/><b>가드 (Guard)</b> · 피해 80% 감소, 딱 맞춰 막으면 0</td>
</tr>
<tr>
<td align="center"><img src="docs/images/actions/punch_l.jpg" width="380" alt="왼손 펀치 (Punch L)"/><br/><b>왼손 펀치 (Punch L)</b> · 빠르고 가벼움</td>
<td align="center"><img src="docs/images/actions/punch_r.jpg" width="380" alt="오른손 펀치 (Punch R)"/><br/><b>오른손 펀치 (Punch R)</b> · 빠르고 가벼움</td>
</tr>
<tr>
<td align="center"><img src="docs/images/actions/upper_l.jpg" width="380" alt="왼손 어퍼컷 (Upper L)"/><br/><b>왼손 어퍼컷 (Upper L)</b> · 피해 2배, 적의 공격을 끊음</td>
<td align="center"><img src="docs/images/actions/upper_r.jpg" width="380" alt="오른손 어퍼컷 (Upper R)"/><br/><b>오른손 어퍼컷 (Upper R)</b> · 피해 2배, 적의 공격을 끊음</td>
</tr>
<tr>
<td align="center" colspan="2"><img src="docs/images/actions/squat.jpg" width="380" alt="스쿼트 (Squat)"/><br/><b>스쿼트 (Squat)</b> · 잠깐 회피, 4초마다 체력 회복</td>
</tr>
</table>

어퍼컷은 팔꿈치를 직각에 가깝게 유지한 채 아래에서 위로 올리면 더 잘 인식됩니다.

- 상대가 때리기 전에 주먹 자리에 **고리**가 뜨고, 좁혀져서 가운데 원에 닿는 순간 맞습니다. 그 전에 **어퍼컷**을 맞히면 공격이 끊기고 피해가 두 배입니다(카운터).
- 닿기 직전에 가드를 올리면 **완벽한 가드**입니다. 피해가 없고 상대가 1초 동안 비틀거립니다.
- **붉은 두 겹 고리**는 강한 공격입니다. 가드로는 절반쯤만 막히니 앉아서 피하거나 어퍼컷으로 끊으세요.
- **빠르게 칠수록 아픕니다.** 손목 속도를 자기 평소와 견주어 약·보통·강으로 나눕니다. 힘이 아니라 빠르기를 재는 것이라, 카메라 정면으로 뻗는 주먹은 덜 정확합니다.

### 밤의 상대들

| 시각 | 상대 | 하는 말 | 싸우는 법 |
|---|---|---|---|
| 밤 9시 | 불고기 버거 | "저녁 먹은 지 세 시간이나 지났잖아." | 한 방씩, 가끔 강한 공격 |
| 밤 10시 | 콜라 | "한 캔만 따. 딱 한 캔만." | 빠른 왼손·오른손 |
| 밤 11시 | 감자튀김 | "하나만 집어 먹고 말 거지?" | 세 번까지 이어 때림 |
| 자정 | 피자 | "한 조각 남기면 아깝잖아." | 어퍼컷을 두 번 맞혀야 끊김 |
| 새벽 1시 | 치킨 | "반반으로 할까? 무도 많이 줄게." | 때리는 척 속임 |
| **새벽 2시** | **마라탕** | "몇 단계까지 버틸래?" | 모두 섞어 쓰고, 체력 절반에서 끓어오름 |

난이도는 순한맛, 보통맛, 매운맛입니다. 움직인 만큼 동전 **스웨트**를 받고(져도 받습니다) 이기거나 오늘의 도전, 업적을 이루면 더 받습니다. 스웨트로 능력치를 올리고 준비물, 글러브, 타격 효과를 삽니다. 자세한 규칙은 [게임 안내서](docs/game.md)에 있습니다.

## 인식 원리

```mermaid
flowchart LR
    A["웹캠<br/>30 FPS"] --> B["MediaPipe Pose<br/>관절 33개"]
    B --> C["플레이어 고르기<br/>어깨 중심 정규화"]
    C --> D["모델 4개 묶음<br/>4프레임 → 7동작"]
    D --> E["판정<br/>동작 한 번으로"]
    E -->|UDP| F["Godot 4.6<br/>글러브 → 적"]
    K["키보드"] --> F
```

| 단계 | 내용 |
|---|---|
| 모델 | 작은 GRU 2개와 완전연결망 2개의 평균. 펀치를 **뻗는 도중**에 판정합니다. numpy만으로 계산해서 TensorFlow가 필요 없습니다 |
| 판정 | 확률이 기준을 넘으면 바로 공격. 같은 손은 팔을 거둘 때까지 다시 나가지 않습니다. 펀치인지 어퍼컷인지 애매하면 손의 높이와 움직임으로 정합니다 |
| 연결 | 인식(Python)과 게임(GDScript)은 별도 프로그램입니다. 동작마다 번호를 붙여 겹쳐 보내므로 패킷이 사라져도 펀치가 빠지지 않습니다 ([형식](docs/udp-protocol.md)) |

### 민감도

모델은 하나이고, 확률 기준만 다릅니다 ([자세히](docs/recognition.md)).

| 민감도 | 정답 | 다른 공격이 먼저 | 가만히 있을 때 오발동 | 판정까지 (중앙값) |
|---|:---:|:---:|:---:|:---:|
| 차분하게 | 99.8% | 2회 | 0회 | 131 ms |
| **보통** | **99.6%** | 4회 | 0회 | **97 ms** |
| 예민하게 | 98.5% | 10회 | 3회 | 74 ms |

## 성능

위 표는 실험자 **1명**의 플레이 기록 5회차(동작 지시 517회)를 재생한 값입니다. 시험하는 회차는 매번 학습에서 뺐습니다. 지연에는 카메라가 영상을 넘기는 시간과 화면에 그리는 시간이 빠져 있습니다. 게임이 동작을 받은 뒤 글러브가 적에게 닿기까지는 펀치 약 67 ms, 어퍼컷 약 105 ms입니다.

**아직 모르는 것**

- 새 모델을 실제 웹캠 앞에서, 다른 사람이, Windows 실행 파일로 플레이했을 때의 성능
- 학습 데이터는 3명이 녹화했습니다(1,105개, 66,300프레임). 처음 보는 녹화 묶음에서는 쉬다가 바로 뻗는 직선 펀치 정답이 85~88%로 더 낮습니다.
- 짧게 올리는 어퍼컷을 살린 규칙과 주먹 세기의 기준은 실험자 1명의 기록과, 그 기록을 계산으로 줄인 자료로 맞춘 것입니다 ([시험 결과](experiments/instant_v13/README.md)).

<details>
<summary><b>v1.1까지의 모델 기록</b></summary>

### v1.1에서 고친 문제

어퍼컷을 올리는 도중에 직선 펀치가 먼저 확정되면, 뒤따르는 어퍼컷이 버려지고 있었습니다. 모델을 다시 학습하고 직선 펀치의 확정 프레임을 2에서 3으로 늘렸습니다. 대신 동작을 시작해서 공격이 나가기까지의 시간은 205 ms에서 228 ms로 늘었습니다.

| 같은 플레이 기록을 재생한 비교 | v1.0 | v1.1 |
|---|:---:|:---:|
| 어퍼컷 정답 | 37.3% | **91.0%** |
| 다른 공격이 먼저 나간 비율 | 24.8% | **4.0%** |

설정을 정한 뒤 새로 기록한 플레이에서는 73.5% → 88.2%였습니다. 모두 실험자 1명의 기록입니다. 자세한 분석은 [`MODEL_v1.1.md`](experiments/v11_model/MODEL_v1.1.md), 실험 스크립트와 원본 결과는 [`experiments/`](experiments/)에 있습니다.

### 알려진 약점

비스듬히 서서 하는 오른손 어퍼컷은 펀치로 먼저 인식될 때가 있습니다. 실험자 1명의 플레이에서 정면은 12번 모두 맞았지만, 비스듬한 자세는 5번 중 2번만 첫 판정이 맞았습니다. 확인한 내용과 개선 계획은 [#1](https://github.com/wlgptjd333/body-hero/issues/1)에 정리했습니다. 데이터를 바꿔 다시 학습해 봤지만 v1.1보다 확실히 나은 모델은 나오지 않아 그대로 두었습니다([실험 보고서](experiments/retrain_angle/README.md)).

v1.1 모델의 정확도는 녹화 단위 홀드아웃에서 99.03%, 처음 보는 녹화 묶음 5겹에서 평균 89.5%였습니다.

</details>

## 개발

```bash
git clone https://github.com/wlgptjd333/body-hero.git
```

Godot 4.6으로 `project.godot`을 열고 **F5**를 누릅니다. 소스로 켤 때는 인식용 파이썬을 첫 실행 때 자동으로 받습니다(Windows).

| 문서 | 내용 |
|---|---|
| [개발 안내](docs/development.md) | 구조, 테스트, 상대 추가하기, 배포 |
| [게임 안내서](docs/game.md) | 이야기, 규칙, 재화, 말투와 화면 |
| [동작 인식](docs/recognition.md) | 모델과 판정, 민감도, 학습 데이터 모으기 |
| [UDP 형식](docs/udp-protocol.md) | 인식 프로그램과 게임이 주고받는 것 |
| [실험 기록](experiments/README.md) | 모델 비교와 원본 결과 |

게임은 Godot 4.6과 GDScript, 인식은 Python 3.10과 MediaPipe, numpy로 만들었습니다.

## License

MIT © 2026 JiHyesung. 함께 쓰는 글꼴과 엔진의 라이선스는 [licenses](licenses)에 있습니다.
