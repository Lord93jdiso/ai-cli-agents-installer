# Contributing

Thanks for helping out! This repo is two scripts — keep them dependency-free and portable.

## Adding a new agent

Add one entry to **both** scripts so Linux/macOS and Windows stay in sync.

`install-ai-agents.sh` — add to the `AGENTS` array:

```bash
"Display Name|npm:package-name|binary"
# or
"Display Name|curl:https://example.com/install.sh|binary"
# or, for something special, "Display Name|custom:key|binary" + a handler in install_agent()
```

`install-ai-agents.ps1` — add to the `$Agents` array:

```powershell
[pscustomobject]@{ Name = 'Display Name'; Type = 'npm'; Data = 'package-name'; Binary = 'binary' }
# Type can be: npm | ps1 (remote PowerShell installer) | custom
```

Then update the agents table in `README.md`.

### Checklist

* [ ] The npm package really is the official one (`npm view <pkg>` — beware of name squatters).
* [ ] Install URLs are HTTPS and point at an official domain or repository.
* [ ] `binary` matches the command the agent actually installs.
* [ ] Both scripts list the agent.

## Local checks

```bash
bash -n install-ai-agents.sh
shellcheck -S style install-ai-agents.sh
./install-ai-agents.sh --list
```

```powershell
Invoke-ScriptAnalyzer -Path .\install-ai-agents.ps1 -Severity Error,Warning
.\install-ai-agents.ps1 -List
```

CI runs the same checks on Ubuntu and Windows — see [`ci/lint.yml`](ci/lint.yml).

## Style

* Bash: 4-space indent, `[[ ]]` tests, quote your variables, keep ShellCheck clean.
* PowerShell: approved verbs, 4-space indent, keep the file UTF-8 **with BOM** (Windows
  PowerShell 5.1 misreads non-ASCII otherwise).
* Never run native commands with `$ErrorActionPreference = 'Stop'` without going through
  `Invoke-Native` — npm writes warnings to stderr and would abort the script.
