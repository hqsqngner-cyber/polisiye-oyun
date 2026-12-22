## Toplu çizim: aynı modelden çok sayıda olan sabit nesneleri (yol karoları, ağaçlar, lambalar, eşyalar)
## bölge bölge MultiMesh'lerde birleştirir. Yüzlerce ayrı çizim yerine bölge başına bir çizim yapılır;
## telefonda kare hızını en çok bu korur.
extends RefCounted

## Bir bölgenin kenarı (m). Görüş dışındaki bölgeler hiç çizilmez.
var chunk := 50.0

var _meshes := {}   # [ağ, malzemeler] -> malzemeleri içine yazılmış ağ
var _groups := {}   # [ağ, bölge, gölge, uzaklık] -> dönüşümler


## Modelin bütün parçalarını toplu çizime ekler ve düğümü bırakır. parent_xf: düğümün konacağı yerin dönüşümü.
func add_model(n: Node3D, shadow := true, range_end := 0.0, parent_xf := Transform3D.IDENTITY) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var xf := mi.transform
		var p := mi.get_parent()
		while p != n and p is Node3D:
			xf = (p as Node3D).transform * xf
			p = p.get_parent()
		if mi != n:
			xf = n.transform * xf
		var far := range_end
		if mi.visibility_range_end > 0.0:
			far = mi.visibility_range_end if far <= 0.0 else minf(far, mi.visibility_range_end)
		add_mesh(_baked(mi), parent_xf * xf, shadow and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, far)
	n.free()


func add_mesh(mesh: Mesh, xf: Transform3D, shadow := true, range_end := 0.0) -> void:
	var c := Vector2i(floori(xf.origin.x / chunk), floori(xf.origin.z / chunk))
	var key := [mesh, c, shadow, range_end]
	if not _groups.has(key):
		_groups[key] = []
	_groups[key].append(xf)


## Malzemesi verilen ağ (ör. kutu); aynı ağ ve malzeme hep aynı nesneyi döndürür.
func mesh_with(mesh: Mesh, mat: Material) -> Mesh:
	var key := [mesh, mat]
	if not _meshes.has(key):
		var m: Mesh = mesh.duplicate()
		if m is PrimitiveMesh:
			(m as PrimitiveMesh).material = mat
		else:
			for i in m.get_surface_count():
				m.surface_set_material(i, mat)
		_meshes[key] = m
	return _meshes[key]


func _baked(mi: MeshInstance3D) -> Mesh:
	var mats := []
	for i in mi.mesh.get_surface_count():
		mats.append(mi.material_override if mi.material_override else mi.get_active_material(i))
	var key := [mi.mesh, mats]
	if not _meshes.has(key):
		var m: Mesh = mi.mesh.duplicate()
		for i in m.get_surface_count():
			if m is PrimitiveMesh:
				(m as PrimitiveMesh).material = mats[i]
			else:
				m.surface_set_material(i, mats[i])
		_meshes[key] = m
	return _meshes[key]


## Biriken her şeyi sahneye ekler.
func flush(parent: Node3D) -> void:
	for key in _groups:
		var list: Array = _groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = key[0]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var n := MultiMeshInstance3D.new()
		n.multimesh = mm
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if key[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key[3] > 0.0:
			n.visibility_range_end = key[3] + chunk * 0.5
			n.visibility_range_end_margin = 10.0
		n.name = "Toplu"
		parent.add_child(n, true)
	_groups.clear()
