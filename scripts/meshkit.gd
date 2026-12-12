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

## آر بي جي-7: أنبوب، واقي خشب، رأس مخروطي، ومقبضين. الفوهة على -Z والأصل عند اليد.
static func rpg7() -> ArrayMesh:
	var tube := Color(0.2, 0.22, 0.17)
	var wood := Color(0.42, 0.27, 0.15)
	var head := Color(0.28, 0.3, 0.2)
	var dn := Vector3(-PI * 0.5, 0, 0)
	return merge("rpg7", [] if has("rpg7") else [
		[cyl(0.035, 0.035, 1.0), at(Vector3(0, 0, 0.05), dn), tube],
		[cyl(0.05, 0.05, 0.26), at(Vector3(0, 0, 0.0), dn), wood],
		[cyl(0.045, 0.06, 0.08), at(Vector3(0, 0, 0.58), dn), tube],
		[cyl(0.075, 0.045, 0.16), at(Vector3(0, 0, -0.52), dn), head],
		[cyl(0.02, 0.075, 0.26), at(Vector3(0, 0, -0.73), dn), head],
		[box(Vector3(0.03, 0.12, 0.04)), at(Vector3(0, -0.08, 0.12)), Color(0.1, 0.1, 0.1)],
		[box(Vector3(0.03, 0.1, 0.04)), at(Vector3(0, -0.07, -0.12)), Color(0.1, 0.1, 0.1)],
		[box(Vector3(0.02, 0.05, 0.08)), at(Vector3(-0.05, 0.05, -0.05)), Color(0.1, 0.1, 0.1)],
	])

## رشاش ثقيل (M2 براوننغ): جسم، جاكيت السبطانة، سبطانة طويلة، مقبضين خلف، وصندوق عتاد. الفوهة على -Z.
static func m2() -> ArrayMesh:
	var metal := Color(0.13, 0.13, 0.12)
	var olive := Color(0.26, 0.28, 0.18)
	var dn := Vector3(-PI * 0.5, 0, 0)
	return merge("m2", [] if has("m2") else [
		[box(Vector3(0.2, 0.22, 0.55)), at(Vector3(0, 0, 0.1)), metal],
		[box(Vector3(0.16, 0.05, 0.4)), at(Vector3(0, 0.13, 0.08)), metal],
		[cyl(0.05, 0.05, 0.26), at(Vector3(0, 0, -0.3), dn), metal],
		[cyl(0.022, 0.022, 1.0), at(Vector3(0, 0, -0.9), dn), metal],
		[cyl(0.032, 0.032, 0.08), at(Vector3(0, 0, -1.38), dn), metal],
		[box(Vector3(0.035, 0.13, 0.09)), at(Vector3(0.07, -0.02, 0.43)), metal],
		[box(Vector3(0.035, 0.13, 0.09)), at(Vector3(-0.07, -0.02, 0.43)), metal],
		[box(Vector3(0.13, 0.2, 0.3)), at(Vector3(-0.18, -0.04, 0.1)), olive],
		[box(Vector3(0.02, 0.08, 0.04)), at(Vector3(0, 0.15, -0.12)), metal],
	])
