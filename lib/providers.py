"""Run one turn using an installed CLI. Only its answer and accounting leave this module."""
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import uuid

PROVIDERS = ("agy", "claude", "codex")
MAX_PROMPT = 65536


def worktree(root, title):
    """Create an isolated checkout at the current commit and record the base for review."""
    def git(*args):
        proc = subprocess.run(["git", "-C", root, *args], stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, timeout=90)
        if proc.returncode:
            raise ValueError(proc.stderr.strip() or "Git failed")
        return proc.stdout.strip()

    base = git("rev-parse", "--verify", "HEAD")
    slug = re.sub("[^a-z0-9]+", "-", title.lower()).strip("-")[:32] or "chat"
    name = f"{slug}-{uuid.uuid4().hex[:8]}"
    storage = Path("/mnt/storage") / Path.home().name
    data = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")
    default = storage / "work/nvim-worktrees" if storage.is_dir() else data / "nvim/worktrees"
    dest = Path(os.getenv("NVIM_AGENT_WORKTREES") or default).expanduser().resolve()
    dest = dest / Path(root).name / name
    dest.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
    branch = "agent/" + name
    git("worktree", "add", "-b", branch, str(dest), base)
    return {"cwd": str(dest), "base": base, "branch": branch}


def command(task, prompt):
    name, session = task["provider"], task["session"]
    if name == "codex":
        args = ["codex", "exec", "--json"]
        if session:
            args.extend(["resume", session])
    elif name == "claude":
        args = ["claude", "-p", "--output-format", "json", "--permission-mode", "dontAsk"]
        if session:
            args.extend(["--resume", session])
    elif name == "agy":
        args = ["agy", "--no-server", "--output-format", "json", "--disable-slash-commands"]
        if session:
            args.extend(["--conversation", session])
    else:
        raise ValueError("Unknown provider")
    if task["model"]:
        args.extend(["--model", task["model"]])
    if name == "agy":
        return args + ["-p", prompt], None
    if name == "codex":
        args.append("-")
    return args, (prompt + "\n").encode()


def tokens(usage):
    if not isinstance(usage, dict):
        return None
    if usage.get("total_tokens") is not None:
        return int(usage["total_tokens"])
    if "input_tokens" in usage and "output_tokens" in usage:
        return sum(int(usage.get(key) or 0) for key in (
            "input_tokens", "output_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"
        ))
    return None


def parse(provider, stdout):
    session = answer = error = usage = None
    if provider == "codex":
        for line in stdout.splitlines():
            try:
                event = json.loads(line)
            except ValueError:
                continue
            if not isinstance(event, dict):
                continue
            kind = event.get("type")
            if kind == "thread.started":
                session = event.get("thread_id")
            elif kind == "turn.completed":
                usage = tokens(event.get("usage"))
            elif kind == "item.completed":
                item = event.get("item") or {}
                if item.get("type") == "agent_message":
                    answer = item.get("text")
            elif kind == "turn.failed":
                error = (event.get("error") or {}).get("message") or "Codex turn failed"
    else:
        try:
            event = json.loads(stdout)
        except ValueError:
            event = {}
        session = event.get("conversation_id") or event.get("session_id")
        usage = tokens(event.get("usage"))
        answer = event.get("response") or event.get("result")
        if event.get("is_error") or str(event.get("status")).lower() in (
            "failed", "error", "canceled", "cancelled", "timeout"
        ):
            error = event.get("error") or answer or "Provider reported an error"
    return session, answer, usage, error


def terminate(child):
    """Only signal the process group created here. Never trust a PID read from disk."""
    if child.poll() is not None:
        return
    try:
        os.killpg(child.pid, signal.SIGTERM)
        try:
            child.wait(timeout=2)
        except subprocess.TimeoutExpired:
            os.killpg(child.pid, signal.SIGKILL)
            child.wait()
    except ProcessLookupError:
        child.wait()


def run(task, prompt, cancel):
    args, stdin = command(task, prompt)
    if cancel.is_set():
        return None, None, None, "Canceled"
    with subprocess.Popen(args, cwd=task["cwd"], start_new_session=True,
                          stdin=subprocess.PIPE if stdin else subprocess.DEVNULL,
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE) as child:
        try:
            while not cancel.is_set():
                try:
                    out, _ = child.communicate(stdin, timeout=0.25)
                    break
                except subprocess.TimeoutExpired:
                    stdin = None
            else:
                return None, None, None, "Canceled"
        finally:
            terminate(child)
        session, answer, usage, error = parse(task["provider"], out)
        if error or child.returncode or not isinstance(answer, str) or not answer:
            # Avoid committing raw CLI logs, credentials or tool traces to the history.
            message = str(error)[:1000] if error else (
                f"{task['provider']} exited with code {child.returncode}" if child.returncode
                else "The provider returned no answer"
            )
            return session, None, usage, message
        return session, answer, usage, None
