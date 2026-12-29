extends Node3D
var team = 0
var kind = ""
var s = {}
var hp = 1.0
var target = null
var dest = null
var attack_move = false
var cool = 0.0
var queue = []
var progress = 0.0
var turret: Node3D
var bar: MeshInstance3D
var path = []
var path_goal = null
var ammo = -1
var ring: MeshInstance3D
