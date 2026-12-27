"""Offline integration tests. Run with python3 -B -m unittest discover -s tests."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import shutil
import sqlite3
import subprocess
import tempfile
import time
import unittest

ROOT = Path(__file__).resolve().parents[1]
CLI = ROOT / "bin/nvim-agent"
NVIM = shutil.which("nvim")
FAKE = r"""#!/usr/bin/env python3
import json, os, sys, time
from pathlib import Path
provider = Path(sys.argv[0]).name
args = sys.argv[1:]
assert 'NVIM' not in os.environ and 'NVIM_AGENT_SOCKET' not in os.environ
if provider == 'agy':
    assert '--no-server' in args and args[-2] == '-p'
    text = args[-1]
else:
    text = sys.stdin.read().rstrip()
if provider == 'claude':
    assert '--permission-mode' in args and 'dontAsk' in args
verb = text.split()[0]
if verb.startswith('hold'):
    Path(verb + '.started').write_text(str(os.getpid()))
    while not Path(verb + '.release').exists():
        time.sleep(0.05)
if verb == 'fail':
    print('fixture-private-stderr', file=sys.stderr)
    sys.exit(7)
if verb == 'edit':
    Path('work.txt').write_text('isolated change')
if verb == 'bad-json':
    print('not an answer')
    sys.exit(0)
if verb == 'resume':
    assert 'fixture-id' in args
if verb == 'model':
    assert args[args.index('--model') + 1] == 'example-model'
if verb == 'private':
    text = 'completed'
usage = dict(input_tokens=10, output_tokens=2)
if provider == 'codex':
    if verb == 'stream':
        for _ in range(120):
            print(json.dumps(dict(type='item.completed', item=dict(type="command_execution", text="z"*90000))))
    assert args[:2] == ['exec','--json']
    print(json.dumps(dict(type='thread.started',thread_id='fixture-id')))
    print(json.dumps(dict(type='item.completed',item=dict(type='agent_message',text=text))))
    print(json.dumps(dict(type='turn.completed',usage=usage)))
elif provider == 'claude':
    print(json.dumps(dict(session_id='fixture-id',result=text,usage=usage)))
else:
    print(json.dumps(dict(status='SUCCESS',conversation_id='fixture-id',response=text,usage=usage)))
"""


class Jobs(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(dir=os.getenv("TMPDIR") or Path.home())
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.state = self.home / "state"
        self.db = self.state / "nvim/agent-jobs/jobs.sqlite3"
        self.root = self.home / "test checkout"
        self.other = self.home / "another checkout"
        self.root.mkdir()
        self.other.mkdir()
        bindir = self.home / "bin"
        bindir.mkdir()
        for provider in ("codex", "claude", "agy"):
            path = bindir / provider
            path.write_text(FAKE)
            path.chmod(0o755)
        self.env = dict(PATH=f"{bindir}:/usr/bin:/bin", HOME=str(self.home), TMPDIR=str(self.home),
                        XDG_STATE_HOME=str(self.state), NVIM_AGENT_WORKTREES=str(self.home / "trees"),
                        GIT_CONFIG_NOSYSTEM="1", NVIM_AGENT_SOCKET="/closed", NVIM="/closed",
                        LANG="C.UTF-8", TEST_REPO=str(ROOT))
        self.addCleanup(self.drain)

    def run_cli(self, *args, cwd=None, ok=True):
        proc = subprocess.run([str(CLI), *map(str, args)], cwd=cwd or self.root,
                              env=self.env, capture_output=True, text=True, timeout=15)
        self.assertEqual(proc.returncode, 0 if ok else 1, (proc.stdout, proc.stderr))
        return json.loads(proc.stdout)

    def wait_until(self, test):
        end = time.monotonic() + 10
        while time.monotonic() < end:
            if test():
                return
            time.sleep(.05)
        self.fail("Timed out waiting for a queue transition")

    def sql(self, query):
        with sqlite3.connect(self.db) as db:
            return db.execute(query).fetchall()

    def drain(self):
        if self.db.exists():
            for path in self.home.rglob("*.started"):
                path.with_suffix(".release").touch()
            for path, job in self.sql("SELECT root,id FROM jobs WHERE status IN ('running','queued')"):
                subprocess.run([CLI, "stop", str(job)], env=self.env, cwd=path, capture_output=True, timeout=8)
            self.wait_until(lambda: not self.sql("SELECT pid FROM runners"))

    def test_followup_and_handoff(self):
        first = self.run_cli("start", "agy", "hold1 first")["id"]
        self.wait_until((self.root / "hold1.started").exists)
        self.assertEqual(self.run_cli("send", first, "resume second")["queued"], 1)
        second = self.run_cli("start", "codex", "--after", first, "summarize")["id"]
        self.assertEqual(self.run_cli("read", second)["status"], "queued")
        (self.root / "hold1.release").touch()
        info = self.run_cli("wait", second, "--timeout", 8)
        self.assertEqual(info["status"], "done")
        self.assertIn("resume second", info["result"])
        self.assertEqual(self.run_cli("read", first)["usage"], 24)
        self.wait_until(lambda: not self.sql("SELECT pid FROM runners"))
        self.run_cli("send", second, "resume after exit")
        self.assertEqual(self.run_cli("wait", second)["usage"], 24)

    def test_concurrent_callers_and_shared_limit(self):
        with ThreadPoolExecutor(2) as pool:
            jobs = list(pool.map(lambda name: self.run_cli("start", "claude", name)["id"],
                                 ["hold1", "hold2"]))
        self.assertNotEqual(jobs[0], jobs[1])
        self.wait_until(lambda: len(list(self.root.glob("*.started"))) == 2)
        self.assertEqual(len(self.sql("SELECT * FROM runners")), 1)
        queued = self.run_cli("start", "agy", "model", "--model", "example-model", cwd=self.other)["id"]
        self.assertEqual(self.run_cli("wait", queued, "--timeout", 0, cwd=self.other)["status"], "queued")
        self.run_cli("read", queued, ok=False)
        self.run_cli("stop", jobs[0], cwd=self.other, ok=False)
        self.run_cli("start", "codex", "--after", queued, "invalid", ok=False)
        self.run_cli("stop", jobs[0])
        self.assertEqual(self.run_cli("wait", jobs[0])["status"], "stopped")
        self.assertEqual(self.run_cli("wait", queued, cwd=self.other)["status"], "done")
        self.run_cli("send", jobs[1], "resume claude")
        (self.root / "hold2.release").touch()
        self.assertEqual(self.run_cli("wait", jobs[1])["result"], "resume claude")

    def test_failure_blocks_dependents_and_stop_cancels_queue(self):
        first = self.run_cli("start", "codex", "hold1")["id"]
        second = self.run_cli("start", "codex", "--after", first, "hold2")["id"]
        self.assertEqual(self.run_cli("stop", second)["status"], "stopped")
        (self.root / "hold1.release").touch()
        failed = self.run_cli("start", "agy", "fail")["id"]
        blocked = self.run_cli("start", "claude", "--after", failed, "hold3")["id"]
        self.assertEqual(self.run_cli("wait", blocked, ok=False)["status"], "blocked")
        self.assertEqual(self.run_cli("read", failed, ok=False)["status"], "failed")
        self.assertFalse((self.root / "hold2.started").exists())
        self.assertFalse((self.root / "hold3.started").exists())
        self.assertNotIn(b"fixture-private-stderr", self.db.read_bytes())
        bad = self.run_cli("start", "codex", "bad-json")["id"]
        self.assertEqual(self.run_cli("wait", bad, ok=False)["status"], "failed")

    def test_streamed_output_and_large_input(self):
        # Larger than a pipe buffer in both directions. Tool events must stay out of the result.
        prompt = "stream " + "a"*59000
        task = self.run_cli("start", "codex", prompt)["id"]
        info = self.run_cli("wait", task, "--timeout", 10)
        self.assertEqual(info["result"], prompt)
        self.assertNotIn(b"z"*1024, self.db.read_bytes())
        self.run_cli("start", "agy", "a"*65537, ok=False)

    def test_private_history_and_stale_runner(self):
        task = self.run_cli("start", "claude", "private do-not-keep-this-prompt")["id"]
        self.assertEqual(self.run_cli("wait", task)["result"], "completed")
        self.assertEqual(self.sql("SELECT COUNT(*) FROM turns"), [(0,)])
        self.assertNotIn(b"do-not-keep-this-prompt", self.db.read_bytes())
        self.assertEqual(self.db.stat().st_mode & 0o777, 0o600)
        self.assertEqual(self.db.parent.stat().st_mode & 0o777, 0o700)
        self.assertNotIn("result", self.run_cli("list")["workers"][0])
        # A reboot or a reused PID must never cause an automatic replay or a stray signal.
        with sqlite3.connect(self.db) as db:
            db.execute("INSERT INTO runners VALUES(?,?,?)", (str(self.root), os.getpid(), "old-boot"))
            db.execute("UPDATE jobs SET status='running' WHERE id=?", (task,))
            db.execute("INSERT INTO turns(job,prompt) VALUES(?,?)", (task, "hold-should-not-run"))
        self.assertIn("interrupted", self.run_cli("read", task, ok=False)["error"])
        self.assertFalse((self.root / "hold-should-not-run.started").exists())
        self.assertEqual(self.sql("SELECT COUNT(*) FROM turns"), [(0,)])

    def test_isolated_checkout_and_literal_args(self):
        def git(*args):
            subprocess.run(["git", *args], check=True, cwd=self.root, env=self.env, capture_output=True)
        git("init", "-q", "-b", "main")
        git("-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "--allow-empty", "-m", "fixture")
        worker = self.run_cli("start", "codex", "--worktree", "edit $(touch should-not-exist)")
        result = self.run_cli("wait", worker["id"])
        self.assertTrue(result["branch"].startswith("agent/"))
        self.assertEqual((Path(result["cwd"]) / "work.txt").read_text(), "isolated change")
        failed = self.run_cli("start", "agy", "fail")["id"]
        pending = self.run_cli("start", "claude", "--worktree", "--after", failed, "edit")
        self.assertEqual(self.run_cli("wait", pending["id"], ok=False)["status"], "blocked")
        self.assertFalse(Path(pending["cwd"]).exists())
        self.assertFalse((self.root / "work.txt").exists())
        self.assertFalse(list(self.home.rglob("should-not-exist")))
        self.assertEqual(result["result"], "edit $(touch should-not-exist)")

    @unittest.skipUnless(NVIM, "Neovim needed for the editor lifecycle test")
    def test_editor_exit_then_reopen(self):
        setup = "lua vim.opt.rtp:prepend(vim.env.TEST_REPO);require('config.workers').setup(function()return{cwd=vim.fn.getcwd()}end)"
        nvim = [NVIM, "--headless", "-u", "NONE", "-i", "NONE", "+" + setup]
        proc = subprocess.Popen(nvim + ["+AgentTask agy hold1", "+AgentTask codex --after 1 second"],
                                cwd=self.root, env=self.env, stdin=subprocess.PIPE,
                                stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        try:
            self.wait_until((self.root / "hold1.started").exists)
        finally:
            proc.kill()
            proc.communicate(timeout=4)
        self.assertEqual(self.run_cli("read", 1)["status"], "running")
        (self.root / "hold1.release").touch()
        self.assertEqual(self.run_cli("wait", 2)["status"], "done")
        display = "lua assert(vim.wait(3000,function() return table.concat(vim.api.nvim_buf_get_lines(0,0,-1,false)):find('second') end)); print('FOUND')"
        result = subprocess.run(nvim + ["+AgentTasks 2", "+" + display, "+qa!"], cwd=self.root,
                                env=self.env, capture_output=True, text=True, timeout=8)
        self.assertIn("FOUND", result.stderr + result.stdout)


if __name__ == "__main__":
    unittest.main()
