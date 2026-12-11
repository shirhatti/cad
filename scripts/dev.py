"""
`scad-tools dev`: the edit -> see loop.

A file watcher, an incremental renderer, and the three.js viewer in one
process. On every save it works out which models and tests the file feeds
(through include/use and surface()/import() data files), and only those are
redone:

- the affected models are re-rendered to binary STL (the viewer's format;
  5x smaller than ASCII), with any in-flight render of the same model
  killed first, so the latest save always wins;
- their unit tests and Customizer lint run alongside;
- the viewer is told over Server-Sent Events and swaps the mesh in place,
  keeping the camera, or shows the OpenSCAD errors over the last good mesh.

Results go through the local content-addressed cache (scripts/local_cache.py),
so undoing an edit, or restarting the server, is instant. PNG thumbnails are
rendered last, at low priority, so they never delay a mesh.

Everything stays in memory and under artifacts/dev/; the real build artifacts
(`scad-tools render`, ASCII STL + preview) are untouched.
"""

import heapq
import itertools
import json
import os
import queue
import signal
import subprocess
import threading
import time
import webbrowser
from dataclasses import dataclass, field
from http import HTTPStatus
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote, urlparse

import click

from scripts import local_cache

POLL_INTERVAL_S = 0.05
# Thumbnails wait until nothing has changed for this long (see release_previews)
PREVIEW_QUIET_S = 3.0
SSE_KEEPALIVE_S = 15
PRIORITY = {"stl": 0, "test": 1, "lint": 1, "png": 2}


@dataclass
class ModelState:
    scad: Path
    name: str
    status: str = "pending"  # pending | rendering | ok | error
    version: str = ""  # render cache key of the STL being served
    seconds: float | None = None
    cached: bool = False
    diagnostics: list[str] = field(default_factory=list)
    lint: list[str] = field(default_factory=list)
    preview: str = ""  # cache key of the PNG being served
    generation: int = 0  # bumped on every change; stale results are dropped


@dataclass
class TestState:
    scad: Path
    name: str
    status: str = "pending"  # pending | running | pass | fail
    problems: list[str] = field(default_factory=list)
    seconds: float | None = None


class Broadcaster:
    """Fan-out of JSON events to every connected SSE client."""

    def __init__(self) -> None:
        self._clients: set[queue.Queue] = set()
        self._lock = threading.Lock()

    def subscribe(self) -> queue.Queue:
        q: queue.Queue = queue.Queue()
        with self._lock:
            self._clients.add(q)
        return q

    def unsubscribe(self, q: queue.Queue) -> None:
        with self._lock:
            self._clients.discard(q)

    def send(self, event: dict) -> None:
        data = json.dumps(event)
        with self._lock:
            for q in self._clients:
                q.put(data)


def snapshot_files(base_path: Path) -> dict[Path, tuple[int, int]]:
    """(mtime_ns, size) for every non-hidden file under base_path."""
    out = {}
    for path in base_path.rglob("*"):
        if any(part.startswith(".") for part in path.relative_to(base_path).parts):
            continue
        try:
            st = path.stat()
        except OSError:
            continue
        if path.is_file():
            out[path.resolve()] = (st.st_mtime_ns, st.st_size)
    return out


def changed_files(before: dict, after: dict) -> set[Path]:
    """Files added, removed, or modified between two snapshots."""
    return {p for p in before.keys() | after.keys() if before.get(p) != after.get(p)}


class DevServer:
    """Watches base_path, keeps every model's viewer STL current, and serves the viewer."""

    def __init__(
        self,
        base_path: Path,
        out_dir: Path,
        openscad: str,
        jobs: int,
        only: list[Path] | None = None,
        site_dir: Path = Path("site"),
        run_tests: bool = True,
        previews: bool = True,
        echo=click.echo,
    ) -> None:
        self.base_path = base_path
        self.out_dir = out_dir
        self.openscad = openscad
        self.jobs = jobs
        self.only = {p.resolve() for p in only} if only else None
        self.site_dir = site_dir
        self.run_tests = run_tests
        self.previews = previews
        self.echo = echo
        self.events = Broadcaster()
        self.models: dict[str, ModelState] = {}
        self.tests: dict[str, TestState] = {}
        self._deps: dict[Path, set[Path]] = {}
        self._lock = threading.RLock()
        self._queue: list = []
        self._queued: set[tuple[str, str]] = set()
        self._seq = itertools.count()
        self._wake = threading.Condition(self._lock)
        self._procs: dict[str, subprocess.Popen] = {}
        self._png_procs: dict[str, subprocess.Popen] = {}
        self._last_change = 0.0
        self._parked: set[str] = set()  # previews waiting for a quiet moment
        self._stop = threading.Event()
        self._idle = threading.Event()
        self._busy = 0
        self._threads: list[threading.Thread] = []
        (out_dir / "stl").mkdir(parents=True, exist_ok=True)
        (out_dir / "preview").mkdir(parents=True, exist_ok=True)

    # ---- discovery -------------------------------------------------------

    def discover(self) -> None:
        """Sync the model/test tables with the files on disk and refresh deps."""
        from scripts.scad_tools import find_scad_dependencies, find_scad_files, get_output_name

        models = find_scad_files(self.base_path)
        tests = find_scad_files(self.base_path, only_tests=True)
        if self.only is not None:
            models = [m for m in models if m.resolve() in self.only]
            wanted = set()
            for m in models:
                wanted |= {m.resolve(), *find_scad_dependencies(m)}
            # Tests that share a dependency with a watched model
            tests = [t for t in tests if wanted & set(find_scad_dependencies(t))]
        with self._lock:
            names = {get_output_name(m, self.base_path): m for m in models}
            for name in list(self.models):
                if name not in names:
                    del self.models[name]
            for name, scad in names.items():
                self.models.setdefault(name, ModelState(scad=scad, name=name))
            test_names = {str(t.relative_to(self.base_path)): t for t in tests}
            for name in list(self.tests):
                if name not in test_names:
                    del self.tests[name]
            for name, scad in test_names.items():
                self.tests.setdefault(name, TestState(scad=scad, name=name))
            self._deps = {
                f.resolve(): {f.resolve(), *find_scad_dependencies(f)} for f in [*models, *tests]
            }

    def affected(self, changed: set[Path], old_deps: dict[Path, set[Path]] | None = None) -> tuple[list[str], list[str]]:
        """
        (model names, test names) whose source or dependencies changed. Pass
        the dependency graph from before the change too, so deleting (or
        un-including) a file still counts against the models that used it.
        """
        old_deps = old_deps or {}

        def hit(scad: Path) -> bool:
            key = scad.resolve()
            return bool((self._deps.get(key, set()) | old_deps.get(key, set())) & changed)

        with self._lock:
            models = [n for n, m in self.models.items() if hit(m.scad)]
            tests = [n for n, t in self.tests.items() if hit(t.scad)]
        return models, tests

    # ---- scheduling ------------------------------------------------------

    def _enqueue(self, kind: str, name: str) -> None:
        with self._lock:
            if (kind, name) in self._queued:
                return
            self._queued.add((kind, name))
            heapq.heappush(self._queue, (PRIORITY[kind], next(self._seq), kind, name))
            self._idle.clear()
            self._wake.notify()

    def invalidate(self, models: list[str], tests: list[str]) -> None:
        """Queue fresh work for changed models/tests, killing stale renders."""
        with self._lock:
            self._last_change = time.monotonic()
            for name in models:
                state = self.models.get(name)
                if state is None:
                    continue
                state.generation += 1
                for procs in (self._procs, self._png_procs):
                    proc = procs.get(name)
                    if proc and proc.poll() is None:
                        _kill(proc)
                self._enqueue("stl", name)
                self._enqueue("lint", name)
            for name in tests:
                if name in self.tests:
                    self._enqueue("test", name)

    def _worker(self) -> None:
        while not self._stop.is_set():
            with self._lock:
                while not self._queue and not self._stop.is_set():
                    if self._busy == 0:
                        self._idle.set()
                    self._wake.wait(0.5)
                if self._stop.is_set():
                    return
                _, _, kind, name = heapq.heappop(self._queue)
                self._queued.discard((kind, name))
                self._busy += 1
            try:
                {"stl": self._render_stl, "png": self._render_png, "test": self._run_test, "lint": self._lint}[kind](name)
            except Exception as e:  # keep the worker alive whatever happens
                self.echo(click.style(f"  ✗ {kind} {name}: {e}", fg="red"))
            finally:
                with self._lock:
                    self._busy -= 1
                    if not self._queue and self._busy == 0:
                        self._idle.set()

    def release_previews(self) -> None:
        """
        Queue parked previews once nothing has changed for PREVIEW_QUIET_S and
        no mesh is pending, so a thumbnail (a second full render) never
        competes with the mesh you're waiting for. Called on each watch tick.
        """
        with self._lock:
            if not self._parked or time.monotonic() - self._last_change < PREVIEW_QUIET_S:
                return
            if self._procs or any(kind == "stl" for _, _, kind, _ in self._queue):
                return
            parked, self._parked = self._parked, set()
        for name in sorted(parked):
            self._enqueue("png", name)

    def wait_idle(self, timeout: float | None = None) -> bool:
        """Block until no work is queued or running (for tests and --once)."""
        return self._idle.wait(timeout)

    # ---- jobs ------------------------------------------------------------

    def _render_stl(self, name: str) -> None:
        from scripts.scad_tools import (
            openscad_diagnostics,
            render_cache_key,
            stl_command,
            temp_output,
        )

        with self._lock:
            state = self.models.get(name)
            if state is None:
                return
            generation, scad = state.generation, state.scad
            state.status = "rendering"
        self.events.send({"type": "model", **self.model_json(name)})

        stl = self.out_dir / "stl" / f"{name}.stl"
        start = time.monotonic()
        key = render_cache_key(scad, self.openscad, binary=True)
        cached = local_cache.restore("renders", key, {f"{name}.stl": stl})
        diagnostics: list[str] = []
        ok = cached
        if not cached:
            tmp = temp_output(stl)
            try:
                proc = subprocess.Popen(
                    [self.openscad, *stl_command(self.openscad, scad, tmp, binary=True)],
                    stdout=subprocess.PIPE,
                    stderr=subprocess.STDOUT,
                    text=True,
                    start_new_session=True,  # so a kill reaches AppRun's children too
                )
                with self._lock:
                    self._procs[name] = proc
                output, _ = proc.communicate()
                with self._lock:
                    if self._procs.get(name) is proc:
                        del self._procs[name]
                    if state.generation != generation:
                        return  # superseded by a newer save; its render is queued
                result = subprocess.CompletedProcess(proc.args, proc.returncode, output, "")
                diagnostics = openscad_diagnostics(result, ("ERROR:", "WARNING:", "ECHO:"))
                ok = proc.returncode == 0 and tmp.exists() and tmp.stat().st_size > 0
                if ok:
                    os.replace(tmp, stl)
                elif not diagnostics:
                    diagnostics = output.strip().splitlines()[-10:]
            finally:
                tmp.unlink(missing_ok=True)

        seconds = round(time.monotonic() - start, 2)
        with self._lock:
            if state.generation != generation:
                return
            state.seconds, state.cached, state.diagnostics = seconds, cached, diagnostics
            if ok:
                state.status, state.version = "ok", key
            else:
                state.status = "error"
        self.events.send({"type": "model", **self.model_json(name)})
        if ok and not cached:  # after telling the viewer: it's on the critical path
            local_cache.put("renders", key, {f"{name}.stl": stl})
        self._report_model(state)
        if ok and self.previews:
            with self._lock:
                self._parked.add(name)  # released by release_previews()

    def _render_png(self, name: str) -> None:
        from scripts.scad_tools import preview_command, render_cache_key, temp_output

        with self._lock:
            state = self.models.get(name)
            if state is None or state.status != "ok":
                return
            generation, scad = state.generation, state.scad
        png = self.out_dir / "preview" / f"{name}.png"
        # Previews are format-independent: share them with `scad-tools render`
        key = render_cache_key(scad, self.openscad)
        if not local_cache.restore("renders", key, {f"{name}.png": png}):
            tmp = temp_output(png)
            try:
                proc = subprocess.Popen(
                    [self.openscad, *preview_command(self.openscad, scad, tmp)],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    start_new_session=True,
                    # Thumbnails yield the CPU to mesh renders
                    preexec_fn=(lambda: os.nice(10)) if os.name == "posix" else None,
                )
                with self._lock:
                    self._png_procs[name] = proc
                proc.wait()
                with self._lock:
                    if self._png_procs.get(name) is proc:
                        del self._png_procs[name]
                    if state.generation != generation:
                        return
                if proc.returncode != 0 or not tmp.exists() or tmp.stat().st_size == 0:
                    return
                os.replace(tmp, png)
                local_cache.put("renders", key, {f"{name}.png": png})
            finally:
                tmp.unlink(missing_ok=True)
        with self._lock:
            if state.generation != generation:
                return
            state.preview = key
        self.events.send({"type": "model", **self.model_json(name)})

    def _run_test(self, name: str) -> None:
        from scripts.scad_tools import evaluate_scad, openscad_diagnostics

        with self._lock:
            state = self.tests.get(name)
            if state is None:
                return
            state.status = "running"
        start = time.monotonic()
        result = evaluate_scad(self.openscad, state.scad, hard_warnings=True)
        problems = openscad_diagnostics(result, ("ERROR:", "WARNING:"))
        if result.returncode != 0 and not problems:
            problems = [f"exit code {result.returncode}"]
        with self._lock:
            state.problems = problems
            state.status = "fail" if problems else "pass"
            state.seconds = round(time.monotonic() - start, 2)
        self.events.send({"type": "test", **self.test_json(name)})
        if problems:
            self.echo(click.style(f"  ✗ test {name}", fg="red"))
            for line in problems:
                self.echo(click.style(f"      {line}", fg="red"))
        else:
            self.echo(f"  ✓ test {name} ({state.seconds}s)")

    def _lint(self, name: str) -> None:
        from scripts.customizer_lint import lint_file

        with self._lock:
            state = self.models.get(name)
            if state is None:
                return
        result = lint_file(state.scad)
        lines = [str(e) for e in result.errors] + [str(w) for w in result.warnings]
        with self._lock:
            changed = lines != state.lint
            state.lint = lines
        if changed:
            self.events.send({"type": "model", **self.model_json(name)})
            for line in lines:
                self.echo(click.style(f"  ⚠ {line}", fg="yellow"))

    def _report_model(self, state: ModelState) -> None:
        rel = state.scad.relative_to(self.base_path)
        if state.status == "ok":
            how = "cached" if state.cached else f"{state.seconds}s"
            self.echo(click.style(f"  ✓ {rel} ({how})", fg="green"))
        else:
            self.echo(click.style(f"  ✗ {rel}", fg="red"))
            for line in state.diagnostics:
                self.echo(click.style(f"      {line}", fg="red"))

    # ---- views -----------------------------------------------------------

    def model_json(self, name: str) -> dict:
        with self._lock:
            s = self.models[name]
            out = {
                "name": name,
                "status": s.status,
                "version": s.version,
                "seconds": s.seconds,
                "cached": s.cached,
                "diagnostics": s.diagnostics,
                "lint": s.lint,
            }
            if s.version:
                out["stl"] = f"models/{name}.stl?v={s.version[-16:]}"
            if s.preview or (self.out_dir / "preview" / f"{name}.png").exists():
                out["preview"] = f"previews/{name}.png?v={(s.preview or 'x')[-16:]}"
            return out

    def test_json(self, name: str) -> dict:
        with self._lock:
            t = self.tests[name]
            return {"name": name, "status": t.status, "problems": t.problems, "seconds": t.seconds}

    def manifest(self) -> dict:
        from scripts.gallery import load_snapshot, model_entry, print_stats
        from scripts.snapshot import model_rel_path

        snapshot = load_snapshot()
        with self._lock:
            models = []
            for name, state in self.models.items():
                entry = {**model_entry(state.scad, self.base_path), **self.model_json(name)}
                stats = print_stats(snapshot, model_rel_path(name))
                if stats:
                    entry["print"] = stats
                models.append(entry)
            tests = [self.test_json(n) for n in self.tests]
        return {"dev": True, "repo": os.environ.get("GITHUB_REPOSITORY"), "models": models, "tests": tests}

    # ---- lifecycle -------------------------------------------------------

    def start(self) -> None:
        self.discover()
        for _ in range(self.jobs):
            t = threading.Thread(target=self._worker, daemon=True)
            t.start()
            self._threads.append(t)
        # Everything once at startup (cache hits make this near-instant),
        # likely-slowest first so a big model doesn't start last
        from scripts.scad_tools import source_weight

        order = sorted(self.models, key=lambda n: source_weight(self.models[n].scad), reverse=True)
        self.invalidate(order, list(self.tests) if self.run_tests else [])

    def watch(self) -> None:
        """Poll for changes until stopped (call from a thread)."""
        before = snapshot_files(self.base_path)
        while not self._stop.wait(POLL_INTERVAL_S):
            after = snapshot_files(self.base_path)
            changed = changed_files(before, after)
            before = after
            if changed:
                self.on_change(changed)
            self.release_previews()

    def on_change(self, changed: set[Path]) -> None:
        with self._lock:
            old_models, old_deps = set(self.models), dict(self._deps)
        self.discover()
        if set(self.models) != old_models:
            self.events.send({"type": "manifest"})
        models, tests = self.affected(changed, old_deps)
        rels = sorted(str(p.relative_to(self.base_path.resolve())) for p in changed if p.is_relative_to(self.base_path.resolve()))
        if models or tests:
            self.echo(click.style(f"↻ {', '.join(rels)} → {len(models)} model(s), {len(tests)} test(s)", dim=True))
        self.invalidate(models, tests if self.run_tests else [])

    def stop(self) -> None:
        self._stop.set()
        with self._lock:
            for proc in [*self._procs.values(), *self._png_procs.values()]:
                _kill(proc)
            self._wake.notify_all()
        for t in self._threads:
            t.join(timeout=5)

    # ---- HTTP ------------------------------------------------------------

    def http_server(self, host: str, port: int) -> ThreadingHTTPServer:
        server = self

        class Handler(SimpleHTTPRequestHandler):
            def __init__(self, *args, **kwargs):
                super().__init__(*args, directory=str(server.site_dir), **kwargs)

            def log_message(self, format, *args):  # quiet: the terminal is for results
                pass

            def end_headers(self):
                # Everything is versioned by query string or must be fresh
                self.send_header("Cache-Control", "no-cache")
                super().end_headers()

            def do_GET(self):
                path = unquote(urlparse(self.path).path)
                if path == "/events":
                    return self._events()
                if path == "/manifest.json":
                    return self._json(server.manifest())
                if path.startswith("/models/") and path.endswith(".stl"):
                    return self._file(server.out_dir / "stl" / Path(path).name, "model/stl")
                if path.startswith("/previews/") and path.endswith(".png"):
                    return self._file(server.out_dir / "preview" / Path(path).name, "image/png")
                return super().do_GET()

            def _json(self, obj):
                body = json.dumps(obj).encode()
                self.send_response(HTTPStatus.OK)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)

            def _file(self, path: Path, ctype: str):
                # Renders replace files atomically, so the open file stays the
                # complete old render even if a new one lands mid-send.
                try:
                    f = open(path, "rb")
                except OSError:
                    return self.send_error(HTTPStatus.NOT_FOUND)
                with f:
                    self.send_response(HTTPStatus.OK)
                    self.send_header("Content-Type", ctype)
                    self.send_header("Content-Length", str(os.fstat(f.fileno()).st_size))
                    self.end_headers()
                    try:
                        # sendfile: the kernel copies page cache to the socket,
                        # so a 40 MB relief never passes through Python
                        self.connection.sendfile(f)
                    except (BrokenPipeError, ConnectionResetError):
                        pass

            def _events(self):
                self.send_response(HTTPStatus.OK)
                self.send_header("Content-Type", "text/event-stream")
                self.end_headers()
                q = server.events.subscribe()
                try:
                    while not server._stop.is_set():
                        try:
                            data = q.get(timeout=SSE_KEEPALIVE_S)
                            self.wfile.write(f"data: {data}\n\n".encode())
                        except queue.Empty:
                            self.wfile.write(b": keepalive\n\n")
                        self.wfile.flush()
                except (BrokenPipeError, ConnectionResetError):
                    pass
                finally:
                    server.events.unsubscribe(q)

        httpd = ThreadingHTTPServer((host, port), Handler)
        httpd.daemon_threads = True
        return httpd


def _kill(proc: subprocess.Popen) -> None:
    """Kill a render and its process group (AppRun launches the real binary)."""
    try:
        if os.name == "posix":
            os.killpg(proc.pid, signal.SIGKILL)
        else:
            proc.kill()
    except (ProcessLookupError, PermissionError, OSError):
        pass


@click.command()
@click.argument("files", nargs=-1, type=click.Path(exists=True, path_type=Path))
@click.option("--port", default=8000, show_default=True, help="Viewer port (0 picks a free one)")
@click.option("--host", default="127.0.0.1", show_default=True, help="Interface to serve on")
@click.option("--open/--no-open", "open_browser", default=False, help="Open the viewer in a browser")
@click.option("--tests/--no-tests", "run_tests", default=True, show_default=True, help="Run affected unit tests on save")
@click.option("--previews/--no-previews", default=True, show_default=True, help="Render PNG thumbnails (low priority)")
@click.option("--once", is_flag=True, help="Bring every model up to date, report, and exit (no server)")
@click.option("--openscad", default=None, help="OpenSCAD binary path (auto-detected if not set)")
@click.option("--output-dir", type=click.Path(path_type=Path), default=Path("artifacts/dev"), show_default=True)
@click.option(
    "--jobs", "-j",
    type=click.IntRange(min=1),
    default=lambda: os.cpu_count() or 1,
    show_default="CPU count",
    help="Renders/tests to run at once",
)
@click.pass_context
def dev(
    ctx: click.Context,
    files: tuple[Path, ...],
    port: int,
    host: str,
    open_browser: bool,
    run_tests: bool,
    previews: bool,
    once: bool,
    openscad: str | None,
    output_dir: Path,
    jobs: int,
) -> None:
    """Live viewer: re-render only what each save affects, and show it.

    Watches the projects; on every save the affected models are re-rendered
    (a stale in-flight render is killed), their tests and lint run, and the
    viewer at http://HOST:PORT updates in place, keeping your camera, or
    shows the OpenSCAD errors. Pass FILES to watch just those models.
    """
    from scripts.scad_tools import find_openscad, get_openscad_version, openscad_binstl_args, openscad_render_args

    base_path = ctx.obj["base_path"]
    openscad = openscad or find_openscad()
    for warm in (get_openscad_version, openscad_render_args, openscad_binstl_args):
        warm(openscad)

    server = DevServer(
        base_path, output_dir, openscad, jobs,
        only=list(files) or None, run_tests=run_tests, previews=previews and not once,
    )
    start = time.monotonic()
    server.start()
    click.echo(f"Watching {len(server.models)} model(s), {len(server.tests)} test(s) in {base_path}/")

    if once:
        server.wait_idle()
        server.stop()
        failed = [n for n, m in server.models.items() if m.status != "ok"]
        failed += [n for n, t in server.tests.items() if t.status == "fail"]
        click.echo(f"Up to date in {time.monotonic() - start:.1f}s")
        ctx.exit(1 if failed else 0)

    httpd = server.http_server(host, port)
    url = f"http://{'localhost' if host in ('127.0.0.1', '0.0.0.0') else host}:{httpd.server_address[1]}/"
    click.secho(f"Viewer: {url}  (Ctrl+C to stop)", fg="cyan", bold=True)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    if open_browser:
        webbrowser.open(url)
    try:
        server.watch()
    except KeyboardInterrupt:
        pass
    finally:
        server.stop()
        httpd.shutdown()
