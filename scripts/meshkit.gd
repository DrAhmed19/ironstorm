extends RefCounted
## يدمج أجزاء المجسم (جسم، راس، سلاح...) بمجسم واحد ملوّن من رؤوسه.
## كل نوع وكل جيش ينبني مرة وحدة ويتشارك: جندي = رسمة وحدة بدل أربع، وهذا اللي يخلي مئات الجنود ممكنين.

static var cache := {}
static var mat: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.9
	return mat

static func has(key: String) -> bool:
	return cache.has(key)

## parts: [[PrimitiveMesh, Transform3D, Color], ...]
static func merge(key: String, parts: Array) -> ArrayMesh:
	if cache.has(key):
		return cache[key]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for p in parts:
		var arr: Array = p[0].get_mesh_arrays()
		var xf: Transform3D = p[1]
		var base := verts.size()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in v.size():
			verts.append(xf * v[i])
			norms.append((xf.basis * n[i]).normalized())
			cols.append(p[2])
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in ix:
			idx.append(base + i)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = norms
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, material())
	cache[key] = m
	return m

static func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

static func cyl(r0: float, r1: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = 12
	return c

static func at(p: Vector3, rot := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), p)
