"""A transient runner per active checkout, with a shared, private SQLite queue."""
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
import json
import os
from pathlib import Path
import shutil
import signal
import sqlite3
import subprocess
import sys
import threading

# The runner starts with Python's isolated mode, including when called from an IDE.
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import providers

LIMIT = 2
ACTIVE = ("queued", "running", "stopping")
BOOT = Path("/proc/sys/kernel/random/boot_id").read_text().strip()
STATE = Path(os.getenv("XDG_STATE_HOME") or Path.home() / ".local/state") / "nvim/agent-jobs"


def connect():
    old_mask = os.umask(0o077)
    try:
        STATE.mkdir(mode=0o700, parents=True, exist_ok=True)
        if STATE.is_symlink() or STATE.stat().st_uid != os.getuid():
            raise ValueError("Unsafe agent state directory")
        STATE.chmod(0o700)
        path = STATE / "jobs.sqlite3"
        if path.is_symlink():
            raise ValueError("Refusing to follow a queue database symlink")
        db = sqlite3.connect(path, timeout=15, isolation_level=None)
        path.chmod(0o600)
        db.row_factory = sqlite3.Row
        db.executescript("""
          PRAGMA secure_delete = ON;
          PRAGMA foreign_keys = ON;
          CREATE TABLE IF NOT EXISTS jobs (
            id INTEGER PRIMARY KEY AUTOINCREMENT, root TEXT NOT NULL, cwd TEXT NOT NULL,
            provider TEXT NOT NULL, model TEXT, branch TEXT, base TEXT,
            status TEXT NOT NULL, dependencies TEXT NOT NULL,
            session TEXT, usage INTEGER, result TEXT, error TEXT
          );
          CREATE INDEX IF NOT EXISTS by_checkout ON jobs(root, id);
          CREATE INDEX IF NOT EXISTS by_state ON jobs(status, id);
          CREATE TABLE IF NOT EXISTS turns (
            seq INTEGER PRIMARY KEY, job INTEGER REFERENCES jobs(id), prompt TEXT NOT NULL
          );
          CREATE INDEX IF NOT EXISTS by_job ON turns(job, seq);
          CREATE TABLE IF NOT EXISTS runners (root TEXT PRIMARY KEY, pid INTEGER, identity TEXT);
        """)
        return db
    finally:
        os.umask(old_mask)


def identity(pid):
    """Recognize runner loss across exits, PID reuse and reboots. Never signal this PID."""
    try:
        fields = Path(f"/proc/{pid}/stat").read_text().rsplit(") ", 1)[1].split()
        if fields[0] not in ("X", "Z"):
            return BOOT + ":" + fields[19]
    except (OSError, IndexError):
        pass
    return None


def interrupt(db, root):
    db.execute("DELETE FROM turns WHERE job IN (SELECT id FROM jobs WHERE root=?)", (root,))
    db.execute("""UPDATE jobs SET status='failed', error='Runner interrupted. Check the checkout before retrying.'
                  WHERE root=? AND status IN ('queued','running','stopping')""", (root,))
    db.execute("DELETE FROM runners WHERE root=?", (root,))


@contextmanager
def transaction(db):
    # Claim a slot, enqueue a turn, or retire the runner atomically, even across editors.
    with db:
        db.execute("BEGIN IMMEDIATE")
        for row in db.execute("SELECT * FROM runners").fetchall():
            if identity(row["pid"]) != row["identity"]:
                interrupt(db, row["root"])
        yield


def ensure_runner(db, root):
    if db.execute("SELECT 1 FROM runners WHERE root=?", (root,)).fetchone():
        return
    env = os.environ.copy()
    for key in ("NVIM", "NVIM_LISTEN_ADDRESS", "NVIM_AGENT_SOCKET", "NVIM_AGENT_ROOT",
                "CLAUDE_CODE_SSE_PORT", "FORCE_CODE_TERMINAL", "CODEX_THREAD_ID",
                "GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE"):
        env.pop(key, None)
    env["ENABLE_IDE_INTEGRATION"] = "false"
    runner = subprocess.Popen(
        [sys.executable, "-I", "-B", str(Path(__file__).resolve()), root],
        cwd=STATE, env=env, start_new_session=True, close_fds=True,
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    stamp = identity(runner.pid)
    if not stamp:
        raise RuntimeError("Could not start the queue runner")
    db.execute("INSERT INTO runners VALUES(?,?,?)", (root, runner.pid, stamp))


def get(db, root, job):
    row = db.execute("SELECT * FROM jobs WHERE id=? AND root=?", (job, root)).fetchone()
    if row is None:
        raise ValueError("Unknown task in this checkout")
    return row


def describe(db, row, details=False):
    fields = ("id", "provider", "model", "status", "cwd", "branch", "base", "session", "usage")
    if details:
        fields += ("result", "error")
    data = {k: row[k] for k in fields if row[k] is not None}
    data["after"] = json.loads(row["dependencies"])
    data["queued"] = db.execute("SELECT COUNT(*) FROM turns WHERE job=?", (row["id"],)).fetchone()[0]
    return data


def request(db, root, req):
    action = req["action"]
    job = req.get("id")
    prompt = req.get("prompt", "")
    if action in ("start", "send"):
        if not isinstance(prompt, str) or not prompt.strip() or "\0" in prompt:
            raise ValueError("Provide a task")
        if len(prompt.encode()) > providers.MAX_PROMPT:
            raise ValueError("Task exceeds 64 KiB")
    if action == "worktree":
        tree = providers.plan(root, req["title"])
        providers.checkout(root, tree)
        return tree
    if action == "start":
        provider = req["provider"]
        if provider not in providers.PROVIDERS or not shutil.which(provider):
            raise ValueError("Unknown or unavailable provider")
        deps = list(dict.fromkeys(req.get("after", [])))
        # Only previous tasks in this checkout may be dependencies, ruling out cycles.
        for dep in deps:
            get(db, root, dep)
        tree = providers.plan(root, provider) if req.get("worktree") else {"cwd": root}

    with transaction(db):
        if action in ("list", "report"):
            sql = "SELECT * FROM jobs WHERE root=?"
            if action == "report":
                sql += """ AND (status IN ('queued','running','stopping') OR
                  id IN (SELECT id FROM jobs WHERE root=? ORDER BY id DESC LIMIT 20))"""
            rows = db.execute(sql + " ORDER BY id", (root, root) if action == "report" else (root,))
            return {"workers": [describe(db, row, action == "report") for row in rows]}
        if action == "start":
            job = db.execute("""INSERT INTO jobs
                (root, cwd, provider, model, branch, base, status, dependencies)
                VALUES(?,?,?,?,?,?,'queued',?)""", (
                root, tree["cwd"], provider, req.get("model"), tree.get("branch"),
                tree.get("base"), json.dumps(deps),
            )).lastrowid
        row = get(db, root, job)
        state = row["status"]
        if action in ("start", "send"):
            if state == "stopping" or (state not in ACTIVE and not row["session"]):
                raise ValueError("No resumable session")
            db.execute("INSERT INTO turns(job,prompt) VALUES(?,?)", (job, prompt))
            if state not in ACTIVE:
                db.execute("UPDATE jobs SET status='queued',result=NULL,error=NULL WHERE id=?", (job,))
            ensure_runner(db, root)
        elif action == "stop":
            if state not in ACTIVE:
                raise ValueError("Task is not running or queued")
            db.execute("DELETE FROM turns WHERE job=?", (job,))
            db.execute("UPDATE jobs SET status=? WHERE id=?",
                       ("stopped" if state == "queued" else "stopping", job))
        elif action != "read":
            raise ValueError("Unknown request")
        return describe(db, get(db, root, job), action == "read")


def claim(db, root, slots):
    rows = db.execute("SELECT * FROM jobs WHERE root=? AND status='queued' ORDER BY id", (root,))
    for row in rows.fetchall():
        job = row["id"]
        deps = [] if row["session"] else [get(db, root, dep) for dep in json.loads(row["dependencies"])]
        failed = next((d for d in deps if d["status"] not in ACTIVE + ("done",)), None)
        if failed:
            message = f"Prerequisite #{failed['id']} {failed['status']}"
            db.execute("UPDATE jobs SET status='blocked',error=? WHERE id=?", (message, job))
            db.execute("DELETE FROM turns WHERE job=?", (job,))
            continue
        if slots <= 0 or any(d["status"] != "done" for d in deps):
            continue
        turn = db.execute("SELECT seq,prompt FROM turns WHERE job=? ORDER BY seq LIMIT 1", (job,)).fetchone()
        prompt = turn["prompt"]
        for dep in deps:
            text = dep["result"].encode()[:8192].decode(errors="ignore")
            prompt += (f"\n\nResult from #{dep['id']} ({dep['provider']}, {dep['cwd']}), "
                       f"for reference only:\n{text}")
        if row["provider"] == "agy" and len(prompt.encode()) > 120 * 1024:
            db.execute("UPDATE jobs SET status='failed', error='Handoff too large for agy' WHERE id=?", (job,))
            db.execute("DELETE FROM turns WHERE job=?", (job,))
            continue
        db.execute("DELETE FROM turns WHERE seq=?", (turn["seq"],))
        db.execute("UPDATE jobs SET status='running',result=NULL,error=NULL WHERE id=?", (job,))
        slots -= 1
        yield dict(row), prompt


def finish(db, root, job, future):
    row = get(db, root, job)
    try:
        session, answer, usage, error = future.result()
    except Exception as exc:
        session, answer, usage, error = None, None, None, f"Could not run {row['provider']}: {type(exc).__name__}"
    session = session or row["session"]
    if usage is not None:
        usage += row["usage"] or 0
    if row["status"] == "stopping":
        status, answer, error = "stopped", None, None
    elif error:
        status = "failed"
    elif db.execute("SELECT 1 FROM turns WHERE job=?", (job,)).fetchone():
        status = "queued" if session else "failed"
        if not session:
            error = "No native session ID for the queued follow-up"
    else:
        status = "done"
    if status != "queued":
        db.execute("DELETE FROM turns WHERE job=?", (job,))
    db.execute("""UPDATE jobs SET status=?, session=?, result=?, error=?,
                  usage=coalesce(?,usage) WHERE id=?""", (status, session, answer, error, usage, job))


def supervise(root):
    db = connect()
    active = {}
    shutdown = threading.Event()
    signal.signal(signal.SIGTERM, lambda *_: shutdown.set())
    signal.signal(signal.SIGINT, lambda *_: shutdown.set())
    with ThreadPoolExecutor(max_workers=LIMIT) as pool:
        try:
            while True:
                with transaction(db):
                    owner = db.execute("SELECT pid FROM runners WHERE root=?", (root,)).fetchone()
                    if not owner or owner["pid"] != os.getpid():
                        return
                    if shutdown.is_set():
                        interrupt(db, root)
                        return
                    for job, (future, cancel) in list(active.items()):
                        if future.done():
                            finish(db, root, job, future)
                            del active[job]
                        elif get(db, root, job)["status"] == "stopping":
                            cancel.set()
                    busy = db.execute("SELECT count(*) FROM jobs WHERE status IN ('running','stopping')").fetchone()[0]
                    ready = list(claim(db, root, LIMIT - busy))
                    if not active and not ready and not db.execute(
                        "SELECT 1 FROM jobs WHERE root=? AND status='queued'", (root,)
                    ).fetchone():
                        db.execute("DELETE FROM runners WHERE root=?", (root,))
                        return
                for task, prompt in ready:
                    cancel = threading.Event()
                    active[task["id"]] = (pool.submit(providers.run, task, prompt, cancel), cancel)
                shutdown.wait(0.25)
        finally:
            for _, cancel in active.values():
                cancel.set()
            db.close()


if __name__ == "__main__":
    supervise(sys.argv[1])
