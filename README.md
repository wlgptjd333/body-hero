<picture><source media="(prefers-reduced-motion: reduce) and (prefers-color-scheme: dark)" srcset="docs/images/pose-replay-b9a2d38f-still-dark.webp"/><source media="(prefers-reduced-motion: reduce)" srcset="docs/images/pose-replay-b9a2d38f-still-light.webp"/><source media="(prefers-color-scheme: dark)" srcset="docs/images/pose-replay-b9a2d38f-dark.webp"/><img src="docs/images/pose-replay-b9a2d38f-light.webp" width="100%" alt="Body Hero. 웹캠 하나로 하는 2D 복싱 게임. 실제 플레이 기록으로 움직이는 버거집 직원 캐릭터와, 같은 순간 모델이 낸 동작 확률 그래프"/></picture>

[![release](https://img.shields.io/github/v/release/wlgptjd333/body-hero?style=flat-square&color=555&label=release)](https://github.com/wlgptjd333/body-hero/releases/latest)
![platform](https://img.shields.io/badge/Windows-10%20%7C%2011-555?style=flat-square)
![engine](https://img.shields.io/badge/Godot-4.6-478cbf?style=flat-square)
![license](https://img.shields.io/badge/license-MIT-555?style=flat-square)

게임패드도 VR 장비도 필요 없습니다. 노트북 웹캠 앞에서 펀치, 어퍼컷, 가드, 스쿼트를 하면 게임 속 글러브가 그대로 움직입니다.

**[게임 받기](https://github.com/wlgptjd333/body-hero/releases/latest)** · [인식 파이프라인](#인식-파이프라인) · [성능](#성능) · [개발 환경](#개발-환경)

| 99.6% | 97 ms | 517회 | 1대 |
|:---:|:---:|:---:|:---:|
| 플레이 기록 재생 정답률 | 동작 시작 → 판정 (중앙값) | 시험한 동작 지시 (1명) | 필요한 장비: 웹캠 |

<sub>3인 팀 프로젝트 · 팀장 지혜성: 동작 인식 모델과 게임 대부분 개발. 위 그림의 캐릭터는 실제 플레이에서 저장한 관절 좌표로 움직이고, 그래프는 같은 순간 v1.1 모델이 낸 확률입니다 (인식이 잘된 기록에서 동작 6개 발췌, 자세와 흔들림 보정).</sub>

## 동작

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

## 전투

- 적이 때리기 전에 주먹 자리에 **고리**가 뜨고, 좁혀져서 가운데 원에 닿는 순간 맞습니다. 그 전에 **어퍼컷**을 맞히면 공격이 끊기고 피해가 두 배(카운터)로 들어갑니다.
- 공격이 닿기 직전에 가드를 올리면 **완벽한 가드**입니다. 피해가 없고 적이 1초 동안 비틀거립니다.
- **세게(빠르게) 치면 더 아픕니다.** 손목이 움직인 속도를 자기 평소와 견주어 약·보통·강으로 나누고, 피해·글러브 속도·타격 효과가 달라집니다. 진짜 힘이 아니라 빠르기를 재는 것이라 카메라 정면으로 뻗는 주먹은 덜 정확합니다.
- **붉은 두 겹 고리**는 강한 공격입니다. 가드로는 절반쯤만 막히니 앉아서 피하거나 어퍼컷으로 끊으세요.
- 스태미너가 모자라도 주먹은 나가지만 약합니다. 가드로 막으면 스태미너가 돌아옵니다.
- 창이 떠 있을 때는 왼손·오른손 공격으로 단추를 고를 수 있어서 키보드까지 갈 필요가 없습니다.

## 시작하기

> [Releases](https://github.com/wlgptjd333/body-hero/releases/latest)의 `BodyHero-v1.1.0.zip`은 **새로 만들기 전의 게임**입니다. 이 문서의 내용은 저장소의 최신 코드 기준이며, 아직 새 실행 파일은 올리지 않았습니다.

1. 압축을 풀고 `Body Hero.exe`를 실행합니다. Windows Defender가 막으면 **추가 정보 → 실행**을 누릅니다.
2. 카메라에서 1~2 m 떨어져 머리부터 골반까지 보이게 섭니다. 왼쪽 아래 상태가 '인식 중'으로 바뀌면 준비된 것입니다.
3. 다른 카메라를 쓰려면 **설정 → 웹캠**에서 고릅니다.

웹캠이 없어도 키보드로 모든 스테이지를 플레이할 수 있습니다. 키는 설정에서 바꿀 수 있습니다.

<details>
<summary><b>키보드 조작과 시스템 요구사항</b></summary>
<br/>

| 키 | 동작 |
|----|------|
| **A / Z** | 왼손 펀치 |
| **D / C** | 오른손 펀치 |
| **Q** | 왼손 어퍼컷 |
| **E** | 오른손 어퍼컷 |
| **Space** | 가드 (누르는 동안 유지) |
| **S** | 스쿼트 |
| **Esc** | 일시정지 |


| 항목 | 최소 사양 |
|------|-----------|
| **OS** | Windows 10 / 11 (64비트) |
| **RAM** | 8 GB 이상 권장 |
| **CPU** | Intel Core i5-8세대 이상 (웹캠 ML 사용 시) |
| **GPU** | 불필요 (CPU 전용 모드 기본) |
| **웹캠** | USB 또는 내장 카메라 (선택사항) |
| **저장공간** | 약 2 GB (압축 해제 시) |

</details>

### 스테이지

| 스테이지 | 몬스터 | 특징 |
|:---:|---|---|
| 1 | 불고기 버거 | 한 방씩, 가끔 강한 공격 |
| 2 | 콜라 | 빠른 원투 |
| 3 | 감자튀김 | 세 번까지 이어 때림 |
| 4 | 피자 | 맷집이 좋아 어퍼컷 두 번(강타는 한 번)에 끊김 |
| 5 | 치킨 | 때리는 척 속이고 때림 |
| **6** | **마라탕 (보스)** | 모든 기술을 섞음, 체력 절반에서 분노, 버프 선택 |
| 훈련 | 트레이닝 더미 | 쓰러져도 계속 나오는 연습 상대 |

## 인식 파이프라인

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

### 동작 인식 민감도

모델은 하나이고, 확률 기준만 다릅니다 ([자세히](docs/adr/0003-instant-model-only.md)).

| 민감도 | 정답 | 다른 공격이 먼저 | 가만히 있을 때 오발동 | 판정까지 (중앙값) |
|---|:---:|:---:|:---:|:---:|
| 안정 | 99.8% | 2회 | 0회 | 131 ms |
| **기본** | **99.6%** | 4회 | 0회 | **97 ms** |
| 민감 | 98.5% | 10회 | 3회 | 74 ms |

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

## 개발 환경

```bash
git clone https://github.com/wlgptjd333/body-hero.git
```

Godot 4.6으로 `project.godot`을 열고 **F5**를 누릅니다. `tools/python_embed/`가 없으면 첫 실행 때 자동으로 받습니다.

인식만 따로 보려면:

```bat
tools\run_python.bat webcam_bridge.py --preview --debug
```

테스트:

```bash
godot --headless --import
godot --headless -s addons/gut/gut_cmdln.gd
python -m unittest discover tests/python
```

첫 줄은 처음 받았을 때 한 번만 하면 됩니다. 테스트는 저장된 기록이나 웹캠을 건드리지 않습니다.

```text
autoload/       저장 상태, 설정, 테마, 화면 효과
state/          성장·상점·업적·기록, 밸런스 수치
webcam/         웹캠 프로그램 실행과 UDP 받기
fight/          경기 화면, 규칙, 스테이지 수치
menu/           첫 화면과 창
tools/          웹캠 동작 인식 (Python)
training/       학습 데이터와 녹화 도구
experiments/    모델 비교 실험과 기록
tests/          게임(GUT)과 인식(unittest) 테스트
```

자세한 구조는 [`docs/project-structure.md`](docs/project-structure.md)에 있습니다.

| 영역 | 기술 |
|---|---|
| 게임 | Godot 4.6, GDScript, GUT |
| 인식 | Python 3.10, MediaPipe, numpy |

## License

MIT © 2026 JiHyesung
