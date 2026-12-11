"""
The three.js model viewer: the static gallery site (`scad-tools gallery`,
deployed to GitHub Pages) and the manifest it reads, which the dev server
(`scad-tools dev`, scripts/dev.py) also serves live.

For the hosted gallery each model ships as:
- a Draco-compressed mesh (models/<name>.drc) for the viewer: indexed,
  16-bit quantized (~3 um on a 200 mm part), ~1 MB for an 800k-triangle
  relief whose ASCII STL is 190 MB;
- a binary STL (models/<name>.stl) for download: what a slicer loads (they
  work in float32 anyway), 5x smaller than the ASCII build artifact.
"""

import datetime
import hashlib
import json
import multiprocessing
import os
import shutil
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import click

from scripts import local_cache

DRACO_QUANTIZATION_BITS = 16
DRACO_COMPRESSION_LEVEL = 7
# Bump when encode_viewer_mesh's output changes for the same STL
VIEWER_MESH_VERSION = "1"
SNAPSHOT_FILE = Path("print-metrics.json")

# print-metrics.json fields shown in the viewer's info panel
PRINT_STATS = {
    "slice": ("time_s", "filament_g", "layers", "supports", "settings"),
    "mesh": ("size_mm", "volume_cm3", "min_wall_mm", "bodies"),
}


def humanize_name(name: str) -> str:
    """Turn a basename like 'apple_tv_retention_bracket' into 'Apple Tv Retention Bracket'."""
    return name.replace("_", " ").strip().title()


def extract_model_metadata(scad_file: Path) -> tuple[str, str]:
    """
    Extract a display title and short description from a .scad file's header comment.

    The first non-empty leading '//' comment line becomes the title. The first
    paragraph after it (until a blank comment line) becomes the description.
    Customizer directive comments (e.g. 'preview[...]') are ignored. Falls back
    to a humanized file name when no header comment is present.
    """
    title = None
    desc_lines: list[str] = []
    seen_title = False

    for line in scad_file.read_text().splitlines():
        stripped = line.strip()
        if stripped.startswith("//"):
            text = stripped[2:].strip()
            if text.startswith("preview[") or text.startswith("["):
                continue
            if not text:
                # Blank comment line: ends the description paragraph once started
                if seen_title and desc_lines:
                    break
                continue
            if title is None:
                title = text
                seen_title = True
            else:
                desc_lines.append(text)
        elif not stripped:
            continue
        else:
            # Hit code (or a block comment) — header is done
            break

    if not title:
        title = humanize_name(scad_file.stem)
    return title, " ".join(desc_lines)


def model_entry(scad_file: Path, base_path: Path) -> dict:
    """Manifest fields that come from the source alone."""
    from scripts.scad_tools import get_output_name

    rel_path = scad_file.relative_to(base_path)
    title, description = extract_model_metadata(scad_file)
    entry = {
        "name": get_output_name(scad_file, base_path),
        "title": title,
        "description": description,
        "project": str(rel_path.parent),
        "model": scad_file.stem,
    }
    repo = os.environ.get("GITHUB_REPOSITORY")
    if repo:
        ref = os.environ.get("GITHUB_REF_NAME", "main")
        entry["source"] = f"https://github.com/{repo}/blob/{ref}/{base_path}/{rel_path}"
    return entry


def print_stats(snapshot: dict, rel_path: str) -> dict:
    """The viewer's print stats for one model from a print-metrics.json snapshot."""
    model = snapshot.get(rel_path, {})
    stats = {}
    for stage, keys in PRINT_STATS.items():
        for key in keys:
            if model.get(stage, {}).get(key) is not None:
                stats[key] = model[stage][key]
    return stats


def load_snapshot(path: Path = SNAPSHOT_FILE) -> dict:
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return {}


def encode_viewer_mesh(stl: Path, drc_out: Path, stl_out: Path) -> dict:
    """
    Write the viewer's Draco mesh and the downloadable binary STL for one
    model; returns {"triangles", "size_mm"}. Cached by the STL's content.
    """
    from scripts.scad_tools import compute_file_hash

    reader = hashlib.sha256((Path(__file__).parent / "stl.py").read_bytes()).hexdigest()[:8]
    key = f"{VIEWER_MESH_VERSION}-{DRACO_QUANTIZATION_BITS}-{reader}-{compute_file_hash(stl)[:24]}"
    if local_cache.restore("viewer", key, {"mesh.drc": drc_out, "mesh.stl": stl_out, "info.json": drc_out.with_suffix(".json")}, stamp_outputs=False):
        info_path = drc_out.with_suffix(".json")
        info = json.loads(info_path.read_text())
        info_path.unlink()
        return info

    import DracoPy
    import numpy as np
    import trimesh

    from scripts.stl import load_mesh

    # Exactly the triangles OpenSCAD wrote, for the download...
    soup = load_mesh(stl, process=False)
    soup.export(stl_out, file_type="stl")  # binary
    # ...and merged into an indexed mesh, which Draco needs for connectivity
    mesh = trimesh.Trimesh(soup.vertices, soup.faces, process=True)
    drc_out.write_bytes(
        DracoPy.encode(
            mesh.vertices.astype(np.float32),
            mesh.faces.astype(np.uint32),
            quantization_bits=DRACO_QUANTIZATION_BITS,
            compression_level=DRACO_COMPRESSION_LEVEL,
        )
    )
    info = {
        "triangles": int(len(soup.faces)),
        "size_mm": [round(float(v), 2) for v in soup.extents],
    }
    with tempfile.TemporaryDirectory() as tmp:
        info_path = Path(tmp) / "info.json"
        info_path.write_text(json.dumps(info))
        local_cache.put("viewer", key, {"mesh.drc": drc_out, "mesh.stl": stl_out, "info.json": info_path}, stamp_outputs=False)
    return info


def _encode_job(args: tuple[Path, Path, Path]) -> dict:
    return encode_viewer_mesh(*args)


def build_gallery(base_path: Path, artifacts_dir: Path, site_src: Path, output_dir: Path, jobs: int) -> dict:
    """Build the static site into output_dir; returns its manifest."""
    from scripts.scad_tools import find_scad_files, get_output_name
    from scripts.snapshot import model_rel_path

    if output_dir.exists():
        shutil.rmtree(output_dir)
    output_dir.mkdir(parents=True)

    # Static frontend (index.html, app.js, style.css, …)
    for item in site_src.iterdir():
        if item.is_file():
            shutil.copy(item, output_dir / item.name)
        elif item.is_dir():
            shutil.copytree(item, output_dir / item.name)

    models_out = output_dir / "models"
    previews_out = output_dir / "previews"
    models_out.mkdir()
    previews_out.mkdir()

    snapshot = load_snapshot()
    entries, jobs_args = [], []
    for scad_file in find_scad_files(base_path):
        out_name = get_output_name(scad_file, base_path)
        stl = artifacts_dir / "stl" / f"{out_name}.stl"
        if not stl.exists():
            continue  # only include models that actually rendered
        entry = model_entry(scad_file, base_path)
        entry["mesh"] = f"models/{out_name}.drc"
        entry["stl"] = f"models/{out_name}.stl"
        png = artifacts_dir / "preview" / f"{out_name}.png"
        if png.exists():
            shutil.copy(png, previews_out / png.name)
            entry["preview"] = f"previews/{png.name}"
        stats = print_stats(snapshot, model_rel_path(out_name))
        if stats:
            entry["print"] = stats
        entries.append(entry)
        jobs_args.append((stl, models_out / f"{out_name}.drc", models_out / f"{out_name}.stl"))

    if len(jobs_args) > 1 and jobs > 1:
        ctx = multiprocessing.get_context("spawn")
        with ProcessPoolExecutor(max_workers=min(jobs, len(jobs_args)), mp_context=ctx) as pool:
            infos = list(pool.map(_encode_job, jobs_args))
    else:
        infos = [_encode_job(a) for a in jobs_args]

    for entry, info, (_, drc, stl_out) in zip(entries, infos, jobs_args):
        entry.update(info)
        entry["mesh_bytes"] = drc.stat().st_size
        entry["stl_bytes"] = stl_out.stat().st_size

    manifest = {
        "generated": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "repo": os.environ.get("GITHUB_REPOSITORY"),
        "models": entries,
    }
    (output_dir / "manifest.json").write_text(json.dumps(manifest, indent=2))
    # A .nojekyll file keeps GitHub Pages from mangling the static assets
    (output_dir / ".nojekyll").write_text("")
    return manifest


@click.command()
@click.option(
    "--artifacts-dir",
    type=click.Path(path_type=Path),
    default=Path("artifacts"),
    help="Directory containing rendered stl/ and preview/ output",
)
@click.option(
    "--site-src",
    type=click.Path(path_type=Path),
    default=Path("site"),
    help="Static frontend template directory",
)
@click.option(
    "--output-dir",
    type=click.Path(path_type=Path),
    default=Path("_site"),
    help="Output directory for the built site (Pages artifact root)",
)
@click.option(
    "--jobs", "-j",
    type=click.IntRange(min=1),
    default=lambda: os.cpu_count() or 1,
    show_default="CPU count",
    help="Number of models to encode in parallel",
)
@click.pass_context
def gallery(ctx: click.Context, artifacts_dir: Path, site_src: Path, output_dir: Path, jobs: int) -> None:
    """Build the static three.js gallery site from rendered artifacts.

    Copies the frontend template, a Draco mesh + binary STL per rendered
    model, previews, and a generated manifest.json (with print stats from
    print-metrics.json) into the output directory, ready to deploy to GitHub
    Pages. Run `scad-tools render` first to populate the artifacts directory.
    """
    if not site_src.exists():
        raise click.ClickException(f"Site template not found: {site_src}")
    manifest = build_gallery(ctx.obj["base_path"], artifacts_dir, site_src, output_dir, jobs)

    count = len(manifest["models"])
    mesh_mb = sum(m["mesh_bytes"] for m in manifest["models"]) / 1e6
    click.secho(f"✓ Built gallery with {count} model(s) -> {output_dir} ({mesh_mb:.1f} MB of meshes)", fg="green")
    if count == 0:
        click.secho("  (no STL artifacts found — run 'scad-tools render' first)", fg="yellow")
