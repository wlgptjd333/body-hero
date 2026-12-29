# 개발 안내

Godot 4.6과 GDScript로 만든 게임, 그리고 따로 도는 파이썬 인식 프로그램입니다. 규칙과 말투는 [game.md](game.md), 인식은 [recognition.md](recognition.md)에 있습니다.

## 실행과 테스트

Godot 4.6으로 `project.godot`을 열고 F5를 누릅니다. Windows에서는 첫 실행 때 인식용 파이썬을 자동으로 받습니다. 다른 운영체제에서는 직접 만듭니다.

```bash
python3 -m venv tools/venv_ml
tools/venv_ml/bin/pip install -r tools/requirements.txt
```

테스트:

```bash
godot --headless --import                       # 처음 받았을 때 한 번
godot --headless -s addons/gut/gut_cmdln.gd     # 게임
python -m unittest discover tests/python        # 인식과 배포
```

`tests/unit`은 규칙과 저장, `tests/integration`은 진짜 경기 화면에 키보드와 UDP를 넣어 보는 시험입니다. 플레이어의 저장 파일, 설정, 웹캠은 건드리지 않습니다. 버그를 고칠 때는 실패하는 테스트를 먼저 씁니다.

## 폴더

| 폴더 | 내용 |
|---|---|
| `autoload/` | 어디서나 쓰는 것: 진행 상황 `GameState`, 설정 `Settings`, 색과 글자 `UITheme`, 흔들림 `ScreenFx`, 효과음 `Sfx` |
| `state/` | 저장되는 것을 하나씩 나눈 모듈(스웨트와 능력치, 상점, 업적, 도전, 운동, 전적)과 수치 `balance.gd` |
| `fight/` | 경기 화면 하나와 상대마다의 수치·대사 `stages/*.tres` |
| `menu/` | 첫 화면과 창들. 창의 틀은 `popup.gd` |
| `webcam/` | 인식 프로그램 켜고 끄기, UDP 받기, 뼈대 그리기 |
| `assets/` | 그림, 소리, 글꼴 |
| `tools/` | 인식 프로그램. 배포할 때 실행 파일 옆에 들어감 |
| `training/`, `experiments/` | 학습 데이터, 모델 실험. 게임은 쓰지 않음 |

## 주먹 하나가 지나는 길

```
카메라 → webcam_bridge.py → UDP → WebcamLink → fight.gd → player.gd → fight.gd → match_state.gd → enemy.gd
         자세·판정                  action 신호   입력 모음   글러브 이동   닿은 순간    피해 계산        맞는 모습
```

키보드도 `fight.gd`의 `_on_action`으로 똑같이 들어옵니다. 세기는 동작보다 조금 늦게 정해지므로, 글러브가 닿는 순간 `WebcamLink.power(번호)`를 다시 읽어 피해를 정합니다.

- `match_state.gd`는 경기 규칙만 알고 노드를 모릅니다. 그대로 테스트하려는 것이니 노드를 넣지 마세요.
- 스웨트를 주는 곳은 `GameState`의 `finish_workout()`과 `win()`, 그리고 업적·도전 신호뿐입니다.
- 색과 글자 크기는 `ui_theme.gd`에서만 정하고, 화면은 `theme_type_variation`만 고릅니다.

## 함께 바꿀 것

| 바꾸는 것 | 같이 볼 곳 |
|---|---|
| UDP 형식 | `tools/game_link.py`, `webcam/packet_reader.gd`, [udp-protocol.md](udp-protocol.md), 양쪽 테스트. 서로 못 알아들으면 버전을 올림 |
| 보내는 관절 `POSE_POINTS` (`webcam_bridge.py`) | `webcam/pose_view.gd`의 `BONES`, `webcam_link.gd`의 `hand()` |
| 주먹의 세기 기준 (`balance.gd`) | `tools/arm_motion.py`의 `PowerMeter`가 평소를 1.0으로 보낸다는 약속 |
| 민감도 | `tools/action_decider.py`, `autoload/settings.gd` |
| 공격 종류 `MOVES` (`enemy.gd`) | `fight/stages/*.tres`의 `moves` |
| 저장 키나 물건·업적의 id | 바꾸지 않습니다. 꼭 바꿔야 하면 `growth.gd`의 `VERSION`처럼 옛 파일을 옮기고 `test_old_save_file_is_kept`로 확인 |
| `tools/`에 새 파일 | `tools/release.py`의 `FILES` (빠지면 테스트가 알려 줌) |

## 저장 파일 (`user://`)

`body_hero_stats.cfg` 진행 상황, `display_settings.cfg` 설정, `input.cfg` 바꾼 키. 바뀐 뒤 1초에 한 번 모아서 저장하고 끌 때도 저장합니다.

## 상대 추가하기

1. `assets/textures/characters/enemies/<이름>/`에 `<이름>_idle_01.png`, `_hit_`, `_ko_`, `_punch_l_` 그림을 넣습니다. `_uhit_`, `_intro_`, `_rage_`, `_special_`은 있으면 씁니다.
2. `fight/stages/`의 `.tres`를 복제해 값과 대사를 바꿉니다. 각 값의 뜻은 `stage_config.gd`에 적혀 있습니다.
3. `state/stages.gd`의 `IDS`에 id를 넣습니다.

## 배포하기

1. Godot에서 Windows용으로 `build/BodyHero/`에 내보냅니다.
2. 함께 넣을 Windows용 파이썬을 만듭니다. `requirements.txt`가 바뀌지 않았으면 전에 만든 것을 그대로 씁니다.

```bash
python tools/build_python_embed.py
```

3. 인식 프로그램과 파이썬을 넣고 zip으로 묶습니다.

```bash
python tools/release.py build/BodyHero --with-python
```

`--with-python`을 빼면 zip은 작아지지만 받는 사람이 처음 켤 때 파이썬을 내려받습니다. 버전 번호는 `project.godot`의 `config/version`과 `export_presets.cfg`에 있습니다.

## Godot에서 자주 틀리는 것

- `uid://` 값을 지어내면 편집기가 멈출 수 있습니다. 비워 두면 Godot이 채웁니다. 이미 멈췄다면 캐시인 `.godot/`을 지웁니다.
- `class_name`은 전역 객체를 만들지 않습니다. `project.godot`의 `[autoload]`에 등록합니다.
- 노드를 옮길 때는 `remove_child`를 먼저, `add_child`를 나중에 합니다.
- 스크립트에서 테마를 바꿀 때는 `theme_override_*`에 넣지 말고 `add_theme_*_override()`를 부릅니다.
- `_ready()`는 자식이 먼저, 부모가 나중입니다. 순서에 기대지 말고 `enemy.setup(…)`처럼 부모가 자식의 함수를 부르게 합니다.
- 창(root)에 건 테마는 `CanvasLayer` 아래에 닿지 않습니다. 그래서 `ui_theme.gd`는 기본 테마에 합칩니다.
- 한글은 낱말 중간에서 줄이 바뀝니다. `UITheme.label(글, 모양, true)`는 띄어쓰기에서만 바꿉니다.
