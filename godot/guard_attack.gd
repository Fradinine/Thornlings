extends RefCounted

enum Kind { NONE, GRAB, STOMP }

const GRAB_REACH := 0.64
const STOMP_REACH := 0.80
const GRAB_RADIUS := 0.24
const STOMP_RADIUS := 0.31
const DAZE_DURATION := 0.95

var kind := Kind.NONE
var target := Vector3.ZERO
var time := 0.0


func start(move: Kind, point: Vector3) -> void:
	kind = move
	target = point
	time = 0.0


func clear() -> void:
	kind = Kind.NONE
	time = 0.0


func windup() -> float:
	return 0.78 if kind == Kind.GRAB else 0.88


func duration() -> float:
	return windup() + (0.53 if kind == Kind.GRAB else 0.57)


func radius() -> float:
	return GRAB_RADIUS if kind == Kind.GRAB else STOMP_RADIUS


func animation() -> StringName:
	return &"grab" if kind == Kind.GRAB else &"stomp"


func frame() -> int:
	var contact := 5 if kind == Kind.GRAB else 4
	if time < windup():
		return mini(contact - 1, floori(time / windup() * contact))
	var progress := (time - windup()) / (duration() - windup())
	return mini(7, contact + floori(progress * (8 - contact)))


func advance(delta: float) -> bool:
	var before := time
	time += delta
	return before < windup() and time >= windup()
