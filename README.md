<picture><source media="(prefers-reduced-motion: reduce) and (prefers-color-scheme: dark)" srcset="docs/images/pose-replay-919fcc9a-still-dark.webp"/><source media="(prefers-reduced-motion: reduce)" srcset="docs/images/pose-replay-919fcc9a-still-light.webp"/><source media="(prefers-color-scheme: dark)" srcset="docs/images/pose-replay-919fcc9a-dark.webp"/><img src="docs/images/pose-replay-919fcc9a-light.webp" width="100%" alt="Body Hero. 웹캠 하나로 하는 2D 복싱 게임. 실제 플레이 기록으로 움직이는 버거집 직원 캐릭터와, 같은 순간 모델이 낸 동작 확률 그래프"/></picture>

[![release](https://img.shields.io/github/v/release/wlgptjd333/body-hero?style=flat-square&color=555&label=release)](https://github.com/wlgptjd333/body-hero/releases/latest)
![platform](https://img.shields.io/badge/Windows-10%20%7C%2011-555?style=flat-square)
![engine](https://img.shields.io/badge/Godot-4.6-478cbf?style=flat-square)
![license](https://img.shields.io/badge/license-MIT-555?style=flat-square)

게임패드도 VR 장비도 필요 없습니다. 노트북 웹캠 앞에서 펀치, 어퍼컷, 가드, 스쿼트를 하면 게임 속 글러브가 그대로 움직입니다.

**[게임 받기](https://github.com/wlgptjd333/body-hero/releases/latest)** · [인식 파이프라인](#인식-파이프라인) · [성능](#성능) · [개발 환경](#개발-환경)

| 99.03% | 89.5% | 약 11 ms | 19,783 |
|:---:|:---:|:---:|:---:|
| 정확도 (녹화 단위 홀드아웃) | 처음 보는 녹화 묶음 (5겹) | 프레임당 처리 시간 | 모델 파라미터 |

<sub>3인 팀 프로젝트 · 팀장 지혜성: 동작 인식 모델과 게임 대부분 개발. 위 그림의 캐릭터는 실제 플레이에서 저장한 관절 좌표로 움직이고, 그래프는 같은 순간 게임 모델이 낸 확률입니다 (인식이 잘된 기록에서 동작 6개 발췌, 자세와 흔들림 보정).</sub>

## 동작

<table>
<tr>
<td align="center"><img src="docs/images/actions/none.jpg" width="380" alt="대기 (None)"/><br/><b>대기 (None)</b></td>
<td align="center"><img src="docs/images/actions/guard.jpg" width="380" alt="가드 (Guard)"/><br/><b>가드 (Guard)</b> · 받는 데미지 감소</td>
</tr>
<tr>
<td align="center"><img src="docs/images/actions/punch_l.jpg" width="380" alt="왼손 펀치 (Punch L)"/><br/><b>왼손 펀치 (Punch L)</b> · 보통 데미지</td>
<td align="center"><img src="docs/images/actions/punch_r.jpg" width="380" alt="오른손 펀치 (Punch R)"/><br/><b>오른손 펀치 (Punch R)</b> · 보통 데미지</td>
</tr>
<tr>
<td align="center"><img src="docs/images/actions/upper_l.jpg" width="380" alt="왼손 어퍼컷 (Upper L)"/><br/><b>왼손 어퍼컷 (Upper L)</b> · 강한 데미지</td>
<td align="center"><img src="docs/images/actions/upper_r.jpg" width="380" alt="오른손 어퍼컷 (Upper R)"/><br/><b>오른손 어퍼컷 (Upper R)</b> · 강한 데미지</td>
</tr>
<tr>
<td align="center" colspan="2"><img src="docs/images/actions/squat.jpg" width="380" alt="스쿼트 (Squat)"/><br/><b>스쿼트 (Squat)</b> · 체력 회복</td>
</tr>
</table>

어퍼컷은 팔꿈치를 직각에 가깝게 유지한 채 아래에서 위로 올리면 더 잘 인식됩니다.

## 시작하기

1. [Releases](https://github.com/wlgptjd333/body-hero/releases/latest)에서 `BodyHero-v1.1.0.zip`(약 740 MB)을 받아 압축을 풉니다.
2. `Body Hero.exe`를 실행합니다. 설치는 필요 없습니다. Windows Defender가 막으면 **추가 정보 → 실행**을 누릅니다.
3. **설정 → 웹캠**에서 카메라를 고르고 **적용**을 누릅니다. 스테이지에 들어가면 인식이 자동으로 켜집니다.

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
| **S** | 스쿼트 (HP 회복) |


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
| 1 | 불고기 햄버거 | 느리지만 묵직한 펀치 |
| 2 | 콜라 | 빠르고 강력한 공격 |
| 3 | 감자튀김 | 날카로운 연속 공격 |
| 4 | 피자 | 강한 내구도, 둔한 움직임 |
| 5 | 치킨 | 모든 능력치 최고 |
| **6** | **마라탕 (보스)** | 보스 페이즈와 버프 선택 |
| 훈련 | 트레이닝 더미 | 쓰러져도 계속 나오는 연습 상대 |

## 인식 파이프라인

```mermaid
flowchart LR
    A["웹캠<br/>30 FPS"] --> B["MediaPipe Pose<br/>관절 33개"]
    B --> C["어깨 중심 정규화<br/>프레임당 99개 값"]
    C --> D["1D-CNN<br/>4프레임 → 7동작"]
    D --> E["후처리 4단계"]
    E -->|UDP| F["Godot 4.6<br/>60 FPS"]
    K["키보드"] --> F
```

| 단계 | 내용 |
|---|---|
| 모델 | Conv1D(64, k=3) → BatchNorm → GlobalAveragePooling → Dense(7). 파일 크기 269 KB |
| 후처리 | EMA 평활 → 히스테리시스 → 어퍼컷 게이팅 → 재무장 · 쿨다운 |
| 연결 | 인식(Python)과 게임(GDScript)을 별도 프로세스로 나누고 로컬 UDP로 연결 |

### 인식 프로필

반응 속도와 오입력 사이의 균형을 플레이어가 고릅니다.

| 프로필 | 직선 펀치 확정 | 어퍼컷 확정 | 특징 |
|---|---|---|---|
| **정밀 (Precise, 기본)** | 3프레임 | 2프레임 | 잘못된 입력이 가장 적음 |
| 균형 (Balanced) | 2프레임 | 2프레임 | 반응이 조금 더 빠름 |
| 빠름 (Rapid) | 1프레임 | 1프레임 | 기준 확률도 낮춰 빠르지만 오발동이 늘 수 있음 |
| 최대 속도 (Max Speed) | 1프레임 | 1프레임 | 가장 빠르고 가장 관대함 |

## 성능

| 지표 | 값 |
|---|---|
| 정확도 (녹화 단위 20% 홀드아웃) | **99.03%**, Macro F1 99.07% |
| 정확도 (처음 보는 녹화 묶음, 5겹 교차검증) | 평균 **89.5%** (81.8–93.8%) |
| 처리 시간 (포즈 추정 + 분류) | 프레임당 약 11 ms |
| 실행 속도 | 인식 30 FPS, 게임 60 FPS (GPU 없음) |

학습 데이터는 3명이 녹화했습니다(1,105개, 66,300프레임). 그 밖의 사람에 대한 정확도는 아직 재지 않았습니다.

<details>
<summary><b>동작별 Recall · Precision</b></summary>
<br/>

| 동작 | Recall | Precision |
|------|--------|-----------|
| none (대기) | 98.1% | 99.1% |
| guard (가드) | 98.7% | 99.8% |
| punch_l (왼손 펀치) | 99.8% | 99.0% |
| punch_r (오른손 펀치) | 97.3% | 98.8% |
| upper_l (왼손 어퍼컷) | 99.9% | 99.8% |
| upper_r (오른손 어퍼컷) | 99.9% | 97.3% |
| squat (스쿼트) | 100.0% | 99.8% |

</details>

### v1.1에서 고친 문제

어퍼컷을 올리는 도중에 직선 펀치가 먼저 확정되면, 뒤따르는 어퍼컷이 버려지고 있었습니다. 모델을 다시 학습하고 직선 펀치의 확정 프레임을 2에서 3으로 늘렸습니다. 대신 동작을 시작해서 공격이 나가기까지의 시간은 205 ms에서 228 ms로 늘었습니다.

| 같은 플레이 기록을 재생한 비교 | v1.0 | v1.1 |
|---|:---:|:---:|
| 어퍼컷 정답 | 37.3% | **91.0%** |
| 다른 공격이 먼저 나간 비율 | 24.8% | **4.0%** |

설정을 정한 뒤 새로 기록한 플레이에서는 73.5% → 88.2%였습니다. 모두 실험자 1명의 기록입니다. 자세한 분석은 [`tools/MODEL_v1.1.md`](tools/MODEL_v1.1.md), 실험 스크립트와 원본 결과는 [`experiments/`](experiments/)에 있습니다.

### 알려진 약점

비스듬히 서서 하는 오른손 어퍼컷은 펀치로 먼저 인식될 때가 있습니다. 실험자 1명의 플레이에서 정면은 12번 모두 맞았지만, 비스듬한 자세는 5번 중 2번만 첫 판정이 맞았습니다. 확인한 내용과 개선 계획은 [#1](https://github.com/wlgptjd333/body-hero/issues/1)에 정리했습니다. 데이터를 바꿔 다시 학습해 봤지만 v1.1보다 확실히 나은 모델은 나오지 않아 그대로 두었습니다([실험 보고서](experiments/retrain_angle/README.md)).

## 개발 환경

```bash
git clone https://github.com/wlgptjd333/body-hero.git
```

Godot 4.6으로 `project.godot`을 열고 **F5**를 누릅니다. `tools/python_embed/`가 없으면 첫 실행 때 Releases에서 자동으로 받습니다. 인터넷이 없으면 `python_embed.zip`을 `tools/`에 넣습니다.

```bash
cd tools
python_embed\python.exe collect_pose_data.py          # 포즈 데이터 녹화
python_embed\python.exe train_pose_classifier_seq.py  # 4프레임 모델 학습
python_embed\python.exe udp_send_webcam_ml.py         # 실시간 추론 → 게임
```

테스트 59개 (GUT):

```bash
godot --headless -s addons/gut/gut_cmdln.gd -d --path .
```

```text
games/boxing/   스테이지 7개, 적 FSM, 전투 판정
scripts/        전역 상태(GameState)와 UI
tools/          데이터 수집, 학습, 웹캠 추론 브리지, 배포 모델
experiments/    반복 비교 실험, 교차검증, 실플레이 기록과 분석
tests/unit/     적 FSM · GameState 테스트
docs/           UDP 형식, 상태 관리 규칙, 설계 기록
```

| 영역 | 기술 |
|---|---|
| 게임 | Godot 4.6, GDScript, GUT |
| 인식 | Python 3.10, MediaPipe 1.0.1, TensorFlow 2.21 (Keras 3) |

## License

MIT © 2026 JiHyesung
