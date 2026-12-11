"""Local content-addressed cache: renders, mesh metrics, and the store itself."""

import json
import os
import time

import pytest
import trimesh

from scripts import local_cache
from scripts.scad_tools import cli


@pytest.fixture(autouse=True)
def no_ghcr(monkeypatch):
    monkeypatch.delenv("GITHUB_REPOSITORY", raising=False)


def test_put_then_restore_round_trips(tmp_path):
    src = tmp_path / "a.txt"
    src.write_text("hello")
    assert local_cache.put("k", "key1", {"a.txt": src})
    dest = tmp_path / "out" / "a.txt"
    assert local_cache.restore("k", "key1", {"a.txt": dest})
    assert dest.read_text() == "hello"


def test_restore_misses_unless_every_file_is_cached(tmp_path):
    src = tmp_path / "a.stl"
    src.write_text("stl")
    local_cache.put("renders", "k", {"a.stl": src})
    outputs = {"a.stl": tmp_path / "o.stl", "a.png": tmp_path / "o.png"}
    assert not local_cache.restore("renders", "k", outputs)
    assert not (tmp_path / "o.stl").exists()


def test_put_merges_into_an_existing_entry(tmp_path):
    (tmp_path / "a").write_text("1")
    (tmp_path / "b").write_text("2")
    local_cache.put("k", "key", {"a": tmp_path / "a"})
    local_cache.put("k", "key", {"b": tmp_path / "b"})
    assert local_cache.get("k", "key", ["a", "b"]) is not None


def test_restore_skips_an_output_that_already_holds_the_entry(tmp_path):
    src = tmp_path / "a.stl"
    src.write_text("mesh")
    local_cache.put("renders", "k", {"a.stl": src})  # stamps src as holding k
    t = 1_000_000_000
    os.utime(src, (t, t))  # touched after the stamp: it no longer vouches for src
    assert local_cache.restore("renders", "k", {"a.stl": src})
    mtime = src.stat().st_mtime_ns
    assert local_cache.restore("renders", "k", {"a.stl": src})
    assert src.stat().st_mtime_ns == mtime  # stamped and unchanged: not copied again

    src.write_text("edited by hand")
    assert local_cache.restore("renders", "k", {"a.stl": src})
    assert src.read_text() == "mesh"  # a changed file is restored


def test_skip_cache_disables_it(tmp_path, monkeypatch):
    monkeypatch.setenv("SKIP_CACHE", "1")
    (tmp_path / "a").write_text("1")
    assert not local_cache.put("k", "key", {"a": tmp_path / "a"})
    assert local_cache.get("k", "key", ["a"]) is None


def test_off_in_ci_unless_a_root_is_set(monkeypatch):
    monkeypatch.setenv("CI", "true")
    assert local_cache.cache_root() is not None  # the fixture sets SCAD_TOOLS_CACHE
    monkeypatch.delenv("SCAD_TOOLS_CACHE")
    assert local_cache.cache_root() is None


def test_trim_evicts_least_recently_used(tmp_path):
    for i in range(3):
        f = tmp_path / f"f{i}"
        f.write_bytes(b"x" * 1000)
        local_cache.put("k", f"key{i}", {"f": f})
        entry = local_cache.get("k", f"key{i}", ["f"])
        t = time.time() - 100 + i  # key0 oldest
        os.utime(entry, (t, t))
    local_cache.get("k", "key0", ["f"])  # a hit makes key0 the newest
    freed = local_cache.trim(limit=2500)
    assert freed == 1000
    assert local_cache.get("k", "key1", ["f"]) is None
    assert local_cache.get("k", "key0", ["f"]) and local_cache.get("k", "key2", ["f"])


# --- render ---------------------------------------------------------------


def counting_openscad(fake_openscad, tmp_path):
    """A fake OpenSCAD that writes its outputs and logs each render call."""
    calls = tmp_path / "calls"
    return fake_openscad(f'echo "$out" >> {calls}; echo data > "$out"'), calls


def render(runner, tmp_path, openscad):
    return runner.invoke(
        cli,
        ["--base-path", str(tmp_path / "projects"), "render",
         "--output-dir", str(tmp_path / "artifacts"), "-j", "1", "--openscad", openscad],
    )


def test_render_is_a_cache_hit_until_an_include_changes(runner, tmp_path, write, fake_openscad):
    write("projects/proj/model.scad", "include <dims_constants.scad>\ncube(w);\n")
    dims = write("projects/proj/dims_constants.scad", "w = 1;\n")
    openscad, calls = counting_openscad(fake_openscad, tmp_path)

    assert render(runner, tmp_path, openscad).exit_code == 0
    assert len(calls.read_text().splitlines()) == 2  # STL + preview

    (tmp_path / "artifacts").rename(tmp_path / "old-artifacts")
    result = render(runner, tmp_path, openscad)
    assert result.exit_code == 0 and "local cache hit" in result.output
    assert len(calls.read_text().splitlines()) == 2  # nothing re-rendered
    assert (tmp_path / "artifacts/stl/proj__model.stl").read_text() == "data\n"
    assert (tmp_path / "artifacts/preview/proj__model.png").exists()

    dims.write_text("w = 2;\n")
    result = render(runner, tmp_path, openscad)
    assert "local cache hit" not in result.output
    assert len(calls.read_text().splitlines()) == 4


def test_render_leaves_no_temp_files(runner, tmp_path, write, fake_openscad):
    write("projects/proj/model.scad", "cube(1);\n")
    openscad, _ = counting_openscad(fake_openscad, tmp_path)
    render(runner, tmp_path, openscad)
    # Only the restore stamps (see local_cache.stamp), no temp outputs
    leftovers = sorted(p.name for p in (tmp_path / "artifacts").rglob(".*"))
    assert leftovers == [".proj__model.png.key", ".proj__model.stl.key"]


# --- mesh -----------------------------------------------------------------


def test_mesh_metrics_are_cached_by_stl_content(runner, tmp_path, write, monkeypatch):
    from scripts import scad_tools

    write("projects/proj/model.scad", "cube(1);\n")
    stl = tmp_path / "artifacts/stl/proj__model.stl"
    stl.parent.mkdir(parents=True)
    trimesh.creation.box(extents=(10, 10, 10)).export(stl)

    calls = []
    real = scad_tools.mesh_metrics
    monkeypatch.setattr(scad_tools, "mesh_metrics", lambda *a: calls.append(a) or real(*a))
    args = ["--base-path", str(tmp_path / "projects"), "mesh", "--output-dir", str(tmp_path / "artifacts"), "-j", "1"]

    first = runner.invoke(cli, args)
    assert first.exit_code == 0, first.output
    second = runner.invoke(cli, args)
    assert second.exit_code == 0 and "(cached)" in second.output
    assert len(calls) == 1
    written = json.loads((tmp_path / "artifacts/metrics/proj__model.mesh.json").read_text())
    assert written["size_mm"] == [10, 10, 10]

    trimesh.creation.box(extents=(10, 10, 20)).export(stl)
    third = runner.invoke(cli, args)
    assert "(cached)" not in third.output and len(calls) == 2
