class_name P2ChunkMaterializer
extends RefCounted
## Main-thread scene adapter for validated chunk data. Dimensions and landmark scenes are explicit inputs.

static func materialize(
	descriptor: Dictionary,
	road_width: float,
	road_thickness: float,
	archetype_scenes: Dictionary
) -> Dictionary:
	if not is_finite(road_width) or not is_finite(road_thickness) or road_width <= 0.0 or road_thickness <= 0.0:
		return _failure("INVALID_ROAD_MATERIALIZATION_DIMENSIONS")
	var validation: Dictionary = P2ChunkWorld.validate_chunk_descriptor(descriptor)
	if not validation.get("ok", false):
		return _failure("INVALID_CHUNK_DESCRIPTOR", [str(validation.get("error", ""))])
	for landmark in descriptor.get("landmark_descriptors", []):
		var archetype_id: String = str(landmark.get("archetype_id", ""))
		var scene: Variant = archetype_scenes.get(archetype_id, null)
		if not (scene is PackedScene):
			return _failure("LANDMARK_SCENE_UNRESOLVED", [str(landmark.get("landmark_id", "")), archetype_id])
		var packed_scene: PackedScene = scene as PackedScene
		if not packed_scene.can_instantiate():
			return _failure("LANDMARK_SCENE_UNRESOLVED", [str(landmark.get("landmark_id", "")), archetype_id])

	var root := Node3D.new()
	root.name = "Chunk_%d_%d" % [int(descriptor["chunk_key"]["x"]), int(descriptor["chunk_key"]["z"])]
	root.set_meta("chunk_key", descriptor["chunk_key"].duplicate(true))
	root.set_meta("descriptor_hash", str(descriptor["descriptor_hash"]))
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
	return {"ok": true, "node": root, "descriptor_hash": str(descriptor["descriptor_hash"])}


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}
