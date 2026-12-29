extends RefCounted
## 게임 밸런스 상수. 수치를 바꾸려면 이 파일과 fight/stages/*.tres만 고치면 된다.

# --- 플레이어 ---
const MAX_HP := 200.0
const MAX_STAMINA := 100.0
const STAMINA_REGEN := 10.0

# --- 능력치 (단계마다 스웨트가 더 든다) ---
const UPGRADE_PRICES: Array[int] = [20, 40, 70, 110, 160]
const UPGRADE_HP := 20.0
const UPGRADE_STAMINA := 20.0
const UPGRADE_REGEN := 2.0

# --- 스웨트 (재화) ---
const SWEAT_PER_KCAL := 1.0        ## 져도 움직인 만큼은 받는다
const SWEAT_WIN := 10              ## 난이도의 sweat를 곱한다
const SWEAT_NEW_STAR := 5
const SWEAT_DAILY := 15

# --- 공격 ---
const PUNCH_DAMAGE := 3.0
const UPPER_DAMAGE := 6.0
const PUNCH_STAMINA := 5.0
const UPPER_STAMINA := 10.0
const TIRED_DAMAGE_MUL := 0.4      ## 기력이 모자라도 주먹은 나가지만 약하다
const COUNTER_DAMAGE_MUL := 2.0    ## 적이 비틀거리거나 공격을 준비할 때 어퍼컷
const COMBO_STEP := 10
const COMBO_BONUS := 0.08          ## 10콤보마다 +8%
const COMBO_KEEP_SEC := 4.0

## 주먹의 세기: 이 사람의 평소 속도에 견준 값. 웹캠으로 재는 속도는 흔들리므로 세 단계로만 나눈다
const WEAK_BELOW := 0.72
const STRONG_ABOVE := 1.3
const WEAK_DAMAGE_MUL := 0.8
const STRONG_DAMAGE_MUL := 1.4

# --- 방어 ---
const GUARD_REDUCTION := 0.8
const GUARD_STAMINA := 20.0        ## 막았을 때 돌려받는 기력
const HEAVY_GUARD_REDUCTION_MUL := 0.6   ## 강한 공격은 가드로 절반쯤만 막힌다
const PERFECT_GUARD_SEC := 0.45    ## 공격이 닿기 직전 이 시간 안에 올린 가드는 피해 0
const SQUAT_STAMINA := 5.0
const SQUAT_DODGE_SEC := 0.6
const SQUAT_HEAL := 0.1
const SQUAT_HEAL_EVERY_SEC := 4.0

# --- 적 ---
const STAGGER_SEC := 1.0
const DIFFICULTY := {
	"easy": {"label": "순한맛", "hp": 0.75, "damage": 0.5, "delay": 1.25, "sweat": 0.5},
	"normal": {"label": "보통맛", "hp": 1.0, "damage": 1.0, "delay": 1.0, "sweat": 1.0},
	"hard": {"label": "매운맛", "hp": 1.6, "damage": 1.6, "delay": 0.9, "sweat": 2.0},
}

# --- 칼로리 추정 ---
const KCAL := {"punch_l": 0.42, "punch_r": 0.42, "upper_l": 0.55, "upper_r": 0.55, "squat": 0.30, "guard": 0.0}
const KCAL_GUARD_PER_SEC := 0.06
