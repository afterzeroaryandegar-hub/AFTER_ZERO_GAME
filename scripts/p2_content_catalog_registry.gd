class_name P2ContentCatalogRegistry
extends RefCounted
## Exact-version content compatibility registry. Unknown versions are never remapped.

static func resolve(catalog_version: String) -> Dictionary:
	if catalog_version == P2PlaceholderContentCatalog.catalog_version():
		return {"ok": true, "catalog": P2PlaceholderContentCatalog.content_catalog()}
	return {"ok": false, "error": "CONTENT_CATALOG_VERSION_UNAVAILABLE"}


static func resolve_for_macro_model(
	macro_model: Dictionary,
	expected_catalog_version: String = "",
	expected_archetype_ids: Array = []
) -> Dictionary:
	var stored_version: String = str(macro_model.get("content_catalog_version", ""))
	var requested_version: String = expected_catalog_version if not expected_catalog_version.is_empty() else stored_version
	if stored_version.is_empty() or requested_version != stored_version:
		return {"ok": false, "error": "CONTENT_CATALOG_VERSION_MISMATCH"}
	var resolved: Dictionary = resolve(stored_version)
	if not resolved.get("ok", false):
		return resolved
	var catalog: Dictionary = resolved["catalog"]
	var ids: Array = catalog.get("archetype_ids", [])
	if not expected_archetype_ids.is_empty() and expected_archetype_ids != ids:
		return {"ok": false, "error": "CONTENT_CATALOG_ARCHETYPE_SET_MISMATCH"}
	var validation: Dictionary = P2MacroWorld.validate_content_catalog_references(macro_model, stored_version, ids)
	if not validation.get("ok", false):
		return validation
	return {"ok": true, "catalog": catalog, "catalog_version": stored_version, "archetype_ids": ids.duplicate()}
