"""`scad-tools dev`: incremental re-render on save, cancellation, and the live viewer endpoints."""

import json
import threading
import time
import urllib.request

import pytest

from scripts.dev import DevServer, changed_files, snapshot_files


@pytest.fixture
def project(write):
    """Two models sharing a constants file, one of them with a unit test."""
    write("projects/p/dims_constants.scad", "w = 1;\n")
    write("projects/p/a.scad", "include <dims_constants.scad>\ncube(w);\n")
    write("projects/p/b.scad", "cube(2);\n")
    write("projects/p/a_test.scad", "include <dims_constants.scad>\nassert(w > 0);\n")


def make_server(tmp_path, openscad, **kwargs) -> DevServer:
    kwargs.setdefault("previews", False)
    return DevServer(
        tmp_path / "projects", tmp_path / "out", openscad, jobs=2, echo=lambda *_: None, **kwargs
    )


@pytest.fixture
def running(tmp_path):
    servers = []

    def _start(openscad, **kwargs) -> DevServer:
        server = make_server(tmp_path, openscad, **kwargs)
        server.start()
        servers.append(server)
        assert server.wait_idle(10)
        return server

    yield _start
    for s in servers:
        s.stop()


def test_affected_follows_includes(tmp_path, project, fake_openscad):
    server = make_server(tmp_path, fake_openscad("true"))
    server.discover()
    dims = (tmp_path / "projects/p/dims_constants.scad").resolve()
    models, tests = server.affected({dims})
    assert sorted(models) == ["p__a"] and tests == ["p/a_test.scad"]
    models, tests = server.affected({(tmp_path / "projects/p/b.scad").resolve()})
    assert models == ["p__b"] and tests == []


def test_deleting_an_include_still_counts_against_its_users(tmp_path, project, fake_openscad):
    server = make_server(tmp_path, fake_openscad("true"))
    server.discover()
    old_deps = dict(server._deps)
    dims = tmp_path / "projects/p/dims_constants.scad"
    dims.unlink()
    server.discover()
    assert server.affected({dims.resolve()}, old_deps)[0] == ["p__a"]


def test_snapshot_diff_sees_edits_additions_and_deletions(tmp_path, write):
    a = write("projects/x/a.scad", "1")
    before = snapshot_files(tmp_path / "projects")
    a.write_text("22")
    b = write("projects/x/b.scad", "2")
    write("projects/x/.hidden/c.scad", "3")  # ignored
    after = snapshot_files(tmp_path / "projects")
    assert changed_files(before, after) == {a.resolve(), b.resolve()}


def test_renders_every_model_and_runs_tests_on_start(tmp_path, project, fake_openscad, running):
    server = running(fake_openscad('echo mesh > "$out"'))
    assert {n: m.status for n, m in server.models.items()} == {"p__a": "ok", "p__b": "ok"}
    assert (tmp_path / "out/stl/p__a.stl").read_text() == "mesh\n"
    assert server.tests["p/a_test.scad"].status == "pass"


def test_edit_rerenders_only_affected_and_undo_is_cached(tmp_path, project, fake_openscad, running):
    calls = tmp_path / "calls"
    server = running(fake_openscad(f'case "$out" in *.stl) echo "$out" >> {calls}; echo mesh > "$out";; esac'))
    first = {n: m.version for n, m in server.models.items()}
    assert len(calls.read_text().splitlines()) == 2

    b = tmp_path / "projects/p/b.scad"
    b.write_text("cube(3);\n")
    server.on_change({b.resolve()})
    assert server.wait_idle(10)
    assert server.models["p__a"].version == first["p__a"]  # untouched
    assert server.models["p__b"].version != first["p__b"]
    assert len(calls.read_text().splitlines()) == 3

    b.write_text("cube(2);\n")  # undo: a content hash the cache has seen
    server.on_change({b.resolve()})
    assert server.wait_idle(10)
    assert server.models["p__b"].version == first["p__b"] and server.models["p__b"].cached
    assert len(calls.read_text().splitlines()) == 3


def test_render_errors_are_reported(tmp_path, project, fake_openscad, running):
    server = running(fake_openscad('case "$out" in *.stl) echo "ERROR: Parser error in file b.scad, line 1" >&2; exit 1;; esac'))
    m = server.models["p__b"]
    assert m.status == "error"
    assert m.diagnostics == ["ERROR: Parser error in file b.scad, line 1"]
    assert not (tmp_path / "out/stl/p__b.stl").exists()


def test_failing_test_is_reported(tmp_path, project, fake_openscad, running):
    # Tests evaluate to CSG on /dev/null; renders write a real file
    server = running(fake_openscad('case "$out" in /dev/null) echo "WARNING: assert failed" >&2;; *) echo x > "$out";; esac'))
    t = server.tests["p/a_test.scad"]
    assert t.status == "fail" and t.problems == ["WARNING: assert failed"]


def test_a_newer_save_kills_the_stale_render(tmp_path, project, fake_openscad):
    # The first render hangs until killed; the second, after a save, is quick.
    # Only a kill gets the model to "ok" in time, and only the second render's
    # output may be kept.
    slow = tmp_path / "slow"
    slow.write_text("")
    openscad = fake_openscad(
        f'case "$out" in *.stl) if [ -f {slow} ]; then sleep 30; echo stale > "$out"; '
        f'else echo fresh > "$out"; fi;; esac'
    )
    server = make_server(tmp_path, openscad, only=[tmp_path / "projects/p/b.scad"], run_tests=False)
    server.discover()
    for _ in range(2):
        t = threading.Thread(target=server._worker, daemon=True)
        t.start()
        server._threads.append(t)
    try:
        server.invalidate(["p__b"], [])
        deadline = time.monotonic() + 5
        while "p__b" not in server._procs and time.monotonic() < deadline:
            time.sleep(0.02)
        stale = server._procs["p__b"]
        slow.unlink()
        b = tmp_path / "projects/p/b.scad"
        b.write_text("cube(4);\n")
        server.on_change({b.resolve()})
        assert server.wait_idle(10)
        assert stale.poll() is not None  # killed, not left running
        assert server.models["p__b"].status == "ok"
        assert (tmp_path / "out/stl/p__b.stl").read_text() == "fresh\n"
    finally:
        server.stop()


def test_previews_wait_for_a_quiet_moment(tmp_path, project, fake_openscad, monkeypatch):
    from scripts import dev

    monkeypatch.setattr(dev, "PREVIEW_QUIET_S", 0.3)
    server = make_server(tmp_path, fake_openscad('echo x > "$out"'), previews=True, run_tests=False)
    server.start()
    try:
        assert server.wait_idle(10)
        assert server._parked == {"p__a", "p__b"}  # meshes done, thumbnails held back
        server.release_previews()
        assert server._parked  # not quiet for long enough yet
        time.sleep(0.35)
        server.release_previews()
        assert server.wait_idle(10)
        assert (tmp_path / "out/preview/p__a.png").exists()
        assert server.models["p__a"].preview
    finally:
        server.stop()


def test_http_serves_manifest_meshes_and_events(tmp_path, project, fake_openscad, running):
    site = tmp_path / "site"
    site.mkdir()
    (site / "index.html").write_text("<html>viewer</html>")
    server = running(fake_openscad('echo mesh > "$out"'), site_dir=site)
    httpd = server.http_server("127.0.0.1", 0)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    base = f"http://127.0.0.1:{httpd.server_address[1]}"
    try:
        manifest = json.load(urllib.request.urlopen(f"{base}/manifest.json"))
        assert manifest["dev"] is True
        a = next(m for m in manifest["models"] if m["name"] == "p__a")
        assert a["status"] == "ok" and a["stl"].startswith("models/p__a.stl?v=")
        assert manifest["tests"][0]["status"] == "pass"
        assert urllib.request.urlopen(f"{base}/{a['stl']}").read() == b"mesh\n"
        assert b"viewer" in urllib.request.urlopen(f"{base}/").read()

        stream = urllib.request.urlopen(f"{base}/events")
        time.sleep(0.2)  # let the handler subscribe
        server.events.send({"type": "manifest"})
        assert stream.readline() == b'data: {"type": "manifest"}\n'
    finally:
        httpd.shutdown()
