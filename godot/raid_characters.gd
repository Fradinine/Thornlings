extends RefCounted

const SCOUT_HEIGHT := 0.11
const GUARD_EYE := 1.58


static func scout(scenery, parent: Node3D) -> Node3D:
	var visual := Node3D.new()
	visual.name = "GoggledScout"
	parent.add_child(visual)
	var moss := Color("#a4b35d")
	var leaf := Color("#657737")
	var leather := Color("#7c502c")
	var hair := Color("#4a3226")
	var bronze := Color("#be833d")
	scenery.orb(visual, Vector3(0, 0.037, 0), Vector3(0.047, 0.051, 0.039), leather)
	scenery.orb(visual, Vector3(0, 0.040, -0.014), Vector3(0.062, 0.065, 0.026), leaf)
	scenery.orb(visual, Vector3(0, 0.079, 0), Vector3(0.062, 0.054, 0.051), moss)
	scenery.orb(visual, Vector3(0, 0.099, -0.006), Vector3(0.064, 0.023, 0.049), hair)
	for side in [-1.0, 1.0]:
		scenery.orb(visual, Vector3(side * 0.031, 0.085, -0.009), Vector3(0.022, 0.009, 0.012), moss).rotation.z = side * 0.34
		scenery.orb(visual, Vector3(side * 0.018, 0.081, 0.021), Vector3(0.028, 0.027, 0.011), bronze)
		scenery.orb(visual, Vector3(side * 0.018, 0.082, 0.027), Vector3(0.018, 0.019, 0.006), Color("#f7cf69"))
		scenery.orb(visual, Vector3(side * 0.019, 0.082, 0.030), Vector3(0.010, 0.013, 0.004), hair)
		scenery.orb(visual, Vector3(side * 0.026, 0.042, 0.003), Vector3(0.014, 0.033, 0.013), moss)
		scenery.orb(visual, Vector3(side * 0.013, 0.011, 0.007), Vector3(0.018, 0.024, 0.027), leaf)
	return visual


static func guard(scenery, parent: Node3D) -> Array[Node3D]:
	var tunic := Color("#c9aa79")
	var boots := Color("#573e30")
	var hair := Color("#5b3e2c")
	var skin := Color("#dba777")
	var trousers := Color("#67634c")
	var legs: Array[Node3D] = []
	scenery.orb(parent, Vector3(0, 1.10, 0), Vector3(0.43, 0.63, 0.24), tunic)
	scenery.orb(parent, Vector3(0, 0.88, 0), Vector3(0.39, 0.105, 0.25), boots)
	scenery.orb(parent, Vector3(0, 1.53, 0.012), Vector3(0.24, 0.32, 0.24), skin)
	scenery.orb(parent, Vector3(0, 1.64, -0.025), Vector3(0.25, 0.18, 0.23), hair)
	scenery.orb(parent, Vector3(0, 1.49, 0.108), Vector3(0.17, 0.10, 0.07), hair)
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.105, 0.78, 0)
		parent.add_child(leg)
		legs.append(leg)
		scenery.orb(leg, Vector3(0, -0.26, 0), Vector3(0.16, 0.56, 0.18), trousers)
		scenery.orb(leg, Vector3(0, -0.60, 0.04), Vector3(0.18, 0.36, 0.24), boots)
		scenery.orb(parent, Vector3(side * 0.218, 1.11, 0.012), Vector3(0.15, 0.39, 0.16), tunic).rotation.z = side * 0.11
		scenery.orb(parent, Vector3(side * 0.25, 0.88, 0.037), Vector3(0.11, 0.20, 0.11), skin)
		scenery.orb(parent, Vector3(side * 0.05, 1.56, 0.118), Vector3(0.026, 0.024, 0.018), hair)
	return legs
