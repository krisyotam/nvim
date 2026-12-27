## Kris's guide to **Neovim** configuration

#### Build off of mine, or start your own!

<br>

> Before starting, ensure you have:
> - **neovim** (duh)
> - a [patched font](https://www.nerdfonts.com/) and a terminal that supports glyphs

<br> 

### Writing Light and Writing Dark

Press **Space p** to switch. The setting persists in the Neovim state directory across `nvim`, `code` and `write`. Writing Dark uses the original writing colors. Writing Light pairs the same monochrome text with Kenya Hara paper and ink. The older themes are in [theme/](theme/).

![Writing Light with the file tree, editor and Codex pane](screenshots/nvim-writing-light.png)

![Writing Dark with the same file and Codex selection](screenshots/nvim-writing-dark.png)

### Agent chats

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

### Workspaces

1. **Restore a conversation.** Chat workspaces save on normal exit. Use `:AgentSave` for an explicit checkpoint, then `:AgentRestore` in the same project. Neovim saves paths, splits, cursor positions, the sidebar and session identifiers as private JSON under its state directory. The CLI keeps its own history. A fresh or unidentifiable chat reopens without history. Unsubmitted text, unsaved file contents and running jobs are outside the checkpoint.
2. **Isolate edits.** With an agent selected, `:AgentWorktree Retry` starts another chat on a new Git branch at the current HEAD. Local uncommitted files stay in the original checkout. `:AgentBrowse` opens the chat’s directory in Oil. Set `NVIM_AGENT_WORKTREES` to choose a storage directory. Worktrees persist after exit. Use `git worktree list` to find them.
3. **Review.** Use `:AgentReview` from the editor. In the editable file on the right, **Space h s** stages a hunk and **Space h r** asks before discarding a working hunk. Save any buffer edits, then use `:DiffviewClose`. For an isolated chat, `:AgentApply` checks and applies the changes between the original base and the worktree index, including commits and staged changes. It asks first and refuses dirty destination files. The applied changes remain unstaged. In a shared checkout, review includes all contributors’ changes.
4. **Read the tabs.** A star (`*`) means running, `?` signals a possible approval, `+` indicates activity ended, and `!` indicates a detected failure. Interactive badges infer state from terminal cues. Check the CLI before relying on a result. The queue uses process events.
5. **Switch projects.** `:AgentProject` lists open projects, saved workspaces and source directories. `:AgentProject /path/to/repo` opens one directly. Each project has its own tab and working directory. Switching leaves active terminals running.
6. **Send context.** `:AgentContext directory` sends a directory reference. `:AgentContext diagnostics` collects project diagnostics, and `:AgentContext diff` attaches the tracked working diff against HEAD or the isolated base. Large text pastes ask before truncation at 32 KiB. Review the draft before pressing Enter.
7. **Queue jobs.** `:AgentTask agy --model gemini-4-neon-high Review the error path without edits` creates a task. If its ID is 1, `:AgentTask codex --after 1 Propose a regression test` waits for success and receives the first 8 KiB of its result. Repeat `--after` for multiple prerequisites. Failed or canceled prerequisites block dependents. Two jobs can run concurrently across this editor. `:AgentSend 1 Check edge cases` queues a follow-up on the same session. `:AgentStop 1` cancels. `--worktree` gives a worker its own checkout. Use the task number with `:AgentBrowse 1`, `:AgentReview 1` or `:AgentApply 1`. Tasks belong to the selected checkout and end with the editor.
8. **Check usage.** `:AgentUsage` reads local session accounting, worker totals and, when installed, `agy usage`. Codex context is an approximation from the last turn. Limits are provider snapshots. Antigravity quota groups refer to that account only. Missing measurements show as `n/a`. Close either report with **q**.

### Editor

**-** opens Oil in the parent directory. **Space x x** toggles Trouble diagnostics. Native LSP uses installed servers for C/C++, Lua, Rust, Go, Python and TypeScript/JavaScript. **gd** jumps to a definition, **grr** lists references and **grn** renames. Editor-local binaries in `nvim/lsp/bin` under the data directory take precedence over PATH. Snacks supplies pickers. The tree and chat pane are the only permanent sidebars.

### Cross-provider workers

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

The editor owns the job list for this project. A different pane in the same editor can follow up on a finished session or stop a running job. Closing Neovim ends the jobs. This does not attach to private subagents or unrelated T3 Code threads. Headless workers cannot answer interactive approval requests. Use the interactive pane when a task requires approval.

### Standalone setup

Use Neovim 0.12 on Linux, Git, curl and Python 3. Install and sign in to the CLIs you want to use. For a fresh config directory, run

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

### Starting your own config:

Yes, there are a lot of choices! But don't worry, you can easily change your mind later.

**1. Do you want:**
* Minimal?
* Power User?
* Full IDE?

An example directory structure and plugin configuration for each of those is included below.

**2. Choose directory structure**
- If you prefer vimscript, use an `init.vim`
- Otherwise, use an `init.lua`
- If you intend to have a lot of plugins or want a neater structure, split into separate files
    * You can always expand to more files later

**3. Pick plugin manager**
- [vim-plug](https://github.com/junegunn/vim-plug) is a minimal option
- [lazy.nvim](https://github.com/folke/lazy.nvim) is more feature-rich
- or [several other choices](https://github.com/rockerBOO/awesome-neovim?tab=readme-ov-file#plugin-manager)

**4. Pick plugins** 
- [Awesome neovim plugins list](https://github.com/rockerBOO/awesome-neovim)
- See below for a rough guide on types of plugins

**5. Set mappings, options, and plugin config**
- Use `:help options` or browse [here](https://neovim.io/doc/user/options.html)
- You don't *always* need to configure plugins: most have sensible defaults, and you can set as few or as many opts as you wish.
<br><br>
### the Minimalist (better text editor)
```
~/.config/nvim/
└── init.vim
```

Plugins might include:
- File tree
- Fuzzy finder
- Comment quick toggle
- Surround editing
- Better syntax highlighting
- Probably a color scheme and status line
<br><br>
### the Power User
```
~/.config/nvim/
├── init.lua
└── lua
    ├── core
    │   ├── keymaps.lua
    │   └── options.lua
    └── plugins
        └── plugin.lua
        └── configs.lua
```

Plugins might include:
- Everything above, AND
- LSP & autocompletion
- Snippets
- Git integration
- Faster motions, window management
- Terminal integration
- Project and session management
- Tabline and cursorline
<br><br>
### full IDE (do you even need this guide?)
```
~/.config/nvim/
├── init.lua
├── lazy-lock.json
└── lua
    ├── core
    │   ├── keymaps.lua
    │   ├── options.lua
    │   └── plugins.lua
    ├── plugins
    │   └── lots.lua
    │   └── of.lua
    │   └── plugin.lua
    │   └── configs.lua
    └── UltiSnips
        └── tex.snippets
```

Plugins might include:
- Everything above, AND
- Debugging
- Code runners
- Remote development
- Refactoring
