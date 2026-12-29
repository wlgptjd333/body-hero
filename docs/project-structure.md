# 폴더와 구조

| 폴더 | 내용 |
|---|---|
| `autoload/` | 전역 스크립트: 저장 상태(`GameState`), 설정(`Settings`), UI 테마(`UITheme`), 화면 효과(`ScreenFx`), 효과음(`Sfx`) |
| `state/` | 저장되는 진행 상황을 부분별로 나눈 모듈과 밸런스 상수 |
| `webcam/` | 웹캠 프로그램 켜고 끄기, UDP 받기(`WebcamLink`), 뼈대 표시 |
| `fight/` | 경기 화면 하나와 스테이지별 수치(`stages/*.tres`) |
| `menu/` | 첫 화면과 창들 (상대 고르기, 상점, 기록, 방법, 설정) |
| `assets/` | 그림, 소리, 글꼴(Black Han Sans, `fonts/OFL.txt`). 효과음 출처는 `audio/sfx/CREDITS.txt` |
| `tools/` | 웹캠 동작 인식(파이썬). 배포할 때 실행 파일 옆에 그대로 들어간다 |
| `training/` | 학습 데이터와 녹화 도구 |
| `experiments/` | 모델 비교 실험과 결과. 게임은 쓰지 않는다 |
| `tests/` | `unit/`, `integration/`(GUT), `python/`(unittest) |

`tools/`, `training/`, `experiments/`, `docs/`에는 `.gdignore`가 있어 Godot이 읽지 않는다.

## 주먹 하나가 지나는 길

```
카메라 → webcam_bridge.py → UDP → WebcamLink → fight.gd → player.gd → fight.gd → match_state.gd → enemy.gd
         자세·판정                  action 신호   입력 모음   글러브 이동   닿은 순간    피해 계산        맞는 모습
```

키보드도 `fight.gd`의 `_on_action`으로 똑같이 들어온다.

주먹의 세기는 동작보다 조금 늦게 정해진다. `player.gd`는 뻗기 시작할 때의 어림값으로 글러브 속도를 정하고, 닿는 순간 `WebcamLink.power(번호)`를 다시 읽어 피해를 정한다.

## 역할

* **`GameState`** 저장되는 것만 가진다. 모듈의 `changed` 신호를 받으면 1초 뒤에 한 번 저장하고, 끌 때도 저장한다. 경기 중 체력·스태미너·콤보는 여기 없다.
* **`match_state.gd`** 경기 규칙과 수치. 노드를 모른다. 경기마다 새로 만들어서 지난 경기의 버프가 남지 않는다.
* **`enemy.gd`** 적의 상태 기계. 허용되는 전환은 `TRANSITIONS`에, 공격 종류는 `MOVES`에 있다. 공격 시계는 맞는 동안에도 계속 간다.
* **`player.gd`** 글러브 움직임. 뻗는 중에 들어온 공격은 0.25초까지 기억했다가 이어서 낸다.
* **`fight.gd`** 위의 것들을 잇고 준비·승패·일시정지를 진행한다.
* **`telegraph.gd`** 적의 공격 예고. 주먹 자리(`.tres`의 `fist`)에서 고리가 좁혀진다.
* **`hit_fx.gd`** 타격 획, 조각, 고리, 숫자. 글자가 뜨는 자리는 `fight.gd` 위쪽 상수에 모여 있고, 한 자리에는 하나만 뜬다.
* **`choice_overlay.gd`** 일시정지·승패·버프 창. 왼손·오른손 공격으로도 고를 수 있다.
* **화면의 생김새** 식당 메뉴판. 짙은 갈색 바탕, 포장지색 그림판(`Paper`), 겨자색은 지금 고른 것과 값에만. 둥근 상자·네온·유리 효과는 쓰지 않고, 목록은 상자 대신 선과 점선으로 나눈다. 별·버프 그림은 글자나 이모지 대신 먹선 그림(`menu/stars.gd`, `menu/shop_picture.gd`). 첫 화면의 배경은 다음 상대의 경기장이다. 줄바꿈은 `UITheme.label(…, true)`가 띄어쓰기에서만 하게 한다.
* **`menu/popup.gd`** 모든 창의 틀. 창은 `_build()`에서 내용을 만들고 값이 바뀌면 `refresh()`한다. 갈래 단추는 `tabs()`, 왼쪽 그림과 오른쪽 목록은 `picker()`, 점선으로 잇는 한 줄은 `entry()`.
* **`menu/move_figure.gd`** 게임 방법의 움직이는 사람. 자세는 `POSES`, 순서는 `MOVES`에 숫자로 적혀 있다.
* **`menu/shop_picture.gd`** 상점 그림. 고른 글러브와 타격 효과로 지금 상대를 때리는 모습을 경기에서 쓰는 것 그대로 보여 준다. 글러브 색은 `fight/glove.gdshader`가 빨간 곳만 바꾼다.

## 저장 파일 (`user://`)

| 파일 | 내용 |
|---|---|
| `body_hero_stats.cfg` | 진행 상황. v1.0부터 같은 키를 쓴다 |
| `display_settings.cfg` | 화면, 소리, 카메라, 민감도 |
| `input.cfg` | 바꾼 키 |

## 스테이지 추가

1. `assets/textures/characters/enemies/<이름>/`에 `<이름>_idle_01.png`, `_hit_`, `_ko_`, `_punch_l_`을 넣는다. `_uhit_`, `_intro_`, `_rage_`, `_special_`은 있으면 쓴다.
2. `fight/stages/`의 `.tres` 하나를 복제해 값을 바꾼다. `fist`는 `_punch_l_03` 그림에서 주먹의 위치, `feet`는 `_idle_01` 그림에서 발바닥의 높이다. `moves`에 공격 종류와 비중을 적는다.
3. `state/stages.gd`의 `IDS`에 id를 넣는다.

## 배포

1. Godot에서 Windows로 내보낸다.
2. `powershell -File tools\package_release.ps1 -ExportDir "내보낸 폴더"`로 `tools/`를 옆에 복사한다.
3. `tools/python_embed/`까지 넣어 두면 받는 사람이 처음 켤 때 내려받지 않아도 된다.
