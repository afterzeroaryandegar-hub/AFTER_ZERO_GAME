class_name P2ChunkMaterializer
extends RefCounted
## Main-thread scene adapter for validated chunk data. Dimensions and landmark scenes are explicit inputs.

static func materialize(
	descriptor: Dictionary,
	road_width: float,
	road_thickness: float,
	archetype_scenes: Dictionary,
	district_compositions: Array = [],
	local_street_generation: Dictionary = {},
	district_regions: Array = []
) -> Dictionary:
	if not is_finite(road_width) or not is_finite(road_thickness) or road_width <= 0.0 or road_thickness <= 0.0:
		return _failure("INVALID_ROAD_MATERIALIZATION_DIMENSIONS")
	var validation: Dictionary = P2ChunkWorld.validate_chunk_descriptor(descriptor)
	if not validation.get("ok", false):
		return _failure("INVALID_CHUNK_DESCRIPTOR", [str(validation.get("error", ""))])
	var projection: Dictionary = P2ChunkWorld.project_district_placements(
		district_compositions, descriptor.get("chunk_key", {}),
		float(descriptor.get("chunk_width", 0.0)), float(descriptor.get("chunk_depth", 0.0))
	)
	if not projection.get("ok", false):
		return _failure("INVALID_DISTRICT_COMPOSITION_PROJECTION", [str(projection.get("error", ""))])
	var district_placements: Array = projection.get("placements", [])
	var local_street_projection: Dictionary = P2ChunkWorld.project_local_streets(
		local_street_generation, descriptor.get("chunk_key", {}),
		float(descriptor.get("chunk_width", 0.0)), float(descriptor.get("chunk_depth", 0.0)),
		str(descriptor.get("macro_model_hash", ""))
	)
	if not local_street_projection.get("ok", false):
		return _failure("INVALID_LOCAL_STREET_CHUNK_PROJECTION", [str(local_street_projection.get("error", ""))])
	var local_streets: Array = local_street_projection.get("streets", [])
	var district_surface_projection: Dictionary = P2ChunkWorld.project_district_surfaces(
		district_regions, descriptor["chunk_key"], float(descriptor["chunk_width"]), float(descriptor["chunk_depth"])
	)
	if not district_surface_projection.get("ok", false):
		return _failure("DISTRICT_SURFACE_PROJECTION_FAILED", [str(district_surface_projection.get("error", ""))])
	var district_surfaces: Array = district_surface_projection.get("surfaces", [])
	var materialized_node_count: int = descriptor.get("feature_descriptors", []).size() + local_streets.size() + district_surfaces.size() + 1
	var placement_ids: Dictionary = {}
	var bounds_result: Dictionary = P2ChunkWorld.chunk_bounds(descriptor["chunk_key"], float(descriptor["chunk_width"]), float(descriptor["chunk_depth"]))
	if not bounds_result.get("ok", false):
		return _failure("INVALID_CHUNK_DESCRIPTOR_BOUNDS")
	var chunk_bounds: Array = bounds_result["bounds"]
	for placement in district_placements:
		if not (placement is Dictionary):
			return _failure("INVALID_DISTRICT_PLACEMENT")
		var placement_id: String = str(placement.get("placement_id", ""))
		var site_id: String = str(placement.get("site_id", ""))
		var district_id: String = str(placement.get("district_id", ""))
		var archetype_id: String = str(placement.get("archetype_id", ""))
		var position: Array = placement.get("position", [])
		if placement_id.is_empty() or site_id.is_empty() or district_id.is_empty() or archetype_id.is_empty() or placement_id != P2MacroWorld._stable_id("placement", [district_id, site_id]) or position.size() != 2 or placement_ids.has(placement_id):
			return _failure("INVALID_DISTRICT_PLACEMENT")
		for coordinate in position:
			if (typeof(coordinate) != TYPE_INT and typeof(coordinate) != TYPE_FLOAT) or not is_finite(float(coordinate)):
				return _failure("INVALID_DISTRICT_PLACEMENT")
		if not (float(chunk_bounds[0]) <= float(position[0]) and float(position[0]) < float(chunk_bounds[2]) and float(chunk_bounds[1]) <= float(position[1]) and float(position[1]) < float(chunk_bounds[3])):
			return _failure("DISTRICT_PLACEMENT_OUT_OF_CHUNK", [placement_id])
		var placement_scene: Variant = archetype_scenes.get(archetype_id, null)
		if not (placement_scene is PackedScene) or not (placement_scene as PackedScene).can_instantiate():
			return _failure("DISTRICT_PLACEMENT_SCENE_UNRESOLVED", [placement_id, archetype_id])
		materialized_node_count += (placement_scene as PackedScene).get_state().get_node_count()
		placement_ids[placement_id] = true
	for landmark in descriptor.get("landmark_descriptors", []):
		var archetype_id: String = str(landmark.get("archetype_id", ""))
		var scene: Variant = archetype_scenes.get(archetype_id, null)
		if not (scene is PackedScene):
			return _failure("LANDMARK_SCENE_UNRESOLVED", [str(landmark.get("landmark_id", "")), archetype_id])
		var packed_scene: PackedScene = scene as PackedScene
		if not packed_scene.can_instantiate():
			return _failure("LANDMARK_SCENE_UNRESOLVED", [str(landmark.get("landmark_id", "")), archetype_id])
		materialized_node_count += packed_scene.get_state().get_node_count()

	if materialized_node_count > P2ChunkScalePolicy.MAX_MATERIALIZED_NODES_PER_CHUNK:
		return _failure("CHUNK_SCENE_NODE_BUDGET_EXCEEDED", [str(materialized_node_count)])

	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [int(descriptor["chunk_key"]["x"]), int(descriptor["chunk_key"]["z"])]
	root.set_meta("chunk_key", descriptor["chunk_key"].duplicate(true))
	root.set_meta("descriptor_hash", str(descriptor["descriptor_hash"]))
	for surface in district_surfaces:
		var polygon_points := PackedVector2Array()
		for point in surface["points"]:
			polygon_points.append(Vector2(float(point[0]), float(point[1])))
		var indices: PackedInt32Array = Geometry2D.triangulate_polygon(polygon_points)
		if indices.size() < 3:
			root.free()
			return _failure("DISTRICT_SURFACE_TRIANGULATION_FAILED", [str(surface.get("district_id", ""))])
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		for point in polygon_points:
			vertices.append(Vector3(point.x, -0.02, point.y))
			normals.append(Vector3.UP)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		var surface_mesh := ArrayMesh.new()
		surface_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var surface_material := StandardMaterial3D.new()
		surface_material.albedo_color = _district_surface_color(str(surface["family"]))
		surface_material.roughness = 1.0
		surface_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		surface_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		surface_mesh.surface_set_material(0, surface_material)
		var surface_node := MeshInstance3D.new()
		surface_node.name = "DistrictSurface_%s" % str(surface["district_id"])
		surface_node.mesh = surface_mesh
		surface_node.set_meta("district_id", str(surface["district_id"]))
		surface_node.set_meta("district_family", str(surface["family"]))
		root.add_child(surface_node)

	for feature in descriptor.get("feature_descriptors", []):
		var geometry: Array = feature["geometry"]
		var start: Array = geometry[0]
		var finish: Array = geometry[1]
		var dx: float = float(finish[0]) - float(start[0])
		var dz: float = float(finish[1]) - float(start[1])
		var length: float = sqrt(dx * dx + dz * dz)
		if not is_finite(length) or length <= 0.0:
			root.free()
			return _failure("INVALID_ROAD_FEATURE_LENGTH", [str(feature["feature_id"])])
		var mesh := BoxMesh.new()
		mesh.size = Vector3(length, road_thickness, road_width)
		var road := MeshInstance3D.new()
		road.name = "Road_%s" % str(feature["feature_id"])
		road.mesh = mesh
		road.position = Vector3((float(start[0]) + float(finish[0])) * 0.5, road_thickness * 0.5, (float(start[1]) + float(finish[1])) * 0.5)
		road.rotation.y = -atan2(dz, dx)
		road.set_meta("stable_feature_id", str(feature["feature_id"]))
		road.set_meta("source_road_id", str(feature["source_road_id"]))
		root.add_child(road)

	for landmark in descriptor.get("landmark_descriptors", []):
		var archetype_id: String = str(landmark["archetype_id"])
		var scene: PackedScene = archetype_scenes[archetype_id] as PackedScene
		var instance: Node = scene.instantiate()
		if not (instance is Node3D):
			if is_instance_valid(instance):
				instance.free()
			root.free()
			return _failure("LANDMARK_SCENE_ROOT_NOT_3D", [str(landmark["landmark_id"]), archetype_id])
		var landmark_node: Node3D = instance as Node3D
		landmark_node.name = "Landmark_%s" % str(landmark["landmark_id"])
		landmark_node.position = Vector3(float(landmark["position"][0]), 0.0, float(landmark["position"][1]))
		landmark_node.set_meta("stable_landmark_id", str(landmark["landmark_id"]))
		landmark_node.set_meta("district_id", str(landmark["district_id"]))
		landmark_node.set_meta("archetype_id", archetype_id)
		root.add_child(instance)
	for placement in district_placements:
		var archetype_id: String = str(placement["archetype_id"])
		var instance: Node = (archetype_scenes[archetype_id] as PackedScene).instantiate()
		if not (instance is Node3D):
			if is_instance_valid(instance):
				instance.free()
			root.free()
			return _failure("DISTRICT_PLACEMENT_SCENE_ROOT_NOT_3D", [str(placement["placement_id"]), archetype_id])
		var placement_node: Node3D = instance as Node3D
		placement_node.name = "Placement_%s" % str(placement["placement_id"])
		placement_node.position = Vector3(float(placement["position"][0]), 0.0, float(placement["position"][1]))
		placement_node.set_meta("stable_placement_id", str(placement["placement_id"]))
		placement_node.set_meta("stable_site_id", str(placement["site_id"]))
		placement_node.set_meta("district_id", str(placement["district_id"]))
		placement_node.set_meta("archetype_id", archetype_id)
		placement_node.set_meta("frontage_position", placement.get("frontage_position", []))
		placement_node.set_meta("parcel_polygon", placement.get("parcel_polygon", []))
		root.add_child(instance)
	for street in local_streets:
		var points: Array = street["points"]
		var start := Vector2(float(points[0][0]), float(points[0][1]))
		var finish := Vector2(float(points[1][0]), float(points[1][1]))
		var delta: Vector2 = finish - start
		var street_mesh := BoxMesh.new()
		street_mesh.size = Vector3(float(street["road_width"]), road_thickness, delta.length())
		var street_node := MeshInstance3D.new()
		street_node.name = "LocalStreet_%s" % str(street["street_id"])
		street_node.mesh = street_mesh
		street_node.position = Vector3((start.x + finish.x) * 0.5, 0.0, (start.y + finish.y) * 0.5)
		street_node.rotation.y = atan2(delta.x, delta.y)
		street_node.set_meta("stable_local_street_id", str(street["street_id"]))
		street_node.set_meta("district_id", str(street["district_id"]))
		street_node.set_meta("source_road_id", str(street["source_road_id"]))
		root.add_child(street_node)
	return {"ok": true, "node": root, "descriptor_hash": str(descriptor["descriptor_hash"])}




static func _district_surface_color(family: String) -> Color:
	match family:
		"residential":
			return Color(0.18, 0.28, 0.20, 1.0)
		"commercial":
			return Color(0.28, 0.28, 0.34, 1.0)
		"industrial":
			return Color(0.32, 0.25, 0.18, 1.0)
		"medical":
			return Color(0.20, 0.30, 0.30, 1.0)
		"military":
			return Color(0.24, 0.28, 0.20, 1.0)
		"outskirts":
			return Color(0.34, 0.32, 0.22, 1.0)
		_:
			return Color(0.25, 0.25, 0.25, 1.0)


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}
