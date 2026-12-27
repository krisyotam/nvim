"""Run one turn using an installed CLI. Only its answer and accounting leave this module."""
import json
import os
from pathlib import Path
import re
import select
import selectors
import signal
import subprocess
import uuid

PROVIDERS = ("agy", "claude", "codex")
MAX_PROMPT = 65536


def git(root, *args):
    proc = subprocess.run(["git", "-C", root, *args], stdin=subprocess.DEVNULL,
                          capture_output=True, text=True, timeout=90)
    if proc.returncode:
        raise ValueError(proc.stderr.strip() or "Git failed")
    return proc.stdout.strip()


def plan(root, title):
    """Pin HEAD at submission. A waiting task does not need a checkout yet."""
    base = git(root, "rev-parse", "--verify", "HEAD")
    slug = re.sub("[^a-z0-9]+", "-", title.lower()).strip("-")[:32] or "chat"
    name = f"{slug}-{uuid.uuid4().hex[:8]}"
    storage = Path("/mnt/storage") / Path.home().name
    data = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")
    default = storage / "work/nvim-worktrees" if storage.is_dir() else data / "nvim/worktrees"
    dest = Path(os.getenv("NVIM_AGENT_WORKTREES") or default).expanduser().resolve()
    dest = dest / Path(root).name / name
    return {"cwd": str(dest), "base": base, "branch": "agent/" + name}


def checkout(root, tree):
    Path(tree["cwd"]).parent.mkdir(parents=True, mode=0o700, exist_ok=True)
    git(root, "worktree", "add", "-b", tree["branch"], tree["cwd"], tree["base"])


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


def exchange(child, prompt, cancel):
    """Drain output while feeding stdin and checking for cancellation."""
    with selectors.DefaultSelector() as sel:
        sel.register(child.stdout, selectors.EVENT_READ)
        if prompt:
            sel.register(child.stdin, selectors.EVENT_WRITE)
        while sel.get_map() and not cancel.is_set():
            for key, _ in sel.select(0.25):
                if key.fileobj is child.stdin:
                    try:
                        sent = os.write(key.fd, prompt[:select.PIPE_BUF])
                        prompt = prompt[sent:]
                    except BrokenPipeError:
                        prompt = None
                    if not prompt:
                        sel.unregister(child.stdin)
                        child.stdin.close()
                else:
                    block = os.read(key.fd, 65536)
                    if block:
                        yield block
                    else:
                        sel.unregister(child.stdout)
        while child.poll() is None and not cancel.wait(0.25):
            pass


def lines(blocks):
    # Discard each CLI event as it arrives, even on multi-hour coding runs.
    pending = bytearray()
    for block in blocks:
        parts = block.split(b"\n")
        pending.extend(parts[0])
        if len(parts) > 1:
            yield bytes(pending)
            yield from parts[1:-1]
            pending = bytearray(parts[-1])
    if pending:
        yield bytes(pending)


def parse(provider, stdout):
    session = answer = error = usage = None
    if provider == "codex":
        for line in lines(stdout):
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
            event = json.loads(b"".join(stdout))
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
    if task["branch"] and not task["session"] and not cancel.is_set():
        checkout(task["root"], task)
    args, stdin = command(task, prompt)
    if cancel.is_set():
        return None, None, None, "Canceled"
    with subprocess.Popen(args, cwd=task["cwd"], start_new_session=True, bufsize=0,
                          stdin=subprocess.PIPE if stdin else subprocess.DEVNULL,
                          stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as child:
        try:
            session, answer, usage, error = parse(task["provider"], exchange(child, stdin, cancel))
        finally:
            terminate(child)
        if error or child.returncode or not isinstance(answer, str) or not answer:
            # Avoid committing raw CLI logs, credentials or tool traces to the history.
            message = str(error)[:1000] if error else (
                f"{task['provider']} exited with code {child.returncode}" if child.returncode
                else "The provider returned no answer"
            )
            return session, None, usage, message
        return session, answer, usage, None
