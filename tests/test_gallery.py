"""`scad-tools gallery`: Draco meshes, binary STL downloads, and the manifest."""

import json

import DracoPy
import numpy as np
import pytest
import trimesh

from scripts.gallery import extract_model_metadata, print_stats
from scripts.scad_tools import cli


@pytest.fixture
def built(runner, tmp_path, write, monkeypatch):
    monkeypatch.chdir(tmp_path)
    monkeypatch.setenv("GITHUB_REPOSITORY", "me/cad")
    monkeypatch.setenv("GITHUB_REF_NAME", "main")  # CI sets it to the branch
    write("projects/p/thing.scad", "// A thing\n// It is a box.\n\ncube(1);\n")
    write("projects/p/unrendered.scad", "cube(1);\n")
    write("site/index.html", "<html></html>")
    box = trimesh.creation.icosphere(subdivisions=3, radius=10)
    (tmp_path / "artifacts/stl").mkdir(parents=True)
    box.export(tmp_path / "artifacts/stl/p__thing.stl", file_type="stl_ascii")
    (tmp_path / "artifacts/preview").mkdir()
    (tmp_path / "artifacts/preview/p__thing.png").write_bytes(b"png")
    write("print-metrics.json", json.dumps({
        "p/thing.scad": {"slice": {"time_s": 600, "filament_g": 3.2, "features": ["x"]},
                         "mesh": {"size_mm": [20, 20, 20], "min_wall_mm": 1.5}},
    }))

    def run():
        result = runner.invoke(cli, ["--base-path", "projects", "gallery", "-j", "1"])
        assert result.exit_code == 0, result.output
        return json.loads((tmp_path / "_site/manifest.json").read_text())

    return run, box


def test_manifest_lists_rendered_models_with_print_stats(built, tmp_path):
    run, box = built
    manifest = run()
    assert [m["name"] for m in manifest["models"]] == ["p__thing"]
    m = manifest["models"][0]
    assert (m["title"], m["description"]) == ("A thing", "It is a box.")
    assert m["mesh"] == "models/p__thing.drc" and m["stl"] == "models/p__thing.stl"
    assert m["preview"] == "previews/p__thing.png"
    assert m["triangles"] == len(box.faces)
    assert m["print"] == {"time_s": 600, "filament_g": 3.2, "size_mm": [20, 20, 20], "min_wall_mm": 1.5}
    assert m["source"] == "https://github.com/me/cad/blob/main/projects/p/thing.scad"
    assert (tmp_path / "_site/index.html").exists() and (tmp_path / "_site/.nojekyll").exists()


def test_draco_mesh_round_trips_within_quantization(built, tmp_path):
    run, box = built
    m = run()["models"][0]
    drc = (tmp_path / "_site" / m["mesh"]).read_bytes()
    assert m["mesh_bytes"] == len(drc)
    decoded = DracoPy.decode(drc)
    assert len(decoded.faces) == len(box.faces)
    pts = np.asarray(decoded.points)
    # 16-bit quantization over a 20 mm part: well under a micron
    assert np.abs(pts.min(axis=0) - box.bounds[0]).max() < 1e-3
    assert np.abs(pts.max(axis=0) - box.bounds[1]).max() < 1e-3


def test_download_is_a_binary_stl_of_the_same_triangles(built, tmp_path):
    run, box = built
    m = run()["models"][0]
    stl = tmp_path / "_site" / m["stl"]
    assert not stl.read_bytes()[:5] == b"solid"
    assert stl.stat().st_size == 84 + 50 * len(box.faces) == m["stl_bytes"]
    assert np.allclose(trimesh.load_mesh(stl).bounds, box.bounds, atol=1e-5)


def test_rebuild_reuses_cached_meshes(built, tmp_path, monkeypatch):
    run, _ = built
    first = run()
    import DracoPy as draco_mod

    monkeypatch.setattr(draco_mod, "encode", lambda *a, **k: pytest.fail("re-encoded a cached mesh"))
    second = run()
    assert second["models"][0]["mesh_bytes"] == first["models"][0]["mesh_bytes"]
    # The site is published as-is: no cache stamps or temp files in it
    assert [p.name for p in (tmp_path / "_site").rglob(".*")] == [".nojekyll"]


def test_print_stats_picks_viewer_fields():
    snap = {"a/b.scad": {"slice": {"time_s": 1, "layers": 2, "features": []}, "mesh": {"bodies": 2, "triangles": 9}}}
    assert print_stats(snap, "a/b.scad") == {"time_s": 1, "layers": 2, "bodies": 2}
    assert print_stats(snap, "missing.scad") == {}


def test_metadata_falls_back_to_file_name(tmp_path):
    f = tmp_path / "my_part.scad"
    f.write_text("cube(1);\n")
    assert extract_model_metadata(f) == ("My Part", "")
