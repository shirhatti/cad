"""Line art -> bas-relief heightmap (scripts/relief.py)."""

import numpy as np

import pytest

from scripts.relief import ReliefConfig, Zone, constants_scad, encode, inflate, main, silhouette, zone_lift, zone_masks


def ring(size=60, r_out=25, r_in=None, width=2):
    """A drawn circle (True = ink), optionally with a second one inside."""
    yy, xx = np.mgrid[:size, :size]
    d = np.hypot(yy - size / 2, xx - size / 2)
    ink = np.abs(d - r_out) < width / 2
    if r_in:
        ink |= np.abs(d - r_in) < width / 2
    return ink


def test_inflate_is_zero_outside_and_peaks_in_the_middle():
    mask = np.zeros((41, 41), bool)
    mask[5:36, 5:36] = True
    u = inflate(mask)
    assert (u[~mask] == 0).all()
    assert np.unravel_index(u.argmax(), u.shape) == (20, 20)
    assert np.allclose(u, u.T) and np.allclose(u, u[::-1])  # symmetric square


def test_inflate_wider_regions_are_taller():
    narrow, wide = np.zeros((40, 80), bool), np.zeros((40, 80), bool)
    narrow[15:25, 5:75] = True
    wide[5:35, 5:75] = True
    assert inflate(wide).max() > 2 * inflate(narrow).max()


def test_silhouette_fills_the_outline_and_drops_specks():
    ink = ring()
    ink[2, 2] = ink[3, 2] = True  # a stray speck near the corner
    sil = silhouette(ink)
    assert sil[30, 30]  # inside the circle, though it's white paper
    assert not sil[0, 0] and not sil[2, 2]
    assert 0.8 < sil.sum() / (np.pi * 25**2) < 1.2


def test_zone_masks_pick_regions_mostly_inside_an_ellipse():
    ink = ring(r_in=10)
    regions = silhouette(ink) & ~ink  # the inner disc and the annulus
    crop = (0, 0, 1.0, 0)  # source pixels == heightmap pixels
    m = zone_masks(regions, crop, {"centre": Zone(1.0, [(30, 30, 12, 12)]), "none": Zone(1.0, [(5, 5, 3, 3)])})
    assert m["centre"][30, 30] and not m["centre"][30, 50]  # disc in, annulus out
    assert not m["none"].any()


def test_zone_lift_heights_and_merging():
    a = np.zeros((40, 60), bool)
    b = np.zeros((40, 60), bool)
    a[10:30, 5:30] = True
    b[10:30, 30:55] = True  # touches a
    zones = {"a": Zone(2.0, []), "b": Zone(2.0, []), "back": Zone(-1.0, [])}
    back = np.zeros((40, 60), bool)
    lift = zone_lift({"a": a, "b": b, "back": back}, zones, blend_px=2)
    assert np.isclose(lift[20, 15], 2.0) and np.isclose(lift[20, 45], 2.0)
    assert np.isclose(lift[20, 30], 2.0)  # equal-height zones merge: no dip at the seam
    assert lift[0, 0] == 0

    pushed = zone_lift({"back": a}, {"back": Zone(-1.5, [])}, blend_px=2)
    assert np.isclose(pushed[20, 15], -1.5)


def test_encode_and_constants():
    sil = np.zeros((5, 6), bool)
    sil[1:4, 1:5] = True
    relief = np.where(sil, np.linspace(0, 4, 30).reshape(5, 6), 0)
    png, rmax = encode(relief, sil)
    assert png.dtype == np.uint8 and (png[~sil] == 0).all() and (png[sil] >= 1).all()
    assert png[sil].max() == 255 and rmax == relief[sil].max()
    text = constants_scad("bird", png, rmax, 150)
    assert "bird_heightmap.png" in text
    assert "HEIGHTMAP_W = 6;" in text and "HEIGHTMAP_FIGURE_H = 3;" in text


def test_main_runs_builders_after_configs_and_validates_names(monkeypatch, tmp_path, capsys):
    ran = []
    monkeypatch.setattr("scripts.relief.build", lambda cfg, debug: ran.append((cfg.name, debug)))
    cfgs = [ReliefConfig(name=n, source=tmp_path / f"{n}.png", out_dir=tmp_path) for n in ("a", "b")]
    builders = {"om": lambda debug: ran.append(("om", debug))}

    main(cfgs, "test", [], builders)
    assert [n for n, _ in ran] == ["a", "b", "om"]

    ran.clear()
    main(cfgs, "test", ["om", "a", "--debug", str(tmp_path)], builders)
    assert ran == [("a", tmp_path / "a"), ("om", tmp_path / "om")]  # declared order, not argv order

    with pytest.raises(SystemExit):
        main(cfgs, "test", ["nope"], builders)
    assert "unknown relief(s): nope" in capsys.readouterr().err
