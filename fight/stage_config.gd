class_name StageConfig
extends Resource
## 스테이지 하나의 그림과 적 수치. fight.tscn이 이걸 읽어 경기를 꾸민다.

@export var id := ""
@export var title := ""
@export var monster := ""
@export_multiline var description := ""
@export var background: Texture2D
## 적 그림. <폴더>/<폴더 이름>_idle_01.png 형식으로 찾는다
@export_dir var sprites := ""
@export var enemy_position := Vector2(576, 255)
@export var enemy_scale := 0.88
## 때리는 그림에서 주먹의 위치 (그림 가운데에서 잰 픽셀). 공격 예고를 여기에 띄운다
@export var fist := Vector2(-135, -30)
## 서 있는 그림에서 발바닥의 높이 (그림 가운데에서 아래로 잰 픽셀). 그림자를 여기에 놓는다
@export var feet := 225.0

@export_group("적")
@export var hp := 100.0
@export var damage := 30.0
## 공격 종류 -> 나올 비중. 종류는 enemy.gd의 MOVES
@export var moves := {"hit": 1}
## 예고 중에 끊으려면 더 맞혀야 하는 어퍼컷 수. 강타는 두 번으로 친다
@export var armor := 0
## 공격 사이 쉬는 시간 (초, 최소~최대)
@export var attack_delay := Vector2(1.4, 2.45)
## 공격 예고부터 주먹이 닿기까지 (초)
@export var windup := 0.85
## 몸을 비켜 피하기 전까지의 시간. x가 0이면 피하지 않는다
@export var evade_delay := Vector2(3.0, 6.0)
@export var evade_sec := 0.38
@export var boss := false


func portrait() -> Texture2D:
	return load("%s/%s_idle_01.png" % [sprites, sprites.get_file()])
