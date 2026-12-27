# Kris's Nvim Config

## Writing Light and Writing Dark

Press **Space p** to switch. The setting persists in the Neovim state directory across `nvim`, `code` and `write`. Writing Dark uses the original writing colors. Writing Light pairs the same monochrome text with Kenya Hara paper and ink. The older themes are in [theme/](theme/).

![Writing Light with the file tree, editor and Codex pane](screenshots/nvim-writing-light.png)

![Writing Dark with the same file and Codex selection](screenshots/nvim-writing-dark.png)

## Agent chats

**Space e** toggles the file tree on the left. The right pane shows one chat at a time. Each project has its own set of chats.

Open Codex with **Space a x**, then press **Ctrl h** to return to the editor. Use **Space a n** for a second Codex chat, or type `:AgentNew Review` to give it a name. Click a chat title to switch. Hidden chats keep running and retain their drafts. Exit a CLI to close its chat. Use `:AgentRestore` to reopen the saved workspace after restarting Neovim.

| Key | Action |
| --- | --- |
| Space a c | Toggle Claude Code and start its IDE integration on demand |
| Space a x | Toggle Codex |
| Space a g | Toggle Antigravity CLI (`agy`) |
| Ctrl h in the terminal | Return to the editor |
| Space a n | Start another chat with the current provider |
| Space a l | Pick an open chat by name |
| Alt + comma / Alt + period in the terminal | Previous / next chat |
| Space a f | Focus the last agent |
| Space a b | Add the current file to the last agent |
| Space a s in Visual mode | Send the selected range to the last agent |
| Space a a / Space a d | Accept / reject Claude’s proposed diff |
| Space a r | Review the active checkout in Diffview |
| Space a p | Switch projects with their files and chats |
| Space a i | Attach a file, directory, diagnostics or diff |
| Space a t | Inspect the task queue and results |
| Space a u | Show usage and available limits |

Provider shortcuts return to the last chat you used with that provider. Claude is the initial target. The [Claude Code plugin](https://github.com/coder/claudecode.nvim) handles IDE mentions and side-by-side proposals for one Claude chat per Neovim instance. Its local WebSocket bridge stays off at startup. Use `:ClaudeCodeStop` to stop it. Additional Claude chats, Codex and Antigravity receive the path, line range and selection as an editable paste in the selected terminal. Review edits in their native CLI prompts.

## Workspaces

1. **Restore a conversation.** Chat workspaces save on normal exit. Use `:AgentSave` for an explicit checkpoint, then `:AgentRestore` in the same project. Neovim saves paths, splits, cursor positions, the sidebar and session identifiers as private JSON under its state directory. The CLI keeps its own history. A fresh or unidentifiable chat reopens without history. Unsubmitted text and unsaved file contents stay in memory. Submitted tasks run independently of this checkpoint.
2. **Isolate edits.** With an agent selected, `:AgentWorktree Retry` starts another chat on a new Git branch at the current HEAD. Local uncommitted files stay in the original checkout. `:AgentBrowse` opens the chat’s directory in Oil. Set `NVIM_AGENT_WORKTREES` to choose a storage directory. Worktrees persist after exit. Use `git worktree list` to find them.
3. **Review.** Use `:AgentReview` from the editor. In the editable file on the right, **Space h s** stages a hunk and **Space h r** asks before discarding a working hunk. Save any buffer edits, then use `:DiffviewClose`. For an isolated chat, `:AgentApply` checks and applies the changes between the original base and the worktree index, including commits and staged changes. It asks first and refuses dirty destination files. The applied changes remain unstaged. In a shared checkout, review includes all contributors’ changes.
4. **Read the tabs.** A star (`*`) means running, `?` signals a possible approval, `+` indicates activity ended, and `!` indicates a detected failure. Interactive badges infer state from terminal cues. Check the CLI before relying on a result. The queue uses process events.
5. **Switch projects.** `:AgentProject` lists open projects, saved workspaces and source directories. `:AgentProject /path/to/repo` opens one directly. Each project has its own tab and working directory. Switching leaves active terminals running.
6. **Send context.** `:AgentContext directory` sends a directory reference. `:AgentContext diagnostics` collects project diagnostics, and `:AgentContext diff` attaches the tracked working diff against HEAD or the isolated base. Large text pastes ask before truncation at 32 KiB. Review the draft before pressing Enter.
7. **Queue jobs.** `:AgentTask` submits a background job. **Space a t** shows the [queue and results](#background-jobs) for the active checkout.
8. **Check usage.** `:AgentUsage` reads local session accounting, worker totals and, when installed, `agy usage`. Codex context is an approximation from the last turn. Limits are provider snapshots. Antigravity quota groups refer to that account only. Missing measurements show as `n/a`. Close either report with **q**.

## Editor

**-** opens Oil in the parent directory. **Space x x** toggles Trouble diagnostics. Native LSP uses installed servers for C/C++, Lua, Rust, Go, Python and TypeScript/JavaScript. **gd** jumps to a definition, **grr** lists references and **grn** renames. Editor-local binaries in `nvim/lsp/bin` under the data directory take precedence over PATH. Snacks supplies pickers. The tree and chat pane are the only permanent sidebars.

## Background jobs

Submitted tasks keep running when Neovim closes. A detached process starts on demand for each active checkout and exits when its queue drains. Two jobs can run at once across local editors sharing the same state directory.

| Command | Action |
| --- | --- |
| `:AgentTask agy --model gemini-4-neon-high Review the retry logic` | Start a job and return its ID |
| `:AgentTask codex --after 12 --worktree Implement the agreed fix` | Wait for task 12, then work on an isolated branch |
| `:AgentTasks` | Show active jobs and the 20 most recent entries, including after a restart |
| `:AgentTasks 12` | Read the full result |
| `:AgentSend 12 Check cancellation too` | Queue a follow-up on the same native session |
| `:AgentStop 12` | Cancel a running or queued job and its pending follow-ups |
| `:AgentBrowse 12`, `:AgentReview 12`, `:AgentApply 12` | Browse, review or apply a worker’s isolated changes |

Use the IDs returned in your checkout. Each `--after` adds a prerequisite and passes up to 8 KiB of its result to the dependent job. A failed or canceled prerequisite blocks that job.

The queue stores results, session IDs, usage and worktree paths in `$XDG_STATE_HOME/nvim/agent-jobs/jobs.sqlite3`, normally `~/.local/state/nvim/agent-jobs/jobs.sqlite3`. The file is local, unencrypted and mode 0600. The runner removes each queued prompt when it claims it. Editor and provider histories have separate retention settings. Keep credentials out of prompts.

Interactive chats close with the terminal. Background tasks survive an editor crash. If the machine reboots or the runner itself dies, the next queue access marks unfinished tasks failed. Check the checkout before retrying. The runner never silently repeats a task after an interruption.

## Cross-provider workers

The [nvim-agent skill](skills/nvim-agent/SKILL.md) lets a parent CLI launch another provider using the local executable and its existing login. Ask, for example, “Have Codex review this diff and agy check the edge cases. Wait for both and summarize.” Workers share the working tree by default. Use separate worktrees for overlapping edits.

The agent in any chat can run these shell commands. Use the ID returned by `start`.

```sh
nvim-agent start claude 'Review the current diff without editing files.'
nvim-agent start codex --after 1 --worktree 'Implement the agreed changes.'
nvim-agent list
nvim-agent wait 1 --timeout 30
nvim-agent read 1
nvim-agent send 1 'Check the new tests as well.'
nvim-agent stop 1
```

From an ordinary shell, run the helper in the checkout using `~/.config/nvim/bin/nvim-agent list` or the corresponding path in your clone. Neovim sets the checkout and PATH for its agent terminals. Sessions in the same checkout share the queue, including across editor restarts. This does not attach to private subagents or unrelated T3 Code threads. Headless workers cannot answer interactive approval requests. Use the interactive pane when a task requires approval.

## Installation

Use Neovim 0.12 on Linux, Git, curl and Python 3.10+ with SQLite support. Icons use a [Nerd Font](https://www.nerdfonts.com/). Install and sign in to the CLIs you use. For a fresh config directory, run

```sh
git clone https://github.com/krisyotam/nvim ~/.config/nvim
cd ~/.config/nvim
for dir in "${CODEX_HOME:-$HOME/.codex}/skills" "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills" "$HOME/.gemini/config/skills"; do
  mkdir -p "$dir"
  ln -sT "$PWD/skills/nvim-agent" "$dir/nvim-agent"
done
nvim
```

The first launch installs vim-plug and missing plugins. The shared entry point for the existing dotfile profiles is `profiles.lua`. Those profiles use the checkout at `~/src/nvim` and the native packages in `~/.local/share/nvim/site/pack/coding`. The writing profile retains Goyo, Pencil and its own explorer.

Run `python3 -B -m unittest discover -s tests -v` from the repo to exercise queue recovery, cancellation, dependency ordering and checkout isolation with local test CLIs. No signed-in provider is needed.
