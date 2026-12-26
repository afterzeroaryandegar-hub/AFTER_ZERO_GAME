"""Static, source-level readiness contracts for P0/P1/P2 and persistence.

These checks intentionally do not claim GDScript parsing or Godot runtime success.
"""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[2]


def read(relative: str) -> str:
    path = ROOT / relative
    if not path.is_file():
        raise AssertionError(f"Required project file is missing: {relative}")
    return path.read_text(encoding="utf-8")


def function_body(source: str, function_name: str) -> str:
    # GDScript class methods may be declared with either "func" or "static func".
    signature = rf"^(?:static\s+)?func {re.escape(function_name)}\b"
    match = re.search(signature, source, re.MULTILINE)
    if not match:
        raise AssertionError(f"Missing function: {function_name}")
    end = re.search(r"^(?:static\s+)?func ", source[match.end():], re.MULTILINE)
    return source[match.start(): match.end() + end.start()] if end else source[match.start():]


def python_method_body(source: str, class_name: str, method_name: str) -> str:
    class_match = re.search(
        rf"^class {re.escape(class_name)}\b[^\n]*:",
        source,
        re.MULTILINE,
    )
    if not class_match:
        raise AssertionError(f"Missing Python class: {class_name}")

    class_start = class_match.end()
    next_class = re.search(r"^class ", source[class_start:], re.MULTILINE)
    class_end = class_start + next_class.start() if next_class else len(source)
    class_source = source[class_start:class_end]

    method_match = re.search(
        rf"^    def {re.escape(method_name)}\b",
        class_source,
        re.MULTILINE,
    )
    if not method_match:
        raise AssertionError(
            f"Missing Python method: {class_name}.{method_name}"
        )

    remainder = class_source[method_match.end():]
    next_method = re.search(
        r"^    (?:async\s+)?def ",
        remainder,
        re.MULTILINE,
    )
    method_end = method_match.end() + next_method.start() if next_method else len(class_source)

    return class_source[method_match.start():method_end]


class P0ProjectReadinessContracts(unittest.TestCase):
    def test_project_engine_renderer_and_main_scene_are_pinned(self):
        project = read("project.godot")
        self.assertIn('config/features=PackedStringArray("4.8", "GL Compatibility")', project)
        self.assertIn('renderer/rendering_method="gl_compatibility"', project)
        self.assertIn('run/main_scene="res://scenes/main.tscn"', project)

    def test_all_autoloads_resolve_to_tracked_gdscript_files(self):
        project = read("project.godot")
        section = project.split("[autoload]", 1)[1].split("\n[", 1)[0]
        entries = re.findall(r'^(\w+)="\*res://([^"]+)"$', section, re.MULTILINE)
        self.assertGreaterEqual(len(entries), 1)
        for name, relative in entries:
            with self.subTest(autoload=name):
                self.assertTrue((ROOT / relative).is_file(), relative)
                self.assertTrue(relative.endswith(".gd"), relative)

    def test_every_scene_has_consistent_load_steps_and_resolvable_references(self):
        scene_paths = sorted((ROOT / "scenes").rglob("*.tscn"))
        self.assertGreaterEqual(len(scene_paths), 1)
        for path in scene_paths:
            source = path.read_text(encoding="utf-8")
            with self.subTest(scene=str(path.relative_to(ROOT))):
                header = re.search(r"^\[gd_scene load_steps=(\d+)", source, re.MULTILINE)
                self.assertIsNotNone(header, "missing gd_scene header")
                external_count = len(re.findall(r"^\[ext_resource\b", source, re.MULTILINE))
                sub_count = len(re.findall(r"^\[sub_resource\b", source, re.MULTILINE))
                self.assertEqual(int(header.group(1)), external_count + sub_count + 1)
                for resource in re.findall(r'path="res://([^"]+)"', source):
                    self.assertTrue((ROOT / resource).is_file(), f"unresolved res://{resource}")
                declared = set(re.findall(r'^\[sub_resource[^\]]*id="([^"]+)"', source, re.MULTILINE))
                used = re.findall(r'SubResource\("([^"]+)"\)', source)
                self.assertTrue(set(used).issubset(declared), f"unresolved SubResource IDs: {set(used)-declared}")

    def test_windows_export_preset_matches_project_target(self):
        preset = read("export_presets.cfg")
        self.assertIn('platform="Windows Desktop"', preset)
        self.assertIn('binary_format/architecture="x86_64"', preset)
        self.assertIn("binary_format/embed_pck=true", preset)
        self.assertIn('export_path="build/AFTER_ZERO.exe"', preset)
        helper = read("tools/build_windows.bat")
        self.assertIn('if not "%GODOT_VERSION:~0,3%"=="4.8"', helper)
        self.assertIn('build\\AFTER_ZERO.exe', helper)


class P1PersistenceReadinessContracts(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.save = read("scripts/save_manager.gd")
        cls.coordinator = read("scripts/world_session_coordinator.gd")
        cls.player = read("scripts/player_controller.gd")
        cls.clock = read("scripts/simulation_clock.gd")

    def test_save_schema_and_supported_migration_versions_are_explicit(self):
        self.assertRegex(self.save, r"const SAVE_VERSION:\\s*int\\s*=\\s*8")
        self.assertIn("func _migrate_to_v8(payload: Dictionary)", self.save)
        self.assertIn("func _migrate_to_v7(payload: Dictionary)", self.save)
        self.assertIn("func _migrate_to_v6(payload: Dictionary)", self.save)
        self.assertIn("[1, 2, 3, 4, 5, 6, 7, SAVE_VERSION]", self.save)
        migration = function_body(self.save, "_migrate_to_v6")
        for token in ('if version == 1:', 'if version == 2:', 'if version == 3:', 'if version == 4:', 'if version == 5:'):
            self.assertIn(token, migration)
        self.assertIn('data["p2_world_snapshot"] = ""', function_body(self.save, "_migrate_to_v7"))
        migration_v8 = function_body(self.save, "_migrate_to_v8")
        self.assertIn("data = _migrate_to_v7(data)", migration_v8)
        self.assertIn('data["pending_simulation_usec"] = 0', migration_v8)
        self.assertIn('data["version"] = SAVE_VERSION', migration_v8)

    def test_save_integrity_envelope_and_primary_backup_fallback_exist(self):
        for token in ("func _build_integrity_envelope", "func _decode_save_artifact",
                      "func _canonical_json", "func _sha256_hex"):
            self.assertIn(token, self.save)
        load_body = function_body(self.save, "load_game")
        self.assertLess(load_body.index("_read_normalized_payload(SAVE_PATH)"),
                        load_body.index("_read_normalized_payload(BACKUP_PATH)"))
        write_body = function_body(self.save, "_save_game_quiesced")
        self.assertIn("TEMP_PATH", write_body)
        self.assertIn("verified_text != serialized_payload", write_body)
        self.assertIn("DirAccess.rename_absolute(temp_absolute, save_absolute)", write_body)

    def test_restore_is_prepared_before_any_live_commit(self):
        body = function_body(self.save, "load_game")
        prepare_index = body.index("_prepare_restore_plan(data)")
        checkpoint_index = body.index("_capture_live_restore_state(player)")
        committing_index = body.index("Lifecycle.COMMITTING")
        world_commit_index = body.index("commit_world_persistence_restore")
        self.assertLess(prepare_index, checkpoint_index)
        self.assertLess(checkpoint_index, committing_index)
        self.assertLess(committing_index, world_commit_index)
        self.assertIn("_rollback_restore(generation, prior, player)", body)

    def test_all_p1_restore_participants_expose_prepare_commit_and_validation(self):
        participants = {
            "scripts/health_authority.gd": ("prepare_restore", "commit_prepared_restore", "is_valid_snapshot"),
            "scripts/survival_state.gd": ("prepare_restore", "commit_prepared_restore", "is_valid_snapshot"),
            "scripts/injury_system.gd": ("prepare_restore", "commit_prepared_restore", "is_valid_snapshot"),
            "scripts/zombie_infection_system.gd": ("prepare_restore", "commit_prepared_restore", "is_valid_snapshot"),
            "scripts/inventory_manager.gd": ("prepare_restore", "commit_prepared_restore", "is_valid_snapshot"),
            "scripts/simulation_clock.gd": ("prepare_restore", "commit_prepared_restore", "is_valid_snapshot"),
        }
        for path, methods in participants.items():
            source = read(path)
            with self.subTest(participant=path):
                for method in methods:
                    self.assertIsNotNone(re.search(rf"^func {re.escape(method)}\(", source, re.MULTILINE), method)
        treatment = read("scripts/treatment_system.gd")
        for method in ("prepare_treatments_restore", "commit_prepared_treatments_restore",
                       "prepare_medical_restore", "commit_prepared_medical_restore",
                       "is_valid_treatments", "is_valid_medical_state"):
            self.assertIn(f"func {method}(", treatment)

    def test_coordinator_enforces_generation_scoped_restore_lifecycle(self):
        for method in ("begin_restore", "advance_restore", "complete_restore",
                       "abort_restore", "complete_rollback"):
            self.assertIn(f"func {method}(", self.coordinator)
        begin = function_body(self.coordinator, "begin_restore")
        self.assertIn("_lifecycle != Lifecycle.ACTIVE", begin)
        self.assertIn("SimulationClock.set_simulation_enabled(false)", begin)
        advance = function_body(self.coordinator, "advance_restore")
        for stage in ("READING", "NORMALIZING", "VALIDATING", "PREPARING", "COMMITTING"):
            self.assertIn(f"Lifecycle.{stage}", advance)
        rollback = function_body(self.coordinator, "complete_rollback")
        self.assertIn("Lifecycle.NO_ACTIVE_WORLD", rollback)
        self.assertIn("SimulationClock.set_simulation_enabled(false)", rollback)

    def test_clock_and_player_are_gated_until_world_restore_and_startup(self):
        clock_process = function_body(self.clock, "_process")
        self.assertIn("not WorldSessionCoordinator.is_active()", clock_process)
        self.assertIn("not WorldSessionCoordinator.is_world_runtime_ready()", clock_process)
        ready = function_body(self.player, "_ready")
        self.assertLess(ready.index("SaveManager.load_game(self)"),
                        ready.index('startup_bootstrap.call("on_player_restore_finished")'))
        physics = function_body(self.player, "_physics_process")
        self.assertIn("not WorldSessionCoordinator.is_active()", physics)
        self.assertIn('startup_bootstrap.call("is_world_runtime_ready")', physics)

    def test_p1_temperature_thresholds_are_continuous_and_open_balance_is_marked_provisional(self):
        survival = read("scripts/survival_state.gd")
        injury = read("scripts/injury_system.gd")
        treatment = read("scripts/treatment_system.gd")
        climate = read("scripts/world_climate_controller.gd")
        infection = read("scripts/zombie_infection_system.gd")
        profile = read("docs/P1_PROVISIONAL_BALANCE_PROFILE.md")
        self.assertIn("ambient_temperature_c < 5.0 and ambient_temperature_c > 0.0", survival)
        self.assertIn("ambient_temperature_c > 30.0 and ambient_temperature_c <= 35.0", survival)
        self.assertIn("PROVISIONAL BALANCE ONLY", survival)
        self.assertIn("PROVISIONAL BALANCE ONLY", injury)
        self.assertIn("PROVISIONAL BALANCE ONLY", treatment)
        self.assertIn("PROVISIONAL INTEGRATION SAMPLE", climate)
        self.assertIn("if not is_finite(value):", survival)
        self.assertIn("encounter_id < 0", infection)
        self.assertIn("Non-finite hunger/thirst inputs are rejected", read("tests/p1_foundation_test.gd"))
        self.assertIn("NOT A PRODUCT APPROVAL", profile)
        self.assertIn("exact coefficients remain open", profile)

    def test_local_street_corridor_uses_perpendicular_road_tangent_and_new_generation_version(self):
        gdscript = read("scripts/p2_district_local_street_generator.gd")
        python = read("tools/validation/p2_district_local_street_generator.py")
        self.assertIn("const GENERATION_VERSION: int = 2", gdscript)
        self.assertIn("GENERATION_VERSION = 2", python)
        self.assertIn("origin.x - tangent.x * half_width", gdscript)
        self.assertIn("destination.x + tangent.x * half_width", gdscript)
        self.assertIn("tangent = (dx / length, dz / length)", python)
        self.assertIn("origin[0] - tangent[0] * half", python)
        self.assertIn("destination[0] + tangent[0] * half", python)
        accepted_append = next(line for line in gdscript.splitlines() if "existing.append(corridor)" in line)
        declaration = next(line for line in gdscript.splitlines() if "var existing: Array" in line)
        self.assertEqual(len(accepted_append) - len(accepted_append.lstrip("\t")),
                         len(declaration) - len(declaration.lstrip("\t")))
        chunk_gd = read("scripts/p2_chunk_world.gd")
        chunk_py = read("tools/validation/p2_chunk_world.py")
        self.assertIn("P2DistrictLocalStreetGenerator.GENERATION_VERSION", chunk_gd)
        self.assertIn("LOCAL_STREET_GENERATION_VERSION", chunk_py)
        self.assertIn('"local_street_generation_version": 2', read("tests/p2_chunk_world_test.gd"))
        self.assertIn('"local_street_generation_version": 2', read("tools/validation/test_p2_chunk_world.py"))

    def test_godot_fixture_locals_are_declared_before_their_first_use(self):
        macro_fixture = read("tests/p2_macro_world_test.gd")
        self.assertLess(macro_fixture.index("var first: Dictionary"), macro_fixture.index("P2DistrictSiteGenerator.generate(first"))
        self.assertLess(macro_fixture.index("var catalog: Dictionary"), macro_fixture.index('var extended_anchors: Array = catalog["anchors"]'))
        rng_fixture = read("tests/p2_seed_rng_test.gd")
        self.assertLess(rng_fixture.index("var weighted_a: Dictionary"), rng_fixture.index("P2SeedRng.weighted_choice(weighted_a, [{"))
    def test_godot_runner_pins_48_and_executes_all_acceptance_fixtures(self):
        runner = read("tools/validation/run_p2_godot_validation.py")
        self.assertIn('version_text.startswith("4.8")', runner)
        self.assertIn('"--headless", "--editor", "--path"', runner)
        self.assertIn('if result.returncode != 0:', runner)
        fixtures = (
            "tests/smoke_test.gd",
            "tests/p1_foundation_test.gd",
            "tests/p2_seed_rng_test.gd",
            "tests/p2_macro_world_test.gd",
            "tests/p2_chunk_world_test.gd",
            "tests/p2_world_event_queue_test.gd",
            "tests/p2_world_time_presentation_test.gd",
            "tests/p2_save_integrity_test.gd",
        )
        for fixture in fixtures:
            with self.subTest(fixture=fixture):
                self.assertIn(f'"{fixture}"', runner)

    def test_required_godot_acceptance_fixtures_are_present(self):
        fixtures = (
            "tests/smoke_test.gd",
            "tests/p1_foundation_test.gd",
            "tests/p2_seed_rng_test.gd",
            "tests/p2_macro_world_test.gd",
            "tests/p2_chunk_world_test.gd",
            "tests/p2_world_event_queue_test.gd",
            "tests/p2_world_time_presentation_test.gd",
            "tests/p2_save_integrity_test.gd",
        )
        for fixture in fixtures:
            with self.subTest(fixture=fixture):
                self.assertTrue((ROOT / fixture).is_file())


    def test_godot_legacy_migration_fixture_matches_intermediate_v6_contract(self):
        smoke = read("tests/smoke_test.gd")
        migration = function_body(self.save, "_migrate_to_v6")
        self.assertIn('version = 6', migration)
        self.assertIn('int(migrated_v1["version"]) == 6', smoke)
        self.assertNotIn('int(migrated_v1["version"]) == 5', smoke)
        self.assertIn('int(migrated_v5["version"]) == 6', smoke)


    def test_godot_integrity_fixture_covers_end_to_end_v1_to_v8_migration(self):
        fixture = read("tests/p2_save_integrity_test.gd")
        self.assertIn("save_manager_autoload._migrate_to_v8", fixture)
        self.assertIn("legacy_v1_to_v8", fixture)
        self.assertIn("save_manager_autoload._is_compatible_payload(legacy_v1_to_v8)", fixture)
        migration = function_body(self.save, "_migrate_to_v8")
        self.assertIn("data = _migrate_to_v7(data)", migration)
        self.assertIn('data["pending_simulation_usec"] = 0', migration)
        self.assertIn('data["version"] = SAVE_VERSION', migration)

    def test_focus_loss_and_os_suspension_are_fail_closed(self):
        notification = function_body(self.clock, "_notification")
        fixture = read("tests/p1_foundation_test.gd")
        self.assertIn("NOTIFICATION_APPLICATION_FOCUS_OUT", notification)
        self.assertIn("NOTIFICATION_APPLICATION_PAUSED", notification)
        self.assertNotIn("NOTIFICATION_APPLICATION_RESUMED", notification)
        self.assertIn("NOTIFICATION_APPLICATION_FOCUS_IN", fixture)
        self.assertIn("NOTIFICATION_APPLICATION_RESUMED", fixture)
        self.assertIn("OS application resume requires explicit player resumption", fixture)


class ProjectPythonSyntaxContracts(unittest.TestCase):
    def test_every_project_python_source_parses(self):
        import ast

        excluded = {".git", ".venv", "__pycache__"}
        python_files = sorted(
            path for path in ROOT.rglob("*.py")
            if not any(part in excluded for part in path.parts)
        )
        self.assertGreaterEqual(len(python_files), 1)
        for path in python_files:
            relative = path.relative_to(ROOT)
            with self.subTest(source=str(relative)):
                ast.parse(path.read_text(encoding="utf-8"), filename=str(relative))




class P2CrossSystemIntegrationContracts(unittest.TestCase):
    """Static guards for the seams between P2 persistence, catalog, streaming and events."""

    @classmethod
    def setUpClass(cls):
        cls.save = read("scripts/save_manager.gd")
        cls.coordinator = read("scripts/world_session_coordinator.gd")
        cls.session = read("scripts/p2_world_session.gd")
        cls.registry = read("scripts/p2_content_catalog_registry.gd")
        cls.persistence = read("scripts/p2_world_persistence.gd")
        cls.py_chunk = read("tools/validation/p2_chunk_world.py")
        cls.site_generator = read("scripts/p2_district_site_generator.gd")
        cls.local_street_generator = read("scripts/p2_district_local_street_generator.gd")
        cls.runtime = read("scripts/p2_chunk_scene_runtime.gd")
        cls.events = read("scripts/p2_distant_simulation_coordinator.gd")
        cls.bootstrap = read("scripts/p2_startup_bootstrap.gd")

    def test_save_restore_resolves_exact_stored_content_catalog(self):
        prepare = function_body(self.save, "_prepare_restore_plan")
        self.assertIn("WorldSessionCoordinator.prepare_world_persistence_restore(", prepare)
        coordinator_prepare = function_body(self.coordinator, "prepare_world_persistence_restore")
        self.assertIn("P2WorldSession.restore_snapshot(raw_snapshot, catalog_version, archetype_ids)", coordinator_prepare)
        restore = function_body(self.session, "restore_snapshot")
        self.assertIn("P2ContentCatalogRegistry.resolve_for_macro_model(", restore)
        registry = function_body(self.registry, "resolve_for_macro_model")
        self.assertIn('macro_model.get("content_catalog_version", "")', registry)
        self.assertIn("resolve(stored_version)", registry)
        self.assertIn("P2MacroWorld.validate_content_catalog_references", registry)

    def test_unknown_or_mismatched_catalogs_fail_closed(self):
        resolve = function_body(self.registry, "resolve")
        self.assertIn('"CONTENT_CATALOG_VERSION_UNAVAILABLE"', resolve)
        resolve_model = function_body(self.registry, "resolve_for_macro_model")
        self.assertIn('"CONTENT_CATALOG_VERSION_MISMATCH"', resolve_model)
        self.assertIn('"CONTENT_CATALOG_ARCHETYPE_SET_MISMATCH"', resolve_model)
        self.assertIn("if not validation.get(\"ok\", false):", resolve_model)

    def test_world_snapshot_integrity_manifest_and_required_records_are_checked(self):
        snapshot = function_body(self.persistence, "snapshot")
        self.assertIn("_build_record_manifest(base)", snapshot)
        self.assertIn('"integrity_hash"', snapshot)
        restore = function_body(self.persistence, "restore_snapshot")
        self.assertIn("_validate_optional_records(stored_optional_records)", restore)
        self.assertIn("_build_record_manifest(parsed, true)", restore)
        self.assertIn("_build_record_manifest(parsed)", restore)
        self.assertIn("_canonical_json(expected_manifest)", restore)
        self.assertIn("P2WorldEventQueue.restore_snapshot(event_queue_data)", restore)
        python_snapshot = python_method_body(read("tools/validation/p2_chunk_world.py"), "WorldPersistenceStore", "snapshot")
        self.assertIn("self.macro_model.world_id != self.world_id", python_snapshot)
        self.assertIn('"WORLD_IDENTITY_MISMATCH"', python_snapshot)
        self.assertIn("P2RegionAggregateStore.restore_records(region_records, stored_world_id)", restore)

    def test_region_aggregate_manifest_uses_composite_domain_identity_in_both_references(self):
        manifest = function_body(self.persistence, "_build_record_manifest")
        self.assertIn("_append_region_aggregate_manifest_entries(", manifest)
        region_entries = function_body(self.persistence, "_append_region_aggregate_manifest_entries")
        self.assertIn('record.get("domain_namespace", "")', region_entries)
        self.assertIn('record.get("region_id", "")', region_entries)
        python_manifest = self.py_chunk[self.py_chunk.index("def _build_record_manifest"): ]
        self.assertIn('if record_type == "region_aggregates" and manifest_schema_version == 2:', python_manifest)
        self.assertIn('record.get("domain_namespace", "")', python_manifest)
        self.assertIn('record.get("region_id", "")', python_manifest)
        godot_fixture = read("tests/p2_macro_world_test.gd")
        self.assertIn("P2WorldPersistence._canonical_json", godot_fixture)
        self.assertIn("World record manifest preserves composite region aggregate identity", godot_fixture)
        self.assertIn("Legacy v1 world record manifest remains restorable", godot_fixture)
        self.assertIn("const RECORD_MANIFEST_SCHEMA_VERSION: int = 2", self.persistence)
        restore = function_body(self.persistence, "restore_snapshot")
        self.assertIn("manifest_version == 1", restore)
        self.assertIn("manifest_version == RECORD_MANIFEST_SCHEMA_VERSION", restore)
        self.assertIn("manifest_version not in {1, 2}", python_manifest)
        self.assertIn("cls._build_record_manifest(envelope, manifest_version)", python_manifest)

    def test_chunk_projection_tracks_the_current_local_street_generation_version(self):
        gd_chunk_world = read("scripts/p2_chunk_world.gd")
        gd_project = function_body(gd_chunk_world, "project_local_streets")
        self.assertIn("P2DistrictLocalStreetGenerator.GENERATION_VERSION", gd_project)
        python_chunk_world = read("tools/validation/p2_chunk_world.py")
        self.assertIn("GENERATION_VERSION as LOCAL_STREET_GENERATION_VERSION", python_chunk_world)
        self.assertIn('generation.get("local_street_generation_version") != LOCAL_STREET_GENERATION_VERSION', python_chunk_world)
        python_fixture = read("tools/validation/test_p2_chunk_world.py")
        self.assertIn('"local_street_generation_version": 2', python_fixture)
        self.assertIn("LOCAL_STREET_GENERATION_PROVENANCE_MISMATCH", python_fixture)
        godot_fixture = read("tests/p2_chunk_world_test.gd")
        self.assertIn('"local_street_generation_version": 2', godot_fixture)
        self.assertIn("Chunk projection rejects stale local-street generation v1", godot_fixture)

    def test_chunk_activation_failure_releases_clean_persistence_and_invalidates_token(self):
        abort = function_body(self.runtime, "_abort_activation")
        self.assertIn("world_store.unload_chunk(key)", abort)
        self.assertIn("lifecycle.cancel_load(key, token)", abort)
        activate = function_body(self.runtime, "activate_chunk")
        self.assertIn("return _abort_activation(key, token, identity", activate)
        release = function_body(self.runtime, "release_chunk")
        self.assertIn("CHUNK_HAS_UNCOMMITTED_MUTATIONS", release)
        self.assertIn("CHUNK_SCENE_TOKEN_MISMATCH", release)

    def test_distant_event_effect_and_receipt_commit_atomically(self):
        process = function_body(self.events, "process_due_events")
        self.assertIn("world_store.mark_event_dispatched(event_id)", process)
        self.assertIn("world_store.commit_region_aggregate_and_receipt(", process)
        transaction = function_body(self.persistence, "commit_region_aggregate_and_receipt")
        self.assertIn("record_inbox_receipt(", transaction)
        self.assertIn("acknowledge_resolution(", transaction)
        self.assertLess(transaction.index("record_inbox_receipt("), transaction.index("acknowledge_resolution("))
        self.assertIn("region_aggregate_store = staged_aggregates[\"store\"]", transaction)
        self.assertIn("event_queue = staged_queue[\"queue\"]", transaction)

    def test_chunk_descriptor_uses_half_open_ownership_and_persists_exact_macro_provenance(self):
        chunk = read("scripts/p2_chunk_world.gd")
        body = function_body(chunk, "generate_chunk_descriptor")
        self.assertIn("P2MacroWorld.validate_model(macro_model)", body)
        self.assertIn('"macro_model_hash": str(macro_model["canonical_model_hash"])', body)
        self.assertIn("min_x <= landmark_x and landmark_x < max_x", body)
        self.assertIn("min_z <= landmark_z and landmark_z < max_z", body)
        self.assertIn("validate_chunk_descriptor(base)", body)

    def test_chunk_materializer_projects_all_content_layers_and_enforces_node_budget(self):
        materializer = read("scripts/p2_chunk_materializer.gd")
        body = function_body(materializer, "materialize")
        for projection in [
            "P2ChunkWorld.project_district_placements(",
            "P2ChunkWorld.project_local_streets(",
            "P2ChunkWorld.project_district_surfaces(",
        ]:
            self.assertIn(projection, body)
        self.assertIn("DISTRICT_PLACEMENT_SCENE_UNRESOLVED", body)
        self.assertIn("LANDMARK_SCENE_UNRESOLVED", body)
        self.assertIn("P2ChunkScalePolicy.MAX_MATERIALIZED_NODES_PER_CHUNK", body)
        runtime = read("scripts/p2_chunk_scene_runtime.gd")
        activation = function_body(runtime, "activate_chunk")
        self.assertIn("P2ChunkMaterializer.materialize(", activation)
        self.assertIn('"persistent_mutations_by_id"', activation)
        self.assertIn('"persistent_entities_by_id"', activation)
        self.assertIn('"persistent_tombstones"', activation)

    def test_streaming_enforces_hysteresis_safety_gates_and_active_chunk_capacity(self):
        planner = function_body(read("scripts/p2_chunk_streaming_planner.gd"), "plan")
        self.assertIn("release_radius <= enter_radius", planner)
        self.assertIn("UNLOAD_SAFETY_GATE", planner)
        self.assertIn("dirty", planner)
        self.assertIn("authoritative_ownership", planner)
        runtime = function_body(read("scripts/p2_chunk_scene_runtime.gd"), "update_streaming")
        self.assertIn("P2ChunkStreamingPlanner.plan(", runtime)
        self.assertIn("P2ChunkScalePolicy.MAX_ACTIVE_CHUNKS", runtime)
        self.assertIn("P2ChunkScalePolicy.MAX_LOADS_PER_PASS", runtime)
        self.assertIn("P2ChunkScalePolicy.MAX_UNLOADS_PER_PASS", runtime)

    def test_world_session_default_distant_event_dispatch_uses_its_owned_coordinator(self):
        default_dispatch = function_body(self.session, "process_distant_events_default")
        self.assertIn("if distant_simulation == null:", default_dispatch)
        self.assertIn("distant_simulation.process_due_events_default(simulation_time_usec)", default_dispatch)
        self.assertNotIn("distant_coordinator", default_dispatch)

    def test_distant_events_are_dispatched_only_on_fixed_steps_and_budgeted(self):
        source = read("scripts/world_session_coordinator.gd")
        for method_name in ("process_distant_world_events", "reconcile_distant_world_region"):
            method = function_body(source, method_name)
            lifecycle_guard = method.index("if _lifecycle != Lifecycle.ACTIVE:")
            fixed_step_guard = method.index("if not SimulationClock.is_dispatching_step():")
            session_guard = method.index("if _active_world_session == null")
            self.assertLess(lifecycle_guard, fixed_step_guard)
            self.assertLess(fixed_step_guard, session_guard)
            self.assertIn("DISTANT_SIMULATION_REQUIRES_FIXED_STEP", method)
        session_source = read("scripts/p2_world_session.gd")
        for method_name in (
            "reconcile_distant_region_default",
            "reconcile_distant_region",
            "process_distant_events_default",
            "process_distant_events",
        ):
            method = function_body(session_source, method_name)
            fixed_step_guard = method.index("if not SimulationClock.is_dispatching_step():")
            session_call = method.index("if distant_simulation == null:")
            self.assertLess(fixed_step_guard, session_call)
            self.assertIn("DISTANT_SIMULATION_REQUIRES_FIXED_STEP", method)
        coordinator = function_body(source, "process_distant_world_events_for_current_step")
        self.assertIn("SimulationClock.is_dispatching_step()", coordinator)
        self.assertIn("SimulationClock.simulation_time_usec", coordinator)
        default_event_dispatch = function_body(source, "process_distant_world_events_default")
        self.assertIn("process_distant_world_events_for_current_step(", default_event_dispatch)
        default_region_reconcile = function_body(source, "reconcile_distant_world_region_default")
        self.assertIn("reconcile_distant_world_region_for_current_step(", default_region_reconcile)
        bootstrap = function_body(read("scripts/p2_startup_bootstrap.gd"), "_on_simulation_step_advanced")
        self.assertIn("WorldSessionCoordinator.process_distant_world_events_for_current_step(", bootstrap)
        self.assertIn("P2DistantSimulationPolicy.MAX_EVENTS_PER_PASS", bootstrap)
        processor = function_body(read("scripts/p2_distant_simulation_coordinator.gd"), "process_due_events")
        self.assertIn("min(max_events, pending.size())", processor)
        self.assertIn("pending_redelivery_batch()", processor)

    def test_startup_requires_restore_completion_and_successful_initial_stream(self):
        ready = function_body(self.bootstrap, "_ready")
        self.assertNotIn("_initialize_world_runtime()", ready)
        self.assertIn("PlayerController notifies this bootstrap after SaveManager restore returns.", ready)
        initialize = function_body(self.bootstrap, "_initialize_world_runtime")
        self.assertIn("session.compose_district_content()", initialize)
        self.assertIn("chunk_runtime.update_streaming(", initialize)
        self.assertNotIn("world_runtime_ready =", initialize)
        self.assertIn('WorldSessionCoordinator.set_world_runtime_ready(bool(initial_stream.get("ok", false)))', initialize)
        self.assertIn("WorldSessionCoordinator.is_world_runtime_ready()", self.bootstrap)


class P2DeterminismAndDurabilityContracts(unittest.TestCase):
    """Static checks for deterministic composition and durable event/region state."""

    @classmethod
    def setUpClass(cls):
        cls.district = read("scripts/p2_district_composer.gd")
        cls.site_generator = read("scripts/p2_district_site_generator.gd")
        cls.local_street_generator = read("scripts/p2_district_local_street_generator.gd")
        cls.world_composer = read("scripts/p2_district_world_composer.gd")
        cls.region_store = read("scripts/p2_region_aggregate_store.gd")
        cls.event_queue = read("scripts/p2_world_event_queue.gd")
        cls.persistence = read("scripts/p2_world_persistence.gd")
        cls.py_chunk = read("tools/validation/p2_chunk_world.py")

    def test_static_function_extractor_handles_gdscript_static_methods(self):
        body = function_body(self.district, "compose")
        self.assertIn("P2SeedRng.derive_stream(", body)
        self.assertIn("P2SeedRng.weighted_choice(stream, options)", body)

    def test_concave_parcel_containment_is_consistent_across_gdscript_and_python(self):
        gd_generate = function_body(self.site_generator, "generate")
        gd_containment = function_body(self.site_generator, "_polygon_inside_polygon")
        gd_segment = function_body(self.site_generator, "_segment_inside_polygon")
        self.assertIn("_polygon_inside_polygon(parcel_polygon, polygon)", gd_generate)
        self.assertIn("_segment_inside_polygon(start, finish, outer_polygon)", gd_containment)
        self.assertIn("parameters.sort()", gd_segment)
        self.assertIn("_point_in_polygon_closed(midpoint, polygon)", gd_segment)
        python_generator = read("tools/validation/p2_district_site_generator.py")
        self.assertIn("if not _polygon_inside_polygon(parcel_polygon, polygon):", python_generator)
        self.assertIn("def _polygon_inside_polygon(", python_generator)
        python_tests = read("tools/validation/test_p2_district_site_generator.py")
        self.assertIn("test_parcel_containment_rejects_concave_notch_crossing_with_all_corners_inside", python_tests)
        godot_fixture = read("tests/p2_macro_world_test.gd")
        self.assertIn("P2DistrictSiteGenerator._polygon_inside_polygon(crossing_parcel, concave_region)", godot_fixture)

    def test_local_street_corridor_containment_is_exact_and_python_parity_is_present(self):
        gd_generate = function_body(self.local_street_generator, "generate")
        gd_containment = function_body(self.local_street_generator, "_polygon_inside_polygon")
        gd_segment = function_body(self.local_street_generator, "_segment_inside_polygon")
        self.assertIn("_polygon_inside_polygon(corridor, polygon)", gd_generate)
        self.assertIn("_segment_inside_polygon(start, finish, outer_polygon)", gd_containment)
        self.assertIn("parameters.sort()", gd_segment)
        self.assertIn("_point_in_polygon_closed(midpoint, polygon)", gd_segment)
        python_generator = read("tools/validation/p2_district_local_street_generator.py")
        self.assertIn("inside = _polygon_inside_polygon(corridor, polygon)", python_generator)
        self.assertIn("def _polygon_inside_polygon(", python_generator)
        python_tests = read("tools/validation/test_p2_district_site_generator.py")
        self.assertIn("test_local_street_corridor_containment_rejects_concave_notch_crossing", python_tests)
        godot_fixture = read("tests/p2_macro_world_test.gd")
        self.assertIn("P2DistrictLocalStreetGenerator._polygon_inside_polygon(crossing_parcel, concave_region)", godot_fixture)

    def test_district_polygon_validation_rejects_touching_and_backtracking_edges_in_both_references(self):
        gd_valid = function_body(self.site_generator, "_valid_polygon")
        gd_intersection = function_body(self.site_generator, "_segments_intersect")
        self.assertIn("incoming.dot(outgoing) < -BOUNDARY_EPSILON", gd_valid)
        self.assertIn("(c - a).dot(c - b)", gd_intersection)
        python_generator = read("tools/validation/p2_district_site_generator.py")
        self.assertIn("dot < -BOUNDARY_EPSILON", python_generator)
        self.assertIn("(c[0] - a[0]) * (c[0] - b[0])", python_generator)
        python_tests = read("tools/validation/test_p2_district_site_generator.py")
        self.assertIn("test_polygon_validator_rejects_non_adjacent_vertex_touch_and_adjacent_backtracking", python_tests)
        godot_fixture = read("tests/p2_macro_world_test.gd")
        self.assertIn("P2-C rejects non-adjacent district polygon edges touching", godot_fixture)
        self.assertIn("P2-C rejects adjacent collinear district polygon backtracking", godot_fixture)

    def test_local_street_generation_validates_region_polygon_inputs_before_sorting(self):
        gd_generate = function_body(self.local_street_generator, "generate")
        self.assertIn("not _valid_polygon(polygon_value)", gd_generate)
        python_generator = read("tools/validation/p2_district_local_street_generator.py")
        self.assertIn("not _valid_polygon(region.get(\"polygon\"))", python_generator)
        python_tests = read("tools/validation/test_p2_district_site_generator.py")
        self.assertIn("self_intersecting = [[0.0, 0.0]", python_tests)
        godot_fixture = read("tests/p2_macro_world_test.gd")
        self.assertIn("local-street generator rejects self-intersecting district polygons", godot_fixture)

    def test_district_and_local_polygon_validators_reject_collinear_self_overlap(self):
        for source in (self.site_generator, self.local_street_generator):
            valid = function_body(source, "_valid_polygon")
            intersect = function_body(source, "_segments_intersect")
            self.assertIn("incoming.dot(outgoing) < -", valid)
            self.assertIn("absf(ab_c) <=", intersect)
            self.assertIn("(c - a).dot(c - b)", intersect)
        python_site = read("tools/validation/p2_district_site_generator.py")
        python_local = read("tools/validation/p2_district_local_street_generator.py")
        for source in (python_site, python_local):
            self.assertIn("dot < -", source)
            self.assertIn("proper_crossing", source)
            self.assertIn("(c[0] - a[0]) * (c[0] - b[0])", source)
        python_tests = read("tools/validation/test_p2_district_site_generator.py")
        self.assertIn("test_polygon_validator_rejects_non_adjacent_vertex_touch_and_adjacent_backtracking", python_tests)
        self.assertIn("_local_valid_polygon(adjacent_backtracking)", python_tests)
        self.assertIn("_local_valid_polygon(self_touching)", python_tests)
        godot_fixture = read("tests/p2_macro_world_test.gd")
        self.assertIn("P2DistrictSiteGenerator._valid_polygon(adjacent_backtracking_polygon)", godot_fixture)
        self.assertIn("P2DistrictLocalStreetGenerator._valid_polygon(adjacent_backtracking_polygon)", godot_fixture)
        self.assertIn("P2DistrictLocalStreetGenerator._valid_polygon(non_adjacent_touch_polygon)", godot_fixture)

    def test_district_composition_is_seeded_canonical_and_versioned(self):
        compose = function_body(self.district, "compose")
        self.assertIn("sites.sort_custom(", compose)
        self.assertIn('"district_detail", district_id + "/" + site_id', compose)
        self.assertIn('"composition_algorithm_version": COMPOSITION_ALGORITHM_VERSION', compose)
        self.assertIn('composition["composition_hash"]', compose)
        validate = function_body(self.district, "validate_composition")
        self.assertIn("DISTRICT_COMPOSITION_HASH_MISMATCH", validate)
        self.assertIn("UNSUPPORTED_DISTRICT_COMPOSITION_VERSION", validate)
        self.assertIn("NONCANONICAL_DISTRICT_PLACEMENT_ORDER", validate)

    def test_world_snapshot_revalidates_chunk_index_and_macro_derivation(self):
        snapshot = function_body(self.persistence, "snapshot")
        self.assertIn("typeof(identity) != TYPE_STRING", snapshot)
        self.assertIn("not (descriptor is Dictionary)", snapshot)
        self.assertIn('_key_string(descriptor["chunk_key"]) != identity', snapshot)
        self.assertIn("P2ChunkWorld.generate_chunk_descriptor(", snapshot)
        self.assertIn("_canonical_json(regenerated) != _canonical_json(descriptor)", snapshot)
        self.assertIn("not (delta is Dictionary)", snapshot)
        self.assertIn('_key_string(delta["chunk_key"]) != identity', snapshot)
        self.assertIn("not chunk_descriptors.has(identity)", snapshot)
        world_store_start = self.py_chunk.index("class WorldPersistenceStore:")
        python_snapshot_start = self.py_chunk.index("    def snapshot(self) -> bytes:", world_store_start)
        python_snapshot_end = self.py_chunk.index("    @staticmethod", python_snapshot_start)
        python_snapshot = self.py_chunk[python_snapshot_start:python_snapshot_end]
        self.assertIn("CHUNK_DESCRIPTOR_IDENTITY_INDEX_MISMATCH", python_snapshot)
        self.assertIn("CHUNK_DESCRIPTOR_MACRO_MISMATCH", python_snapshot)
        self.assertIn("ORPHAN_OR_MISMATCHED_CHUNK_DELTA", python_snapshot)

    def test_candidate_world_composition_is_bound_to_verified_inputs(self):
        compose = function_body(self.world_composer, "compose_candidate_sites")
        self.assertIn("P2DistrictSiteGenerator.validate_generation(", compose)
        self.assertIn("DISTRICT_SITE_GENERATION_HASH_MISMATCH", compose)
        self.assertIn("DISTRICT_SITE_GENERATION_MACRO_MISMATCH", compose)
        self.assertIn("CONTENT_CATALOG_VERSION_MISMATCH", compose)
        self.assertIn("district_ids.sort()", compose)
        validate = function_body(self.world_composer, "validate_candidate_world_composition")
        self.assertIn("compose_candidate_sites(", validate)
        self.assertIn("DISTRICT_CONTENT_DERIVATION_MISMATCH", validate)

    def test_region_aggregate_commit_uses_optimistic_revision_and_monotonic_time(self):
        commit = function_body(self.region_store, "commit")
        self.assertIn("validate_aggregate(candidate, world_id)", commit)
        self.assertIn("expected_revision != current_revision", commit)
        self.assertIn('int(candidate["revision"]) != expected_revision + 1', commit)
        self.assertIn("REGION_AGGREGATE_TIME_REGRESSION", commit)
        validate = function_body(self.region_store, "validate_aggregate")
        self.assertIn("DOMAIN_NAMESPACES.has(", validate)
        self.assertIn("REGION_AGGREGATE_WORLD_MISMATCH", validate)
        self.assertIn("REGION_AGGREGATE_INTEGRITY_MISMATCH", validate)
        restore = function_body(self.region_store, "restore_records")
        self.assertIn("NONCANONICAL_REGION_AGGREGATE_ORDER", restore)
        snapshot = function_body(self.region_store, "snapshot_records")
        self.assertIn("typeof(identity) != TYPE_STRING", snapshot)
        self.assertIn("var record: Variant", snapshot)
        self.assertIn("not (record is Dictionary)", snapshot)
        python_snapshot_start = self.py_chunk.index("    def snapshot_records(self)")
        python_snapshot_end = self.py_chunk.index("    @classmethod", python_snapshot_start)
        python_snapshot = self.py_chunk[python_snapshot_start:python_snapshot_end]
        self.assertIn("any(not isinstance(identity, str)", python_snapshot)

    def test_event_queue_snapshot_rejects_unrestorable_live_receipts(self):
        snapshot = function_body(self.event_queue, "snapshot")
        self.assertIn("typeof(event_id) != TYPE_STRING", snapshot)
        self.assertIn("not (event is Dictionary)", snapshot)
        self.assertLess(snapshot.index("validate_event(event)"), snapshot.index("event_records.sort_custom"))
        self.assertIn("if not (receipt is Dictionary)", snapshot)
        self.assertIn('not _is_lowercase_hex_digest(str(receipt["result_hash"]))', snapshot)
        self.assertIn("str(key) != _receipt_key(consumer_id, event_id)", snapshot)
        self.assertIn("event_id <= prior_receipt_event", snapshot)
        python_snapshot_start = self.py_chunk.index("    def snapshot(self)")
        python_snapshot_end = self.py_chunk.index("    @classmethod", python_snapshot_start)
        python_snapshot = self.py_chunk[python_snapshot_start:python_snapshot_end]
        self.assertIn('raise ChunkValidationError("INVALID_INBOX_RECEIPT")', python_snapshot)
        self.assertIn('len(result_hash) != 64', python_snapshot)
        self.assertIn('self._receipt_key(consumer_id, event_id) != key', python_snapshot)

    def test_event_queue_idempotency_quarantine_and_restore_receipts_are_guarded(self):
        schedule = function_body(self.event_queue, "schedule")
        self.assertIn("_immutable_event_hash(events[event_id]) == _immutable_event_hash(candidate)", schedule)
        self.assertIn("EVENT_ID_CONTENT_CONFLICT", schedule)
        quarantine = function_body(self.event_queue, "quarantine")
        self.assertIn('in ["resolved", "cancelled"]', quarantine)
        self.assertIn("inbox_receipts.has(", quarantine)
        restore = function_body(self.event_queue, "restore_snapshot")
        self.assertIn("NONCANONICAL_EVENT_ORDER", restore)
        self.assertIn("NONCANONICAL_INBOX_ORDER", restore)
        self.assertIn("RESOLVED_EVENT_MISSING_INBOX_RECEIPT", restore)


    def test_world_snapshot_restore_rejects_cross_record_identity_mismatches(self):
        restore = function_body(self.persistence, "restore_snapshot")
        self.assertIn("WORLD_MACRO_IDENTITY_MISMATCH", restore)
        self.assertIn("STORED_EVENT_WORLD_MISMATCH", restore)
        self.assertIn("STORED_CHUNK_DESCRIPTOR_MACRO_MISMATCH", restore)
        self.assertIn("ORPHAN_OR_DUPLICATE_CHUNK_DELTA", restore)
        self.assertIn("P2RegionAggregateStore.restore_records(region_records, stored_world_id)", restore)
        self.assertIn("P2ChunkWorld.validate_entity_registry(registry, stored_world_id)", restore)

    def test_world_snapshot_requires_quiescent_valid_records_and_seals_manifest(self):
        snapshot = function_body(self.persistence, "snapshot")
        self.assertIn("if not dirty_chunks.is_empty():", snapshot)
        self.assertIn("P2MacroWorld.validate_model(macro_model)", snapshot)
        self.assertIn("event_queue.snapshot()", snapshot)
        self.assertIn("region_aggregate_store.world_id != world_id", snapshot)
        self.assertIn("region_aggregate_store.snapshot_records()", snapshot)
        self.assertIn('base["record_manifest"] = _build_record_manifest(base)', snapshot)
        self.assertIn('envelope["integrity_hash"] = _sha256_hex(canonical_base.to_utf8_buffer())', snapshot)

    def test_region_event_transaction_publishes_only_after_staged_acknowledgement(self):
        transaction = function_body(self.persistence, "commit_region_aggregate_and_receipt")
        self.assertIn("P2RegionAggregateStore.restore_records(", transaction)
        self.assertIn("P2WorldEventQueue.restore_snapshot(queue_snapshot)", transaction)
        self.assertIn('staged_aggregates["store"].commit(candidate, expected_revision)', transaction)
        receipt = transaction.index("record_inbox_receipt(")
        acknowledgement = transaction.index("acknowledge_resolution(event_id)")
        aggregate_publish = transaction.index('region_aggregate_store = staged_aggregates["store"]')
        queue_publish = transaction.index('event_queue = staged_queue["queue"]')
        self.assertLess(receipt, acknowledgement)
        self.assertLess(acknowledgement, aggregate_publish)
        self.assertLess(acknowledgement, queue_publish)


    def test_smoke_harness_preserves_all_save_artifacts_safely(self):
        source = read("tests/smoke_test.gd")
        preserve = function_body(source, "_preserve_existing_save_files")
        restore = function_body(source, "_restore_existing_save_files")
        for name in (
            "original_save_existed",
            "original_temp_existed",
            "original_backup_existed",
            "original_save_moved",
            "original_temp_moved",
            "original_backup_moved",
        ):
            self.assertIn(name, source)
        self.assertIn('const TEMP_PATH: String = "user://after_zero_save.tmp"', source)
        self.assertIn("original_temp_moved = DirAccess.rename_absolute(", preserve)
        self.assertIn('temp_path + ".test-preserved"', preserve)
        self.assertIn("if not original_temp_moved:", preserve)
        self.assertIn(
            "and (not original_save_existed or original_save_moved)",
            restore,
        )
        self.assertIn(
            "and (not original_temp_existed or original_temp_moved)",
            restore,
        )
        self.assertIn(
            "and (not original_backup_existed or original_backup_moved)",
            restore,
        )
        self.assertIn('temp_path + ".test-preserved"', restore)
        self.assertIn("func _restore_existing_save_files() -> bool:", source)
        self.assertEqual(restore.count("DirAccess.remove_absolute("), 3)
        self.assertEqual(restore.count("DirAccess.rename_absolute("), 3)
        self.assertEqual(restore.count("!= OK"), 6)
        self.assertIn("return restored", restore)
        self.assertIn("original_save_existed and not original_save_moved", restore)
        self.assertIn("original_temp_existed and not original_temp_moved", restore)
        self.assertIn("original_backup_existed and not original_backup_moved", restore)
        self.assertIn("if not _restore_existing_save_files():", source)


if __name__ == "__main__":
    unittest.main(verbosity=2)


