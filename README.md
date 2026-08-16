# 🚀 AI CLI Agents Installer

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Interactive Bash / PowerShell installer for terminal-based AI coding agents.
Detects and installs Node.js if it is missing, then installs whichever agents you pick — from a
keyboard-driven menu or straight from the command line.

```
 AI CLI Agents Installer
 › [*] OpenCode            not installed
   [ ] Claude Code         installed
   [*] Gemini CLI          not installed
   [ ] Codex CLI           not installed
   [ ] GitHub Copilot CLI  not installed
 ↑0 ↓13
 ↑/↓ move  Space select  a all  Enter install  q quit
```

---

## 📦 Installation

### Linux / macOS (Bash)

```bash
git clone https://github.com/Lord93jdiso/ai-cli-agents-installer
cd ai-cli-agents-installer
chmod +x install-ai-agents.sh
./install-ai-agents.sh
```

### Windows (PowerShell)

```powershell
git clone https://github.com/Lord93jdiso/ai-cli-agents-installer
cd ai-cli-agents-installer
powershell -ExecutionPolicy Bypass -File .\install-ai-agents.ps1
```

---

## ⌨️ Usage

### Menu keys

| Key | Action |
| --- | --- |
| `↑` / `↓` (or `j` / `k` in Bash) | Move |
| `Space` | Select / deselect |
| `a` | Select all / none |
| `Enter` | Install selected |
| `q` / `Esc` | Quit |

### Non-interactive

```bash
./install-ai-agents.sh --list                # show supported agents
./install-ai-agents.sh --install claude,codex # install specific agents
./install-ai-agents.sh --all                 # install everything
./install-ai-agents.sh --help
```

```powershell
.\install-ai-agents.ps1 -List
.\install-ai-agents.ps1 -Install claude,codex
.\install-ai-agents.ps1 -All
Get-Help .\install-ai-agents.ps1 -Full
```

---

## 🤖 Supported agents

| Agent | Command | Installed via |
| --- | --- | --- |
| OpenCode | `opencode` | npm `opencode-ai` |
| Claude Code | `claude` | npm `@anthropic-ai/claude-code` |
| Gemini CLI | `gemini` | npm `@google/gemini-cli` |
| Codex CLI | `codex` | npm `@openai/codex` |
| GitHub Copilot CLI | `copilot` | npm `@github/copilot` |
| Aider | `aider` | Python (`uv` / `pipx` / `pip` → `aider-chat`) |
| Qwen Code | `qwen` | npm `@qwen-code/qwen-code` |
| Crush | `crush` | npm `@charmland/crush` |
| Cline CLI | `cline` | npm `cline` |
| Kilo Code CLI | `kilo` | npm `@kilocode/cli` |
| Goose | `goose` | official install script |
| Antigravity CLI | `agy` | official install script |
| Grok Build | `grok` | official install script |
| Kimi Code | `kimi` | npm `@moonshot-ai/kimi-code` |
| Pi | `pi` | npm `@earendil-works/pi-coding-agent` |
| MiMo Code | `mimo` | npm `@mimo-ai/cli` |
| Codebuff | `codebuff` | npm `codebuff` |
| Amp Code | `amp` | official install script |

> **Note:** Aider is a Python application, not an npm package — the scripts install `aider-chat`
> with `uv`, `pipx` or `pip` (in that order of preference).

---

## 🔧 Requirements

* **Linux / macOS:** Bash 3.2+, `curl`, and `sudo` rights if Node.js has to be installed system-wide.
* **Windows:** Windows PowerShell 5.1 or PowerShell 7+. Node.js is installed via winget, Chocolatey,
  Scoop, or the official MSI as a fallback.
* Python 3 only if you want Aider.

---

## 🩺 Troubleshooting

**`command not found` right after a successful install** — the shell has not picked up the new
`PATH` yet. Run `source ~/.zshrc` (or `~/.bashrc`), or open a new terminal. On Windows, open a new
console.

**`EACCES` / permission errors from npm** — the Bash script automatically switches npm to a
user-local prefix (`~/.npm-global`) and appends it to your shell rc file when the global prefix is
not writable. No `sudo npm install -g` needed.

**PowerShell refuses to run the script** — use
`powershell -ExecutionPolicy Bypass -File .\install-ai-agents.ps1`, or run
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` once.

**Garbled characters in the Windows console** — the script auto-enables VT/ANSI support and falls
back to a plain-text menu when that is not possible; Windows Terminal is recommended.

---

## 🗑 Uninstalling an agent

```bash
npm uninstall -g @anthropic-ai/claude-code   # npm-based agents
uv tool uninstall aider-chat                 # or: pipx uninstall aider-chat
```

---

## ✅ CI

The lint/smoke-test workflow lives in [`ci/lint.yml`](ci/lint.yml); copy it to
`.github/workflows/lint.yml` to enable it (see [ci/README.md](ci/README.md)).

## 🤝 Contributing

Adding an agent is a one-line change in both scripts — see [CONTRIBUTING.md](CONTRIBUTING.md).

## 📄 License

[MIT](LICENSE)
