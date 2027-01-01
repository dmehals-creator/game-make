extends Node3D
## 영웅: 이동, 약공격 4연타, 강공격 파생 5가지, 회피(무적), 막기·받아치기, 대기술, 맞음, 명령.
## 몸은 doll.gd(조각 이음 인형). 자세는 열쇠 자세를 섞어 만든다 — 검(한신)은 아래 ACTIONS, 다른 영웅은 heroes.gd.

const Doll = preload("res://src/hero/doll.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const Arms = preload("res://src/render/arms.gd")

signal died

var hold_t := 0.0                  # 타격 멈춤(battle.gd의 stop)
var battle = null
var id := "hanxin"
var info := {}                 # heroes.gd의 표
var moves := {}                # 이 영웅의 몸짓
var doll: Node3D
var hp := 320.0
var max_hp := 320.0
var momentum := 0.0
var yaw := PI
var vel := Vector2.ZERO
var speed_k := 1.0             # 보물 「먹빛 말」
## 타고난 것(gift.gd — 우희의 검무)이 바꾸는 것: 몸짓의 빠르기 · 닿는 거리 · 걸음의 곱
var tempo := 1.0
var reach_k := 1.0
var gait := 1.0
var state := "idle"
var act := {}
var act_t := 0.0
var combo := 0
var combo_window := 0.0
var buffer := ""
var buffer_t := 0.0
var guard_t := 0.0
var inv_t := 0.0
var hit_t := 0.0
var hit_glow := 1.0            # 맞아서 번쩍이는 세기: 버텨 낸 잔 칼질에는 살짝만
var lock = null
var spin := 0.0
var run_phase := 0.0
var cam_yaw := 0.0
var kills := 0
var hits_landed := 0
var parries := 0
var damage_taken := 0.0
var control := true
## 봇 시험용: 비어 있지 않으면 입력 대신 이것을 쓴다 {"move": Vector2, "press": ["light", ...], "hold": ["guard"]}
var bot = null

const SPEED := 6.6

## 에워싸여도 맞기만 하지 않게(12/25 운영자: "적에게 둘러싸이니 계속 맞기만 하고 반격이 쉽지 않음").
## 병사의 잔 칼질은 버팀(poise)을 깎을 뿐 몸을 굳히지 않는다. 버팀이 다하면 한 번 휘청이고, 그 뒤 얼마 동안은 다시 휘청이지 않는다.
## 맞을수록, 에워싸일수록 투지(grit)가 차고, 다 차면 강공격 한 번으로 둘레를 떨쳐 낸다(burst) — 휘청이는 중에도 된다.
const POISE := 4.0             # 잔 칼질을 몇 번까지 버티나
const GRAZE := 0.2             # 잔 칼질이 이어서 아프게 닿는 가장 짧은 사이(초)
const STURDY := 1.6            # 휘청인 뒤 다시 휘청이지 않는 시간
const FURY_SEC := 3.6          # 떨쳐 낸 뒤 되받아치는 기세가 이어지는 시간
const RIPOSTE_CD := 1.3        # 병사의 칼을 되받아친 뒤 다음 되받아치기까지
const RING := 3.6              # 이 안의 적을 둘레로 센다
var poise := POISE
var poise_cd := 0.0
var sturdy_t := 0.0
var graze_t := 0.0
var grit := 1.0
var fury_t := 0.0
var hurt_ago := 99.0
var parry_cd := 0.0
var crowded := 0
var _crowd_cd := 0.0
var bursts := 0

# 자세(라디안). 오른팔(-X)이 칼 팔.
const GUARD := {
	"hips": Vector3(0.0, -0.3, 0.0), "hips_y": -0.06, "torso": Vector3(0.06, 0.18, 0.0), "head": Vector3(0.0, 0.12, 0.0),
	"arm_r": Vector3(-0.6, 0.25, -0.2), "elbow_r": Vector3(-0.55, 0.0, 0.0), "wrist_r": Vector3(0.25, 0.0, 0.0),
	"arm_l": Vector3(-0.25, 0.0, 0.35), "elbow_l": Vector3(-0.7, 0.0, 0.0),
	"leg_r": Vector3(-0.3, 0.0, -0.08), "knee_r": Vector3(0.35, 0.0, 0.0),
	"leg_l": Vector3(0.28, 0.0, 0.1), "knee_l": Vector3(0.3, 0.0, 0.0),
}

const ACTIONS := {
	# hits: [시각(0~1), 모양, 거리, 반각(도), 피해, 밀기, 띄우기]
	"l1": {"dur": 0.34, "lunge": 1.4, "cancel": 0.55, "hits": [[0.36, "arc", 2.7, 75.0, 2.6, 3.0, 0.0]], "keys": [
		[0.0, {"torso": Vector3(0.0, -0.7, 0.0), "arm_r": Vector3(-1.25, -1.0, -0.3), "elbow_r": Vector3(-0.3, 0, 0), "wrist_r": Vector3(1.3, 0, 0), "hips": Vector3(0, -0.3, 0), "leg_r": Vector3(-0.3, 0, -0.08), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.25, 0, 0.1), "knee_l": Vector3(0.3, 0, 0), "hips_y": -0.06}],
		[0.36, {"torso": Vector3(0.12, 0.55, 0.0), "arm_r": Vector3(-1.45, 0.6, 0.0), "wrist_r": Vector3(1.4, 0, 0), "hips": Vector3(0, 0.2, 0), "leg_r": Vector3(-0.55, 0, 0), "knee_r": Vector3(0.2, 0, 0), "leg_l": Vector3(0.4, 0, 0.05), "knee_l": Vector3(0.55, 0, 0), "hips_y": -0.13}],
		[0.65, {"torso": Vector3(0.12, 0.9, 0.0), "arm_r": Vector3(-1.25, 1.2, 0.2), "wrist_r": Vector3(1.2, 0, 0), "hips": Vector3(0, 0.3, 0), "leg_r": Vector3(-0.5, 0, 0), "knee_r": Vector3(0.2, 0, 0), "leg_l": Vector3(0.4, 0, 0.05), "knee_l": Vector3(0.5, 0, 0), "hips_y": -0.12}],
		[1.0, GUARD]]},
	"l2": {"dur": 0.34, "lunge": 1.4, "cancel": 0.55, "hits": [[0.36, "arc", 2.7, 75.0, 2.6, 3.0, 0.0]], "keys": [
		[0.0, {"torso": Vector3(0.1, 0.9, 0.0), "arm_r": Vector3(-1.25, 1.15, 0.15), "wrist_r": Vector3(1.25, 0, 0), "hips": Vector3(0, 0.3, 0), "hips_y": -0.1, "leg_r": Vector3(-0.45, 0, 0), "leg_l": Vector3(0.35, 0, 0.05), "knee_l": Vector3(0.45, 0, 0)}],
		[0.36, {"torso": Vector3(0.12, -0.45, 0.0), "arm_r": Vector3(-1.45, -0.7, -0.1), "wrist_r": Vector3(1.4, 0, 0), "hips": Vector3(0, -0.2, 0), "hips_y": -0.14, "leg_r": Vector3(0.35, 0, -0.05), "knee_r": Vector3(0.5, 0, 0), "leg_l": Vector3(-0.5, 0, 0), "knee_l": Vector3(0.2, 0, 0)}],
		[0.65, {"torso": Vector3(0.1, -0.85, 0.0), "arm_r": Vector3(-1.2, -1.25, -0.3), "wrist_r": Vector3(1.2, 0, 0), "hips": Vector3(0, -0.35, 0), "hips_y": -0.12, "leg_r": Vector3(0.3, 0, -0.05), "knee_r": Vector3(0.45, 0, 0), "leg_l": Vector3(-0.45, 0, 0), "knee_l": Vector3(0.2, 0, 0)}],
		[1.0, GUARD]]},
	"l3": {"dur": 0.4, "lunge": 1.8, "cancel": 0.6, "hits": [[0.4, "arc", 2.9, 45.0, 3.2, 3.5, 0.0]], "keys": [
		[0.0, {"torso": Vector3(-0.25, 0.1, 0.0), "arm_r": Vector3(-2.7, 0.15, -0.3), "elbow_r": Vector3(-0.5, 0, 0), "wrist_r": Vector3(-0.5, 0, 0), "arm_l": Vector3(-1.0, 0, 0.3), "hips_y": 0.02, "leg_r": Vector3(-0.2, 0, 0), "leg_l": Vector3(0.2, 0, 0)}],
		[0.4, {"torso": Vector3(0.45, 0.05, 0.0), "arm_r": Vector3(-1.15, 0.1, 0.0), "elbow_r": Vector3(-0.1, 0, 0), "wrist_r": Vector3(0.85, 0, 0), "arm_l": Vector3(0.3, 0, 0.4), "hips_y": -0.2, "leg_r": Vector3(-0.7, 0, 0), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.45, 0, 0), "knee_l": Vector3(0.7, 0, 0)}],
		[0.7, {"torso": Vector3(0.5, 0.05, 0.0), "arm_r": Vector3(-0.6, 0.15, 0.0), "wrist_r": Vector3(0.75, 0, 0), "hips_y": -0.2, "leg_r": Vector3(-0.7, 0, 0), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.45, 0, 0), "knee_l": Vector3(0.7, 0, 0)}],
		[1.0, GUARD]]},
	"l4": {"dur": 0.5, "lunge": 1.0, "cancel": 0.75, "spin": 1.0, "hits": [[0.45, "ring", 3.1, 180.0, 3.4, 5.0, 0.0]], "keys": [
		[0.0, {"torso": Vector3(0.1, -0.5, 0.0), "arm_r": Vector3(-1.5, -0.4, -0.5), "wrist_r": Vector3(1.45, 0, 0), "hips_y": -0.15, "leg_r": Vector3(-0.4, 0, -0.2), "leg_l": Vector3(0.3, 0, 0.2), "knee_l": Vector3(0.4, 0, 0)}],
		[0.5, {"torso": Vector3(0.15, 0.2, 0.0), "arm_r": Vector3(-1.55, -0.2, -0.6), "wrist_r": Vector3(1.5, 0, 0), "hips_y": -0.2, "leg_r": Vector3(-0.4, 0, -0.25), "leg_l": Vector3(0.35, 0, 0.25), "knee_l": Vector3(0.5, 0, 0)}],
		[1.0, GUARD]]},
	"h0": {"dur": 0.52, "lunge": 0.8, "cancel": 0.7, "heavy": true, "hits": [[0.4, "arc", 3.0, 55.0, 1.5, 9.0, 0.0]], "keys": [
		[0.0, {"torso": Vector3(-0.2, -0.3, 0), "leg_l": Vector3(0.4, 0, 0), "knee_l": Vector3(1.2, 0, 0), "arm_r": Vector3(0.3, 0, -0.3), "hips_y": 0.0}],
		[0.4, {"torso": Vector3(-0.25, 0.1, 0), "leg_l": Vector3(-1.45, 0, 0.05), "knee_l": Vector3(0.1, 0, 0), "arm_l": Vector3(-1.4, 0.2, 0.2), "elbow_l": Vector3(0, 0, 0), "arm_r": Vector3(0.4, 0, -0.4), "wrist_r": Vector3(0.6, 0, 0), "hips_y": 0.02}],
		[0.65, {"torso": Vector3(-0.15, 0.1, 0), "leg_l": Vector3(-0.9, 0, 0.05), "knee_l": Vector3(0.6, 0, 0), "arm_l": Vector3(-1.2, 0.2, 0.2), "arm_r": Vector3(0.3, 0, -0.4)}],
		[1.0, GUARD]]},
	"h1": {"dur": 0.6, "lunge": 5.5, "lunge_from": 0.2, "lunge_to": 0.48, "cancel": 0.75, "heavy": true, "hits": [[0.42, "line", 3.4, 0.9, 5.0, 6.0, 0.0]], "keys": [
		[0.0, {"torso": Vector3(0.0, -0.5, 0), "arm_r": Vector3(-0.5, 0, -0.2), "elbow_r": Vector3(-1.7, 0, 0), "wrist_r": Vector3(0.2, 0, 0), "hips_y": -0.12, "leg_r": Vector3(0.3, 0, 0), "leg_l": Vector3(-0.2, 0, 0), "knee_r": Vector3(0.5, 0, 0)}],
		[0.25, {"torso": Vector3(0.1, -0.6, 0), "arm_r": Vector3(-0.4, 0, -0.2), "elbow_r": Vector3(-1.9, 0, 0), "wrist_r": Vector3(0.1, 0, 0), "hips_y": -0.25, "leg_r": Vector3(0.4, 0, 0), "knee_r": Vector3(0.8, 0, 0), "leg_l": Vector3(-0.4, 0, 0), "knee_l": Vector3(0.6, 0, 0)}],
		[0.45, {"torso": Vector3(0.35, 0.25, 0), "arm_r": Vector3(-1.55, 0.1, 0), "elbow_r": Vector3(0, 0, 0), "wrist_r": Vector3(1.5, 0, 0), "arm_l": Vector3(0.6, 0, 0.3), "hips_y": -0.25, "leg_r": Vector3(-0.9, 0, 0), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.6, 0, 0), "knee_l": Vector3(0.4, 0, 0)}],
		[0.75, {"torso": Vector3(0.3, 0.25, 0), "arm_r": Vector3(-1.5, 0.1, 0), "wrist_r": Vector3(1.45, 0, 0), "hips_y": -0.22, "leg_r": Vector3(-0.8, 0, 0), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.55, 0, 0), "knee_l": Vector3(0.4, 0, 0)}],
		[1.0, GUARD]]},
	"h2": {"dur": 0.7, "lunge": 1.0, "cancel": 0.85, "spin": 2.0, "heavy": true, "hits": [[0.3, "ring", 3.9, 180.0, 4.0, 7.0, 0.0], [0.62, "ring", 3.9, 180.0, 4.0, 8.0, 3.0]], "keys": [
		[0.0, {"torso": Vector3(0.1, -0.6, 0), "arm_r": Vector3(-1.55, -0.3, -0.7), "wrist_r": Vector3(1.5, 0, 0), "arm_l": Vector3(-1.3, 0, 0.9), "hips_y": -0.2, "leg_r": Vector3(-0.3, 0, -0.3), "leg_l": Vector3(0.3, 0, 0.3), "knee_l": Vector3(0.5, 0, 0), "knee_r": Vector3(0.5, 0, 0)}],
		[0.8, {"torso": Vector3(0.15, 0.2, 0), "arm_r": Vector3(-1.55, -0.2, -0.8), "wrist_r": Vector3(1.5, 0, 0), "arm_l": Vector3(-1.2, 0, 0.9), "hips_y": -0.22, "leg_r": Vector3(-0.3, 0, -0.3), "leg_l": Vector3(0.3, 0, 0.3), "knee_l": Vector3(0.5, 0, 0), "knee_r": Vector3(0.5, 0, 0)}],
		[1.0, GUARD]]},
	"h3": {"dur": 0.85, "lunge": 3.5, "lunge_from": 0.05, "lunge_to": 0.45, "cancel": 0.9, "heavy": true, "hits": [[0.48, "ring", 4.5, 180.0, 6.0, 7.0, 7.0]], "keys": [
		[0.0, {"torso": Vector3(0.2, 0, 0), "hips_y": -0.25, "arm_r": Vector3(-0.3, 0, -0.3), "knee_r": Vector3(0.8, 0, 0), "knee_l": Vector3(0.8, 0, 0), "leg_r": Vector3(-0.5, 0, 0), "leg_l": Vector3(-0.5, 0, 0)}],
		[0.3, {"torso": Vector3(-0.3, 0, 0), "hips_y": 1.3, "arm_r": Vector3(-2.9, 0, -0.2), "elbow_r": Vector3(-0.4, 0, 0), "wrist_r": Vector3(-0.4, 0, 0), "arm_l": Vector3(-2.6, 0, 0.3), "leg_r": Vector3(-0.9, 0, 0), "knee_r": Vector3(1.6, 0, 0), "leg_l": Vector3(-0.6, 0, 0), "knee_l": Vector3(1.4, 0, 0)}],
		[0.48, {"torso": Vector3(0.7, 0, 0), "hips_y": -0.35, "arm_r": Vector3(-0.55, 0, 0), "wrist_r": Vector3(0.4, 0, 0), "arm_l": Vector3(0.2, 0, 0.6), "leg_r": Vector3(-0.8, 0, 0), "knee_r": Vector3(0.6, 0, 0), "leg_l": Vector3(0.6, 0, 0), "knee_l": Vector3(1.2, 0, 0)}],
		[0.8, {"torso": Vector3(0.65, 0, 0), "hips_y": -0.32, "arm_r": Vector3(-0.55, 0, 0), "wrist_r": Vector3(0.4, 0, 0), "leg_r": Vector3(-0.8, 0, 0), "knee_r": Vector3(0.6, 0, 0), "leg_l": Vector3(0.6, 0, 0), "knee_l": Vector3(1.2, 0, 0)}],
		[1.0, GUARD]]},
	"h4": {"dur": 1.0, "lunge": 7.5, "lunge_from": 0.28, "lunge_to": 0.4, "cancel": 0.95, "heavy": true, "slowmo": true, "hits": [[0.72, "line", 7.8, 1.3, 9.0, 4.0, 2.5]], "keys": [
		[0.0, {"torso": Vector3(0.4, -0.7, 0), "arm_r": Vector3(0.25, -0.5, -0.45), "wrist_r": Vector3(0.6, 0, 0), "arm_l": Vector3(-0.6, 0, 0.3), "hips_y": -0.28, "leg_r": Vector3(-0.6, 0, -0.1), "knee_r": Vector3(0.6, 0, 0), "leg_l": Vector3(0.5, 0, 0.1), "knee_l": Vector3(0.9, 0, 0)}],
		[0.28, {"torso": Vector3(0.45, -0.75, 0), "arm_r": Vector3(0.3, -0.5, -0.45), "wrist_r": Vector3(0.6, 0, 0), "hips_y": -0.3, "leg_r": Vector3(-0.6, 0, -0.1), "knee_r": Vector3(0.6, 0, 0), "leg_l": Vector3(0.5, 0, 0.1), "knee_l": Vector3(0.9, 0, 0)}],
		[0.4, {"torso": Vector3(0.3, 0.7, 0), "arm_r": Vector3(-1.4, 1.0, 0.0), "wrist_r": Vector3(1.4, 0, 0), "arm_l": Vector3(0.4, 0, 0.6), "hips_y": -0.32, "leg_r": Vector3(-0.9, 0, 0), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.7, 0, 0), "knee_l": Vector3(0.6, 0, 0)}],
		[0.85, {"torso": Vector3(0.3, 0.7, 0), "arm_r": Vector3(-1.4, 1.0, 0.0), "wrist_r": Vector3(1.4, 0, 0), "arm_l": Vector3(0.4, 0, 0.6), "hips_y": -0.32, "leg_r": Vector3(-0.9, 0, 0), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.7, 0, 0), "knee_l": Vector3(0.6, 0, 0)}],
		[1.0, GUARD]]},
	"ult": {"dur": 1.3, "lunge": 0.0, "cancel": 1.0, "heavy": true, "hits": [[0.55, "ring", 10.0, 180.0, 40.0, 14.0, 9.0]], "keys": [
		[0.0, GUARD],
		[0.35, {"torso": Vector3(-0.35, 0, 0), "hips_y": 0.35, "arm_r": Vector3(-3.0, 0, -0.15), "elbow_r": Vector3(-0.2, 0, 0), "wrist_r": Vector3(-0.2, 0, 0), "arm_l": Vector3(-2.8, 0, 0.2), "leg_r": Vector3(-0.2, 0, -0.2), "leg_l": Vector3(0.2, 0, 0.2)}],
		[0.55, {"torso": Vector3(0.8, 0, 0), "hips_y": -0.45, "arm_r": Vector3(-0.4, 0, 0), "wrist_r": Vector3(0.5, 0, 0), "arm_l": Vector3(0.0, 0, 0.7), "leg_r": Vector3(-0.9, 0, -0.2), "knee_r": Vector3(0.7, 0, 0), "leg_l": Vector3(0.6, 0, 0.2), "knee_l": Vector3(1.3, 0, 0)}],
		[0.9, {"torso": Vector3(0.75, 0, 0), "hips_y": -0.42, "arm_r": Vector3(-0.4, 0, 0), "wrist_r": Vector3(0.5, 0, 0), "leg_r": Vector3(-0.9, 0, -0.2), "knee_r": Vector3(0.7, 0, 0), "leg_l": Vector3(0.6, 0, 0.2), "knee_l": Vector3(1.3, 0, 0)}],
		[1.0, GUARD]]},
	"dodge": {"dur": 0.38, "lunge": 4.6, "lunge_from": 0.0, "lunge_to": 0.7, "cancel": 0.7, "dodge": true, "hits": [], "keys": [
		[0.0, {"torso": Vector3(0.6, 0, 0), "hips_y": -0.35, "arm_r": Vector3(0.6, 0, -0.4), "wrist_r": Vector3(0.6, 0, 0), "arm_l": Vector3(0.6, 0, 0.4), "leg_r": Vector3(-0.9, 0, 0), "knee_r": Vector3(1.0, 0, 0), "leg_l": Vector3(0.5, 0, 0), "knee_l": Vector3(1.2, 0, 0)}],
		[0.6, {"torso": Vector3(0.5, 0, 0), "hips_y": -0.3, "arm_r": Vector3(0.6, 0, -0.4), "wrist_r": Vector3(0.6, 0, 0), "arm_l": Vector3(0.6, 0, 0.4), "leg_r": Vector3(0.5, 0, 0), "knee_r": Vector3(1.1, 0, 0), "leg_l": Vector3(-0.8, 0, 0), "knee_l": Vector3(0.9, 0, 0)}],
		[1.0, GUARD]]},
	"hit": {"dur": 0.32, "lunge": -1.2, "cancel": 1.0, "hits": [], "keys": [
		[0.0, {"torso": Vector3(-0.45, 0.2, 0.15), "head": Vector3(-0.4, 0, 0), "arm_r": Vector3(0.4, 0, -0.6), "arm_l": Vector3(0.3, 0, 0.7), "hips_y": -0.08, "leg_r": Vector3(0.3, 0, 0), "leg_l": Vector3(-0.2, 0, 0)}],
		[1.0, GUARD]]},
	"order": {"dur": 0.7, "lunge": 0.0, "cancel": 0.5, "hits": [], "keys": [
		[0.0, GUARD],
		[0.3, {"torso": Vector3(-0.1, 0.1, 0), "arm_r": Vector3(-2.3, 0.1, -0.25), "elbow_r": Vector3(-0.1, 0, 0), "wrist_r": Vector3(0.7, 0, 0), "arm_l": Vector3(0.1, 0, 0.4), "leg_r": Vector3(-0.3, 0, -0.1), "leg_l": Vector3(0.3, 0, 0.1), "knee_l": Vector3(0.3, 0, 0)}],
		[0.8, {"torso": Vector3(-0.1, 0.1, 0), "arm_r": Vector3(-2.3, 0.1, -0.25), "elbow_r": Vector3(-0.1, 0, 0), "wrist_r": Vector3(0.7, 0, 0), "arm_l": Vector3(0.1, 0, 0.4), "leg_r": Vector3(-0.3, 0, -0.1), "leg_l": Vector3(0.3, 0, 0.1), "knee_l": Vector3(0.3, 0, 0)}],
		[1.0, GUARD]]},
}

const GUARD_POSE := {
	"hips": Vector3(0.0, -0.4, 0.0), "hips_y": -0.12, "torso": Vector3(0.05, 0.45, 0.0),
	"arm_r": Vector3(-1.05, 0.75, 0.0), "elbow_r": Vector3(-1.1, 0.0, 0.0), "wrist_r": Vector3(1.35, 0.0, 0.0),
	"arm_l": Vector3(-0.9, 0.3, 0.2), "elbow_l": Vector3(-1.3, 0.0, 0.0),
	"leg_r": Vector3(-0.35, 0.0, -0.1), "knee_r": Vector3(0.45, 0.0, 0.0),
	"leg_l": Vector3(0.35, 0.0, 0.12), "knee_l": Vector3(0.45, 0.0, 0.0),
}


func _ready() -> void:
	info = Heroes.info(id).duplicate()
	# 받은 보물이 무기면 그것을 쥔다. 몸짓을 따로 지은 네 영웅은 들판에서 제 무기의 길이를 지킨다(일기토에서는 받은 것을 그대로 — duel.gd)
	var arm: Dictionary = Arms.field(id, Array(battle.cfg.get("relics", {}).get("hero", [])) if battle != null and "cfg" in battle else [], Heroes.TABLE.has(id))
	info["weapon"] = arm.kind
	# 검을 쓰는 영웅은 아래 표를 바탕으로 저마다의 몸짓만 바꾼다
	moves = ACTIONS.duplicate()
	moves.merge(Heroes.moves(id, arm.kind), true)
	if not moves.has("burst"):
		moves["burst"] = _burst_of(moves["h2"])
	max_hp = float(info.hp)
	hp = max_hp
	doll = Doll.new()
	add_child(doll)
	var look := Heroes.look(id)
	look["weapon"] = arm.kind
	look["arts"] = arm.art
	doll.build(look)
	doll.scale = Vector3.ONE * float(info.scale)
	doll.apply(_stand(), 0.0, 0.0)


## 떨쳐 내기: 그 영웅의 휘돌아 베기를 빠르게 한 바퀴, 둘레를 통째로 밀어낸다
static func _burst_of(h2: Dictionary) -> Dictionary:
	var a := h2.duplicate()
	a["dur"] = 0.62
	a["lunge"] = 0.0
	a["cancel"] = 0.86
	a["spin"] = 1.0
	a["heavy"] = true
	a["hits"] = [[0.3, "ring", 4.3, 180.0, 3.4, 11.0, 5.0]]
	a.erase("quake")
	a.erase("throw")
	return a


## 지금 강공격을 누르면 떨쳐 내기가 나오는가: 투지가 찼고, 방금까지 맞았고, 적이 둘레에 있다
func can_burst() -> bool:
	return grit >= 1.0 and state != "dead" and hurt_ago < 2.6 and crowded >= 4 and not String(act.get("name", "")) in ["burst", "ult"]


## 선 자세 · 막는 자세 · 달리는 자세(무기마다 다르다)
func _stand() -> Dictionary:
	return Heroes.twin_guard() if info.weapon == "twin" else stance(info.weapon).guard


func _block() -> Dictionary:
	return Heroes.twin_block() if info.weapon == "twin" else stance(info.weapon).block


func _run(ph: float, sp: float) -> Dictionary:
	if info.weapon == "twin":
		return Doll.mix_pose(Heroes.twin_guard(), Heroes.twin_run(run_pose(ph, 1.0), sp), clampf(sp * 1.6, 0.0, 1.0))
	if not Arms.long(info.weapon):
		return run_pose(ph, sp)
	var r := run_pose(ph, sp)
	r["torso"] = (r["torso"] as Vector3) + Vector3(0.06, -0.3, 0) * sp
	r.merge(Heroes.ji_run(), true)
	return Doll.mix_pose(Heroes.ji_guard(), r, clampf(sp * 1.6, 0.0, 1.0))


func pos2() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func forward2() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


# ---------- 말(들판 싸움, 12/31) ----------
var horse = null                # mount.gd. 걸어서 싸우는 자리(성 · 장막)면 null
var _dash := Vector2.ZERO       # 박차를 넣은 쪽
const RIDE := 1.55              # 말은 걸을 때의 몇 배로 달리나
const RIDE_REACH := 0.7         # 말의 몸만큼 칼이 더 멀리 닿는다


func saddle_up(coat: float, relics: Array = []) -> void:
	horse = load("res://src/battle/mount.gd").new()          # 서로 부르는 글이라 쓸 때 읽는다
	add_child(horse)
	horse.setup(battle, self, 0, coat, {}, relics)
	horse.settle_on(yaw)


func riding() -> bool:
	return horse != null and horse.rides()


## 말을 탄 만큼 높아진 키(이름표 · 피가 튀는 자리)
func tall() -> float:
	return 0.62 if riding() else 0.0


## 말에서 떨어지는 동안 · 올라타는 동안은 몸을 말이 맡는다(참). 걸어서 싸우는 동안에는 말이 돌아오는지 살핀다
func _horse_tick(delta: float) -> bool:
	if horse.mode == horse.THROWN:
		vel = vel.lerp(Vector2.ZERO, 1.0 - exp(-3.6 * delta))
		_walk_to(pos2() + vel * delta)
		doll.set_flash(hit_glow if hit_t > 0.0 else 0.0)
		hit_t = maxf(0.0, hit_t - delta)
		if horse.tumble(delta):
			state = "idle"
		return true
	horse.keep_up()
	if horse.mode == horse.ON and not battle.may_ride(pos2(), true):
		act = {}
		spin = 0.0
		buffer = ""
		state = "mount"
		horse.hop_off()
	if horse.mode == horse.OFF:
		inv_t = maxf(inv_t, 0.1)
		if horse.climb_down(delta):
			vel = forward2() * 3.0
			state = "idle"
		return true
	if horse.mode == horse.LEAP:
		vel = Vector2.ZERO
		inv_t = maxf(inv_t, 0.12)
		if horse.mount_up(delta):
			state = "idle"
		return true
	if horse.mode in [horse.FOOT, horse.COMING]:
		var o = battle.officer
		var calm: bool = state in ["idle", "move"] and (o == null or o.dead or o.pos2().distance_to(pos2()) > 6.5) and battle.may_ride(pos2(), false)
		if horse.tend(delta, calm, crowded):
			act = {}
			buffer = ""
			state = "mount"
	return false


## 말에서 떨어진다(way = 날아가는 쪽)
func _thrown(way: Vector2) -> void:
	act = {}
	spin = 0.0
	combo = 0
	buffer = ""
	vel = way * 4.4 + vel * 0.25
	poise = POISE
	inv_t = 1.7
	horse.throw_off(way)
	yaw = horse._lie
	state = "thrown"
	battle.on_thrown(self)


## 말 위에서 휘두르는 동안 말이 갈 쪽과 빠르기: 방향을 누르고 있으면 달리며 베고, 아니면 칼이 닿을 만큼만 다가선다
func _ride_want(k: float, wish: Vector2) -> Vector2:
	var top := float(info.speed) * RIDE * speed_k * gait
	if act.get("dodge", false):
		return _dash * top * (1.7 if k < 0.7 else 1.0)
	if wish.length() > 0.1:
		return wish.normalized() * top * (0.8 if act.get("heavy", false) else 0.94)
	if String(act["name"]) in ["ult", "burst", "order", "hit"]:
		return Vector2.ZERO
	var t = battle.auto_target(pos2(), forward2())
	if t != null and pos2().distance_to(t) > 2.2:
		return (t - pos2()).normalized() * 4.4
	return Vector2.ZERO


func _walk_to(p: Vector2) -> void:
	p = battle.clamp_hero(p, pos2())
	global_position = Vector3(p.x, battle.ground_y(p), p.y)


# ---------- 입력 ----------
func _move_input() -> Vector2:
	if bot != null:
		return bot.get("move", Vector2.ZERO)
	if not control:
		return Vector2.ZERO
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return v


func _pressed(a: String) -> bool:
	if bot != null:
		return a in bot.get("press", [])
	return control and Input.is_action_just_pressed(a)


func _held(a: String) -> bool:
	if bot != null:
		return a in bot.get("hold", [])
	return control and Input.is_action_pressed(a)


func _world_dir(mi: Vector2) -> Vector2:
	# 카메라가 보는 쪽이 위(앞)
	var f := Vector2(-sin(cam_yaw), -cos(cam_yaw))
	var r := Vector2(-f.y, f.x)
	return (r * mi.x - f * mi.y)


# ---------- 매 프레임 ----------
func tick(delta: float) -> void:
	if state == "dead":
		if horse != null and horse.mode == horse.THROWN:
			horse.tumble(delta, true)
		return
	inv_t = maxf(0.0, inv_t - delta)
	graze_t = maxf(0.0, graze_t - delta)
	sturdy_t = maxf(0.0, sturdy_t - delta)
	fury_t = maxf(0.0, fury_t - delta)
	parry_cd = maxf(0.0, parry_cd - delta)
	poise_cd = maxf(0.0, poise_cd - delta)
	hurt_ago += delta
	if poise_cd <= 0.0:
		poise = minf(POISE, poise + delta * 2.5)
	_crowd_cd -= delta
	if _crowd_cd <= 0.0:
		_crowd_cd = 0.12
		crowded = battle.crowd.query(pos2(), RING, 1).size()
	if crowded >= 6 and state != "guard":
		grit = minf(1.0, grit + delta * 0.045)
	if horse != null and _horse_tick(delta):
		return
	var ride := riding()
	combo_window = maxf(0.0, combo_window - delta)
	buffer_t = maxf(0.0, buffer_t - delta)
	if buffer_t <= 0.0:
		buffer = ""
	# 동료의 필살기: Z·X·C, 패드는 LT를 누른 채 X·Y·B
	var calling: bool = battle.allies.size() > 0 and _held("command")
	for k in battle.allies.size():
		if _pressed("ally_%d" % (k + 1)) or (calling and _pressed(["light", "heavy", "guard"][k])):
			battle.call_ally(k)
	for a in ["light", "heavy", "dodge", "ultimate"]:
		if _pressed(a) and not (calling and a in ["light", "heavy"]):
			buffer = a
			buffer_t = 0.22
			if a == "heavy" and can_burst():
				buffer = "burst"
	if bot != null and _pressed("burst") and can_burst():
		buffer = "burst"
		buffer_t = 0.22
	if _pressed("cmd_charge"):
		battle.command("charge")
	if _pressed("cmd_hold"):
		battle.command("hold")
	if _pressed("cmd_volley"):
		battle.command("volley")
	if _pressed("interact"):
		battle.interact()
	if _pressed("chance") and battle.war != null and not battle.war.take_chance():
		battle.pour()          # 지키는 성벽 위: 틈이 없으면 돌과 끓는 물
	var mi := _move_input()
	var wish := _world_dir(mi) if mi.length() > 0.15 else Vector2.ZERO
	# 공격 끝자락(끊기 가능 구간)에서는 바로 막기로 넘어갈 수 있다
	var guard_on := _held("guard") and not calling
	if guard_on and state == "action" and act_t / float(act["dur"]) >= float(act.get("cancel", 0.7)) and act.get("name", "") != "hit":
		state = "idle"
		act = {}
		spin = 0.0
	var guarding := guard_on and state in ["idle", "move", "guard"]
	if guarding:
		if state != "guard":
			guard_t = 0.0
		state = "guard"
		guard_t += delta
	elif state == "guard":
		state = "idle"
	match state:
		"idle", "move":
			if buffer != "" and _start_from_buffer(wish):
				pass
			elif ride:
				# 말: 고삐를 쥔 쪽으로 돌며 달린다. 놓으면 몇 걸음 만에 선다
				vel = horse.steer(wish.normalized() * float(info.speed) * RIDE * speed_k * gait * minf(1.0, mi.length()), delta)
				state = "move" if vel.length() > 0.4 else "idle"
				yaw = lerp_angle(yaw, horse.yaw, 1.0 - exp(-9.0 * delta))
			elif wish.length() > 0.0:
				state = "move"
				var target := wish.normalized() * float(info.speed) * speed_k * gait * minf(1.0, mi.length())
				vel = vel.lerp(target, 1.0 - exp(-14.0 * delta))
				yaw = lerp_angle(yaw, atan2(wish.x, wish.y), 1.0 - exp(-14.0 * delta))
			else:
				state = "idle"
				vel = vel.lerp(Vector2.ZERO, 1.0 - exp(-12.0 * delta))
		"guard":
			vel = horse.steer(wish.normalized() * 3.0, delta) if ride else vel.lerp(wish.normalized() * 1.6 if wish.length() > 0.0 else Vector2.ZERO, 1.0 - exp(-10.0 * delta))
			# 막는 동안에는 가장 가까운 위협(부장)을 향한다
			var threat = battle.officer if battle.officer != null and not battle.officer.dead and battle.officer.pos2().distance_to(pos2()) < 7.0 else null
			if threat != null:
				var to: Vector2 = threat.pos2() - pos2()
				yaw = lerp_angle(yaw, atan2(to.x, to.y), 1.0 - exp(-18.0 * delta))
		"action":
			_run_action(delta, wish)
	var was := pos2()
	_walk_to(was + vel * delta)
	if ride and vel.length() > 2.0 and pos2().distance_to(was) < vel.length() * delta * 0.45:
		horse.v *= 0.6          # 울타리나 집에 막혔다
	_animate(delta)


func _start_from_buffer(wish: Vector2) -> bool:
	var b := buffer
	if b == "light":
		var n := combo + 1 if combo_window > 0.0 and combo < 4 else 1
		combo = n
		_start("l%d" % n, wish)
	elif b == "heavy":
		var n := combo if combo_window > 0.0 else 0
		combo = 0
		_start("h%d" % n, wish)
	elif b == "dodge":
		combo = 0
		_start("dodge", wish)
	elif b == "burst":
		combo = 0
		grit = 0.0
		bursts += 1
		poise = POISE
		_start("burst", wish)
		inv_t = 0.85
		fury_t = FURY_SEC
		battle.on_burst(self)
	elif b == "ultimate":
		if momentum >= 100.0:
			momentum = 0.0
			combo = 0
			_start("ult", wish)
			battle.on_ultimate(self)
		else:
			buffer = ""
			return false
	buffer = ""
	return true


func _start(name: String, wish: Vector2) -> void:
	var a: Dictionary = moves[name]
	act = a.duplicate()            # 열쇠 자세는 그대로 함께 쓴다(고치지 않는다)
	act["name"] = name
	act["done"] = []
	act_t = 0.0
	state = "action"
	spin = 0.0
	# 방향: 입력이 있으면 그쪽, 없으면 고정한 적이나 가까운 적 쪽
	var d := wish
	if d.length() < 0.1 and name != "dodge" and name != "hit":
		var t = battle.auto_target(pos2(), forward2())
		if t != null:
			d = t - pos2()
	if name == "hit":
		d = Vector2.ZERO
	if name == "dodge" and d.length() < 0.1:
		d = -forward2()
	if riding():
		# 달리며 벤다: 누른 쪽은 말이 가고, 칼은 가까운 적에게로
		var near = battle.auto_target(pos2(), d.normalized() if d.length() > 0.1 else forward2()) if not name in ["dodge", "hit"] else null
		if name == "dodge":
			_dash = d.normalized() if wish.length() > 0.1 else Vector2(sin(horse.yaw), cos(horse.yaw))
			d = _dash
		elif near != null:
			d = near - pos2()
	if d.length() > 0.1:
		yaw = atan2(d.x, d.y)
	if a.get("dodge", false):
		inv_t = 0.28
		Game.sfx("dodge", -4.0)
	elif name != "hit" and name != "order":
		Game.sfx(String(a.get("swing", "swing_heavy" if a.get("heavy", false) else "swing")), -2.0)
	if a.get("slowmo", false):
		# 큰 한 방의 느린 화면도 처음 몇 번만 또렷하게(되풀이되면 끊긴 것처럼 보인다)
		_big += 1
		battle.slowmo(0.35 if _big <= 2 else 0.65, 0.3 if _big <= 2 else 0.16)


## 지금 때리는 것이 이 기술의 마지막 한 방인가
var _big := 0


func last_blow() -> bool:
	return act.is_empty() or act.get("done", []).size() >= act.get("hits", []).size()


func _run_action(delta: float, wish: Vector2) -> void:
	var dur: float = act["dur"]
	act_t += delta * tempo
	var k := act_t / dur
	# 앞으로 미끄러짐
	var lunge: float = act.get("lunge", 0.0)
	var lf: float = act.get("lunge_from", 0.05)
	var lt: float = act.get("lunge_to", 0.45)
	if riding():
		vel = horse.steer(_ride_want(k, wish), delta, act.get("dodge", false) and k < 0.7)
		if (act["done"] as Array).size() < (act["hits"] as Array).size():
			var near = battle.auto_target(pos2(), forward2())          # 지나치는 동안에도 칼끝은 그 적을 좇는다
			if near != null:
				yaw = lerp_angle(yaw, atan2(near.x - pos2().x, near.y - pos2().y), 1.0 - exp(-16.0 * delta))
	elif lunge != 0.0 and k >= lf and k <= lt:
		vel = forward2() * (lunge / ((lt - lf) * dur))
	else:
		vel = vel.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))
	if act.has("spin"):
		spin = float(act["spin"]) * TAU * smoothstep(0.1, 0.8, k)
	# 맞히는 순간
	var hits: Array = act["hits"]
	var done: Array = act["done"]
	for hi in hits.size():
		if hi in done:
			continue
		var h: Array = hits[hi]
		if k >= float(h[0]):
			done.append(hi)
			if act.has("throw"):
				battle.hurl(self, h, act["throw"])
				continue
			var n: int = battle.strike(self, String(h[1]), float(h[2]) * reach_k + (RIDE_REACH if riding() else 0.0), float(h[3]), float(h[4]), float(h[5]), float(h[6]), act.get("heavy", false), String(act["name"]))
			doll.vigor.bump(1.1 if act.get("heavy", false) else 0.55)
			if act.has("quake"):
				battle.quake(pos2() + forward2() * (1.6 if String(h[1]) == "ring" else 2.6), float(act["quake"]))
			if n > 0:
				hits_landed += n
				if battle.war == null:
					momentum = minf(100.0, momentum + n * 0.4 * float(battle.perk_momentum))
	act["done"] = done
	# 다음 입력으로 끊고 이어 가기
	var cancel: float = act.get("cancel", 0.7)
	# 휘청이는 중에도 구르거나 떨쳐 낼 수 있고, 떨쳐 내기는 무엇을 하던 중이든 나온다
	if buffer == "burst" or (buffer == "dodge" and act["name"] == "hit" and act_t > 0.05):
		if _start_from_buffer(wish):
			return
	if k >= cancel and buffer != "":
		var nm: String = act["name"]
		if nm.begins_with("l"):
			combo_window = 0.6
		if _start_from_buffer(wish):
			return
	if k >= 1.0:
		var nm2: String = act["name"]
		if nm2.begins_with("l") and nm2 != "l4":
			combo_window = 0.45
		else:
			combo = 0
		state = "idle"
		act = {}
		spin = 0.0


static var _shielded := {}

## 무기에 맞는 몸짓 묶음. 적장(officer.gd)과 동료(companion.gd)도 이것을 쓴다
static func stance(weapon: String) -> Dictionary:
	if weapon == "shield":
		if _shielded.is_empty():
			_shielded = {"ji": false, "acts": ACTIONS, "guard": GUARD.merged(Heroes.SHIELD_ARM, true), "block": GUARD.merged(Heroes.SHIELD_UP, true)}
		return _shielded
	if Arms.long(weapon):
		return {"ji": true, "acts": Heroes.moves("xiangyu"), "guard": Heroes.ji_guard(), "block": Heroes.ji_block()}
	return {"ji": false, "acts": ACTIONS, "guard": GUARD, "block": GUARD_POSE}


static func run_in(st: Dictionary, k: float, sp: float) -> Dictionary:
	var r := run_pose(k, sp)
	if not st.ji:
		return r
	r.merge(Heroes.ji_run(), true)
	return Doll.mix_pose(st.guard, r, clampf(sp * 1.6, 0.0, 1.0))


## 달리는 자세(ph 0~1 한 걸음, sp 빠르기 비율). 동료 장수도 함께 쓴다.
static func run_pose(k: float, sp: float) -> Dictionary:
	var ph := k * TAU
	var s := sin(ph)
	var run := {
		"hips": Vector3(0.18 * sp, 0, 0), "hips_y": -0.05 - absf(cos(ph)) * 0.08 * sp, "torso": Vector3(0.15 * sp, -s * 0.15 * sp, 0),
		"arm_r": Vector3(0.45, 0.0, -0.3), "elbow_r": Vector3(-0.4, 0, 0), "wrist_r": Vector3(0.7, 0, 0),
		"arm_l": Vector3(s * 0.9, 0, 0.12), "elbow_l": Vector3(-0.6, 0, 0),
		"leg_r": Vector3(-s * 0.95, 0, 0), "knee_r": Vector3(0.15 + maxf(0.0, s) * 1.1, 0, 0),
		"leg_l": Vector3(s * 0.95, 0, 0), "knee_l": Vector3(0.15 + maxf(0.0, -s) * 1.1, 0, 0),
	}
	return Doll.mix_pose(GUARD, run, clampf(sp * 1.5, 0.0, 1.0))


func _animate(delta: float) -> void:
	var pose: Dictionary
	var rate := 22.0
	if riding():
		var up := 0.0
		if state == "action":
			var m: Array = horse.mime(act, String(act["name"]), act_t)
			pose = m[0]
			up = m[1]
			rate = 40.0
		else:
			pose = horse.style.blocks[0] if state == "guard" else horse.style.guard
			rate = 30.0 if state == "guard" else 22.0
		horse.carry(pose, rate, yaw, up, delta)
		_glow(delta)
		return
	if state == "action":
		pose = Doll.act_pose(act, clampf(act_t / float(act["dur"]), 0.0, 1.0), _stand())
		rate = 40.0
	elif state == "guard":
		pose = _block()
		rate = 30.0
	else:
		var sp := vel.length() / float(info.speed)
		run_phase = fmod(run_phase + delta * (1.4 + sp * 1.6), 1.0)
		pose = _run(run_phase, sp)
		if battle.crowd.walls and battle.Battlefield.Bulwark.on_ladder(pos2()) and not battle.Battlefield.Bulwark.on_span(pos2()):
			# 사다리: 두 손으로 가로대를 번갈아 잡고, 무릎을 끌어 올린다
			var s := sin(run_phase * TAU)
			yaw = PI
			pose.merge({"hips": Vector3(0.30, 0, 0), "torso": Vector3(0.10, 0, s * 0.10), "arm_r": Vector3(-2.35 - s * 0.45, 0, -0.12), "elbow_r": Vector3(-0.5 + s * 0.35, 0, 0),
				"arm_l": Vector3(-2.35 + s * 0.45, 0, 0.12), "elbow_l": Vector3(-0.5 - s * 0.35, 0, 0), "leg_r": Vector3(-0.75 + s * 0.6, 0, 0), "knee_r": Vector3(1.0 - s * 0.7, 0, 0),
				"leg_l": Vector3(-0.75 - s * 0.6, 0, 0), "knee_l": Vector3(1.0 + s * 0.7, 0, 0)}, true)
	doll.vigor.at_ease = state == "idle" and crowded == 0 and hurt_ago > 3.0
	doll.apply(pose, rate, delta)
	doll.rotation.y = yaw + spin
	doll.set_cape(clampf(vel.length() / SPEED, 0.0, 1.5))
	_glow(delta)


func _glow(delta: float) -> void:
	doll.set_flash(maxf(0.0, inv_t * 2.0) if state == "action" and act.get("name", "") == "dodge" else (hit_glow if hit_t > 0.0 else 0.0))
	hit_t = maxf(0.0, hit_t - delta)


# ---------- 맞기 ----------
## 돌려줌: "dodge"(피함), "parry"(받아침), "guard"(막음), "hit"(맞아 휘청임), "nick"(맞았지만 버팀), "graze"(방금 맞은 자리라 아프지 않음)
## small = 병사의 잔 칼질. 어느 쪽에서 와도 막을 수 있고, 버팀이 남아 있으면 몸이 굳지 않는다
func take_hit(dmg: float, from: Vector2, small: bool = false) -> String:
	if state == "dead":
		return "dodge"
	if inv_t > 0.0:
		return "dodge"
	if small and graze_t > 0.0:
		return "graze"
	dmg *= Game.damage_taken_mult()
	var to := from - pos2()
	var facing := forward2().dot(to.normalized()) > 0.1
	if state == "guard" and small and not facing:
		yaw = atan2(to.x, to.y)          # 병사의 칼은 돌아서며 막는다
		facing = true
	if state == "guard" and facing:
		if guard_t <= (0.26 if small else 0.18) and (not small or parry_cd <= 0.0):
			parries += 1
			momentum = minf(100.0, momentum + (9.0 if small else 15.0))
			if small:
				parry_cd = RIPOSTE_CD
				inv_t = 0.35
			fury_t = maxf(fury_t, 1.6)
			return "parry"
		hp -= dmg * 0.1
		damage_taken += dmg * 0.1
		vel = -to.normalized() * (1.0 if small else 2.0)
		if small:
			graze_t = GRAZE
			grit = minf(1.0, grit + 0.05)
		return "guard"
	var armor: bool = state == "action" and act.get("heavy", false)
	var m := 0.45 if armor else 1.0
	hp -= dmg * m
	damage_taken += dmg * m
	hit_t = 0.12
	hit_glow = 1.0
	doll.vigor.bump(-0.6 if small else -1.4)
	hurt_ago = 0.0
	grit = minf(1.0, grit + (0.1 if small else 0.2))
	if hp <= 0.0:
		hp = 0.0
		state = "dead"
		emit_signal("died")
		return "hit"
	if riding() and horse.jar(dmg * m * (0.45 if small else 1.0)):
		_thrown(-to.normalized())          # 안장에서 버티다 끝내 떨어진다(잔 칼질도 모이면 끌어내린다)
		return "hit"
	if small:
		graze_t = GRAZE
		if riding():
			hit_glow = 0.28
			return "nick"
		poise -= 1.0
		poise_cd = 1.1
		if armor or fury_t > 0.0 or sturdy_t > 0.0 or poise > 0.0:
			hit_glow = 0.28
			return "nick"
	elif not armor and fury_t > 0.0 and dmg < 20.0:
		hit_glow = 0.28
		return "nick"
	if not armor:
		combo = 0
		yaw = atan2(to.x, to.y)
		_start("hit", Vector2.ZERO)
		inv_t = 0.25
		poise = POISE
		sturdy_t = STURDY
	return "hit"
