"""The mmap STL reader matches trimesh's loader exactly."""

import numpy as np
import pytest
import trimesh

from scripts import stl


def mesh():
    m = trimesh.creation.icosphere(subdivisions=2, radius=7.3)
    m.apply_translation((1 / 3, -2.5, 1e-7))  # long decimals and a tiny exponent
    return m


def assert_same_as_trimesh(path):
    expected = trimesh.load_mesh(path, process=False).triangles
    assert np.array_equal(stl.read_triangles(path), expected)
    a, b = trimesh.load_mesh(path), stl.load_mesh(path)
    assert np.array_equal(a.vertices, b.vertices) and np.array_equal(a.faces, b.faces)
    assert np.array_equal(a.face_normals, b.face_normals)


@pytest.mark.parametrize("file_type", ["stl", "stl_ascii"])
def test_reads_binary_and_ascii_like_trimesh(tmp_path, file_type):
    path = tmp_path / "m.stl"
    mesh().export(path, file_type=file_type)
    assert_same_as_trimesh(path)


def test_reads_openscad_style_ascii(tmp_path):
    triangles = mesh().triangles
    lines = ["solid OpenSCAD_Model"]
    for tri in triangles:
        lines += ["  facet normal 0 0 1", "    outer loop"]
        lines += [f"      vertex {x!r} {y!r} {z!r}" for x, y, z in tri.tolist()]
        lines += ["    endloop", "  endfacet"]
    lines.append("endsolid OpenSCAD_Model")
    path = tmp_path / "m.stl"
    path.write_text("\n".join(lines) + "\n")
    assert np.array_equal(stl.read_triangles(path), triangles)  # exact: repr round-trips
    assert_same_as_trimesh(path)


def test_binary_header_starting_with_solid_is_still_binary(tmp_path):
    path = tmp_path / "m.stl"
    mesh().export(path, file_type="stl")
    data = bytearray(path.read_bytes())
    data[:5] = b"solid"
    path.write_bytes(bytes(data))
    assert np.array_equal(stl.read_triangles(path), mesh().triangles.astype(np.float32))


def test_unusual_ascii_layout_falls_back_to_trimesh(tmp_path, monkeypatch):
    # Two solids in one file: the token layout check fails, trimesh reads it
    path = tmp_path / "m.stl"
    text = trimesh.exchange.stl.export_stl_ascii(mesh())
    path.write_text(text + text.replace("solid", "solid second", 1))
    assert stl._parse_ascii(path.read_bytes()) is None
    assert len(stl.read_triangles(path)) == len(trimesh.load_mesh(path, process=False).faces)


def test_empty_files(tmp_path):
    empty = tmp_path / "empty.stl"
    empty.write_bytes(b"")
    assert stl.read_triangles(empty).shape == (0, 3, 3)
    no_facets = tmp_path / "none.stl"
    no_facets.write_text("solid nothing\nendsolid nothing\n")
    assert stl.read_triangles(no_facets).shape == (0, 3, 3)
