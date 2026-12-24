class_name P2ChunkScalePolicy
extends RefCounted
## Initial geometry-screened chunk baseline. Runtime calibration may supersede this version.

const POLICY_VERSION: int = 1
const CHUNK_WIDTH: float = 40.0
const CHUNK_DEPTH: float = 40.0
const EVIDENCE_FIXTURE: String = "p2_db04_three_district_v1"


static func dimensions() -> Vector2:
	return Vector2(CHUNK_WIDTH, CHUNK_DEPTH)


static func validate_dimensions(width: float, depth: float) -> bool:
	return is_finite(width) and is_finite(depth) and width > 0.0 and depth > 0.0
