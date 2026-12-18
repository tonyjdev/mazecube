extends SceneTree
func count(n):
	var total = 0; var draws = 0
	for m in [n] + n.find_children("*", "MeshInstance3D", true, false):
		if m is MeshInstance3D and m.mesh:
			draws += m.mesh.get_surface_count()
			for i in m.mesh.get_surface_count():
				var a = m.mesh.surface_get_arrays(i); var idx = a[Mesh.ARRAY_INDEX]
				total += (idx.size() if idx and idx.size() else a[Mesh.ARRAY_VERTEX].size()) / 3
	return "%d triangulos, %d dibujos" % [total, draws]
func _init():
	for c in ["origin_sentinel", "origin_shard", "origin_ram", "origin_tower", "origin_boss", "chaser", "hydra_head", "floor_head"]:
		var n = load("res://scripts/enemies/%s.gd" % c).new()
		print("TRI ", c, " ", count(n._build_visual()))
	print("TRI origin_spire ", count(load("res://scripts/enemies/origin_spire.gd").new()))
	quit()
