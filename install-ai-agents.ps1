<#
.SYNOPSIS
    AI CLI Agents Installer for Windows.

.DESCRIPTION
    Installs Node.js (if missing) and lets you pick which terminal AI coding
    agents to install, either from an interactive menu or non-interactively.

.PARAMETER List
    List supported agents and exit.

.PARAMETER All
    Install every supported agent.

.PARAMETER Install
    Comma-separated agents to install by binary name, e.g. -Install claude,codex

.EXAMPLE
    .\install-ai-agents.ps1

.EXAMPLE
    .\install-ai-agents.ps1 -Install claude,codex
#>

#Requires -Version 5.1

[CmdletBinding()]
param(
    [switch]$List,
    [switch]$All,
    [string[]]$Install
)

$ErrorActionPreference = 'Stop'

# ─── Console helpers ──────────────────────────────────────────────────────
function Write-Info    { param([string]$m) Write-Host "[INFO] $m" -ForegroundColor Cyan }
function Write-Ok      { param([string]$m) Write-Host $m -ForegroundColor Green }
function Write-Warn    { param([string]$m) Write-Host $m -ForegroundColor Yellow }
function Write-Err     { param([string]$m) Write-Host $m -ForegroundColor Red }

# Windows PowerShell 5.1 does not enable VT/ANSI sequences by default.
function Enable-VirtualTerminal {
    if ($PSVersionTable.PSVersion.Major -ge 6) { return $true }
    try {
        if (-not ('AiCli.VT' -as [type])) {
            Add-Type -Namespace 'AiCli' -Name 'VT' -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError = true)]
public static extern IntPtr GetStdHandle(int nStdHandle);
[DllImport("kernel32.dll", SetLastError = true)]
public static extern bool GetConsoleMode(IntPtr hConsoleHandle, out uint lpMode);
[DllImport("kernel32.dll", SetLastError = true)]
public static extern bool SetConsoleMode(IntPtr hConsoleHandle, uint dwMode);
'@ -ErrorAction Stop
        }
        $handle = [AiCli.VT]::GetStdHandle(-11)
        $mode = 0
        if (-not [AiCli.VT]::GetConsoleMode($handle, [ref]$mode)) { return $false }
        return [AiCli.VT]::SetConsoleMode($handle, $mode -bor 0x0004)
    } catch {
        return $false
    }
}

# Native commands (npm, winget, ...) write warnings to stderr. With
# $ErrorActionPreference = 'Stop' that becomes a terminating NativeCommandError
# in Windows PowerShell 5.1, so run them with 'Continue' and check the exit code.
function Invoke-Native {
    param([scriptblock]$ScriptBlock)

    $old = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $global:LASTEXITCODE = 0
        & $ScriptBlock 2>&1 | ForEach-Object { Write-Host $_ }
        return ($LASTEXITCODE -eq 0)
    } catch {
        Write-Err "  $_"
        return $false
    } finally {
        $ErrorActionPreference = $old
    }
}

function Test-Administrator {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        return (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole(
            [Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Test-Binary {
    param([string]$Name)
    return [bool](Get-Command $Name -ErrorAction SilentlyContinue)
}

# ─── Agents ───────────────────────────────────────────────────────────────
# Type: npm | ps1 | custom
$Agents = @(
    [pscustomobject]@{ Name = 'OpenCode';           Type = 'npm';    Data = 'opencode-ai';                                                              Binary = 'opencode' }
    [pscustomobject]@{ Name = 'Claude Code';        Type = 'npm';    Data = '@anthropic-ai/claude-code';                                                Binary = 'claude'   }
    [pscustomobject]@{ Name = 'Gemini CLI';         Type = 'npm';    Data = '@google/gemini-cli';                                                       Binary = 'gemini'   }
    [pscustomobject]@{ Name = 'Codex CLI';          Type = 'npm';    Data = '@openai/codex';                                                            Binary = 'codex'    }
    [pscustomobject]@{ Name = 'GitHub Copilot CLI'; Type = 'npm';    Data = '@github/copilot';                                                          Binary = 'copilot'  }
    [pscustomobject]@{ Name = 'Aider';              Type = 'custom'; Data = 'aider';                                                                    Binary = 'aider'    }
    [pscustomobject]@{ Name = 'Qwen Code';          Type = 'npm';    Data = '@qwen-code/qwen-code';                                                     Binary = 'qwen'     }
    [pscustomobject]@{ Name = 'Crush';              Type = 'npm';    Data = '@charmland/crush';                                                         Binary = 'crush'    }
    [pscustomobject]@{ Name = 'Cline CLI';          Type = 'npm';    Data = 'cline';                                                                    Binary = 'cline'    }
    [pscustomobject]@{ Name = 'Kilo Code CLI';      Type = 'npm';    Data = '@kilocode/cli';                                                            Binary = 'kilo'     }
    [pscustomobject]@{ Name = 'Goose';              Type = 'ps1';    Data = 'https://github.com/block/goose/releases/download/stable/download_cli.ps1'; Binary = 'goose'    }
    [pscustomobject]@{ Name = 'Antigravity CLI';    Type = 'ps1';    Data = 'https://antigravity.google/cli/install.ps1';                               Binary = 'agy'      }
    [pscustomobject]@{ Name = 'Grok Build';         Type = 'ps1';    Data = 'https://x.ai/cli/install.ps1';                                             Binary = 'grok'     }
    [pscustomobject]@{ Name = 'Kimi Code';          Type = 'npm';    Data = '@moonshot-ai/kimi-code';                                                   Binary = 'kimi'     }
    [pscustomobject]@{ Name = 'Pi';                 Type = 'npm';    Data = '@earendil-works/pi-coding-agent';                                          Binary = 'pi'       }
    [pscustomobject]@{ Name = 'MiMo Code';          Type = 'npm';    Data = '@mimo-ai/cli';                                                             Binary = 'mimo'     }
    [pscustomobject]@{ Name = 'Codebuff';           Type = 'npm';    Data = 'codebuff';                                                                 Binary = 'codebuff' }
    [pscustomobject]@{ Name = 'Amp Code';           Type = 'ps1';    Data = 'https://ampcode.com/install.ps1';                                          Binary = 'amp'      }
)

$script:selected = @()
$script:current = 0
$script:viewport = 5
$script:scrollOffset = 0

# ─── Node.js ──────────────────────────────────────────────────────────────
function Test-NodeInstalled {
    if (Test-Binary 'node') {
        $ver = (& node --version) 2>$null
        Write-Ok "OK  Node.js $ver already installed"
        return $true
    }
    return $false
}

function Get-LatestNodeMsiUrl {
    try {
        $page = Invoke-WebRequest -UseBasicParsing -Uri 'https://nodejs.org/dist/latest/' -TimeoutSec 30
        $msiFile = ($page.Links | Where-Object { $_.href -like '*-x64.msi' } | Select-Object -First 1).href
        if ($msiFile) { return "https://nodejs.org/dist/latest/$msiFile" }
    } catch {
        Write-Warn 'Could not determine the latest Node.js version, using fallback.'
    }
    # Pinned fallback: must point at a versioned directory, /dist/latest/ only
    # ever holds the current release.
    return 'https://nodejs.org/dist/v22.14.0/node-v22.14.0-x64.msi'
}

function Update-SessionPath {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user    = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = (@($machine, $user, $env:Path) | Where-Object { $_ }) -join ';'
}

function Install-NodeJs {
    Write-Info 'Installing Node.js...'

    if (Test-Binary 'winget') {
        Write-Info 'Trying winget...'
        if (Invoke-Native { winget install --id OpenJS.NodeJS.LTS --source winget --silent --accept-source-agreements --accept-package-agreements }) {
            Update-SessionPath
            if (Test-Binary 'node') { return }
        }
    }

    if (Test-Binary 'choco') {
        Write-Info 'Trying Chocolatey...'
        if (Invoke-Native { choco install nodejs-lts -y }) {
            Update-SessionPath
            if (Test-Binary 'node') { return }
        }
    }

    if (Test-Binary 'scoop') {
        Write-Info 'Trying Scoop...'
        if (Invoke-Native { scoop install nodejs-lts }) {
            Update-SessionPath
            if (Test-Binary 'node') { return }
        }
    }

    Write-Info 'Downloading the Node.js installer...'
    if (-not (Test-Administrator)) {
        Write-Warn 'Not running as Administrator - the MSI installer may prompt for elevation.'
    }

    $url = Get-LatestNodeMsiUrl
    $msi = Join-Path $env:TEMP 'node-installer.msi'
    try {
        Invoke-WebRequest -Uri $url -OutFile $msi -UseBasicParsing
        Write-Info 'Starting installation...'
        $p = Start-Process msiexec -ArgumentList '/i', "`"$msi`"", '/qn', '/norestart' -Wait -PassThru
        if ($p.ExitCode -ne 0) { throw "msiexec exited with code $($p.ExitCode)" }
        Remove-Item $msi -Force -ErrorAction SilentlyContinue
    } catch {
        Write-Err "Node.js installation failed: $_"
        Write-Err 'Install Node.js manually from https://nodejs.org and re-run this script.'
        exit 1
    }
}

function Initialize-Node {
    Write-Host '+--------------------------------------------------+'
    Write-Host '|                Checking Node.js                  |'
    Write-Host '+--------------------------------------------------+'
    Write-Host ''

    if (-not (Test-NodeInstalled)) {
        Write-Warn 'Node.js not found. Installing...'
        Write-Host ''
        Install-NodeJs
        Update-SessionPath
        if (Test-NodeInstalled) {
            Write-Ok 'OK  Node.js installed successfully'
        } else {
            Write-Err 'Node.js installation failed'
            exit 1
        }
    }

    if (-not (Test-Binary 'npm')) {
        Write-Warn 'npm not found - npm-based agents will be skipped.'
    }
    Start-Sleep -Milliseconds 500
}

# ─── Installers ───────────────────────────────────────────────────────────
function Install-Aider {
    # Aider is a Python tool; the npm package called "aider" is an unrelated project.
    if (Test-Binary 'uv') {
        if (Invoke-Native { uv tool install --force aider-chat }) { return $true }
    }
    if (Test-Binary 'pipx') {
        if (Invoke-Native { pipx install --force aider-chat }) { return $true }
    }
    foreach ($py in @('python', 'python3', 'py')) {
        if (Test-Binary $py) {
            if (Invoke-Native { & $py -m pip install --user --upgrade aider-chat }) { return $true }
        }
    }
    Write-Err '  Python 3 is required for Aider - see https://aider.chat/docs/install.html'
    return $false
}

function Install-Agent {
    param([psobject]$Agent)

    switch ($Agent.Type) {
        'npm' {
            if (-not (Test-Binary 'npm')) {
                Write-Err "  npm not found - cannot install $($Agent.Name)"
                return $false
            }
            $pkg = $Agent.Data
            return (Invoke-Native { npm install -g $pkg })
        }
        'ps1' {
            $old = $ErrorActionPreference
            $ErrorActionPreference = 'Continue'
            try {
                $script = Invoke-RestMethod -Uri $Agent.Data -UseBasicParsing
                Invoke-Expression "& { $script }"
                return $true
            } catch {
                Write-Err "  $_"
                return $false
            } finally {
                $ErrorActionPreference = $old
            }
        }
        'custom' {
            if ($Agent.Data -eq 'aider') { return (Install-Aider) }
            Write-Err "  Unknown custom installer: $($Agent.Data)"
            return $false
        }
        default {
            Write-Err "  Unknown installer type: $($Agent.Type)"
            return $false
        }
    }
}

function Install-Selected {
    if ($script:selected.Count -eq 0) {
        Write-Warn 'Nothing selected.'
        return
    }

    $done = @()
    $failed = @()

    Write-Host ''
    Write-Host 'Installing selected agents:'
    Write-Host ''

    foreach ($idx in $script:selected) {
        $agent = $Agents[$idx]
        Write-Info "-> Installing $($agent.Name)..."

        if (Install-Agent -Agent $agent) {
            Update-SessionPath
            if (Test-Binary $agent.Binary) {
                Write-Ok "  OK  $($agent.Name) installed"
            } else {
                Write-Warn "  !   $($agent.Name) installed, but '$($agent.Binary)' is not in PATH yet"
            }
            $done += $agent
        } else {
            Write-Err "  X   Error installing $($agent.Name)"
            $failed += $agent.Name
        }
        Write-Host ''
    }

    if ($failed.Count -eq 0) {
        Write-Ok 'Installation complete!'
    } else {
        Write-Warn "Finished with errors: $($failed -join ', ')"
    }
    Write-Warn 'Restart the terminal or open a new console so PATH changes apply.'

    if ($done.Count -gt 0) {
        Write-Host ''
        Write-Host 'Run commands:'
        foreach ($a in $done) {
            Write-Host "  $ $($a.Binary)" -ForegroundColor Cyan
        }
    }
}

# ─── Menu ─────────────────────────────────────────────────────────────────
function Update-ScrollOffset {
    $maxOffset = [Math]::Max(0, $Agents.Count - $script:viewport)
    if ($script:current -lt $script:scrollOffset) { $script:scrollOffset = $script:current }
    if ($script:current -ge ($script:scrollOffset + $script:viewport)) {
        $script:scrollOffset = $script:current - $script:viewport + 1
    }
    if ($script:scrollOffset -gt $maxOffset) { $script:scrollOffset = $maxOffset }
    if ($script:scrollOffset -lt 0) { $script:scrollOffset = 0 }
}

function Show-Menu {
    $total = $Agents.Count
    $offset = $script:scrollOffset
    $end = [Math]::Min($offset + $script:viewport, $total)

    $out = " $($script:bold)AI CLI Agents Installer$($script:reset)$($script:clr)`n"

    for ($i = $offset; $i -lt $end; $i++) {
        $agent = $Agents[$i]
        $installed = Test-Binary $agent.Binary
        $statusText = if ($installed) { 'installed' } else { 'not installed' }
        $sc = if ($installed) { $script:green } else { $script:red }
        $check = if ($script:selected -contains $i) { '*' } else { ' ' }
        $mark = if ($i -eq $script:current) { '>' } else { ' ' }

        $out += " $($script:blue)$mark$($script:reset) [$check] $($agent.Name) $sc$statusText$($script:reset)$($script:clr)`n"
    }

    $remaining = $total - $end
    if ($offset -gt 0 -or $remaining -gt 0) {
        $out += " $($script:yellow)^$offset v$remaining$($script:reset)$($script:clr)`n"
    } else {
        $out += "$($script:clr)`n"
    }

    $out += " $($script:bold)Up/Down$($script:reset) move  $($script:bold)Space$($script:reset) select  $($script:bold)A$($script:reset) all  $($script:bold)Enter$($script:reset) install  $($script:bold)Q$($script:reset) quit$($script:clr)"
    [Console]::Write($out)
}

function Start-Menu {
    if ([Console]::IsInputRedirected) {
        Write-Err 'The interactive menu requires a console.'
        Write-Warn 'Non-interactive usage: .\install-ai-agents.ps1 -Install claude,codex'
        exit 1
    }

    $menuStartRow = [Console]::CursorTop
    [Console]::CursorVisible = $false
    $running = $true

    try {
        while ($running) {
            if ([Console]::CursorTop -ne $menuStartRow) {
                $row = [Math]::Max(0, [Math]::Min($menuStartRow, [Console]::BufferHeight - 1))
                [Console]::SetCursorPosition(0, $row)
            }
            Show-Menu
            # keep the anchor correct even if the console buffer scrolled
            $menuStartRow = [Console]::CursorTop - ($script:viewport + 2)

            $key = [Console]::ReadKey($true)
            switch ($key.Key) {
                'UpArrow' {
                    $script:current--
                    if ($script:current -lt 0) { $script:current = $Agents.Count - 1 }
                    Update-ScrollOffset
                }
                'DownArrow' {
                    $script:current++
                    if ($script:current -ge $Agents.Count) { $script:current = 0 }
                    Update-ScrollOffset
                }
                'Spacebar' {
                    if ($script:selected -contains $script:current) {
                        # @() keeps this an array even when a single item is left,
                        # otherwise "+=" would do integer addition later on.
                        $script:selected = @($script:selected | Where-Object { $_ -ne $script:current })
                    } else {
                        $script:selected = @($script:selected) + $script:current
                    }
                }
                'A' {
                    if ($script:selected.Count -eq $Agents.Count) {
                        $script:selected = @()
                    } else {
                        $script:selected = @(0..($Agents.Count - 1))
                    }
                }
                'Enter' {
                    $running = $false
                    [Console]::CursorVisible = $true
                    Write-Host ''
                    Write-Host ''
                    if ($script:selected.Count -gt 0) {
                        Install-Selected
                    } else {
                        Write-Warn 'Exiting...'
                    }
                }
                'Q' {
                    $running = $false
                    [Console]::CursorVisible = $true
                    Write-Host ''
                    Write-Host ''
                    Write-Warn 'Exiting...'
                }
                'Escape' {
                    $running = $false
                    [Console]::CursorVisible = $true
                    Write-Host ''
                    Write-Host ''
                    Write-Warn 'Exiting...'
                }
            }
        }
    } finally {
        [Console]::CursorVisible = $true
    }
}

function Select-AgentsByName {
    param([string[]]$Csv)

    $result = @()
    foreach ($raw in (($Csv -join ',') -split ',')) {
        $wanted = $raw.Trim()
        if (-not $wanted) { continue }

        $idx = -1
        for ($i = 0; $i -lt $Agents.Count; $i++) {
            if ($Agents[$i].Binary -eq $wanted -or $Agents[$i].Name -eq $wanted) { $idx = $i; break }
        }
        if ($idx -lt 0) {
            Write-Err "Unknown agent: $wanted (use -List to see all)"
            exit 1
        }
        if ($result -notcontains $idx) { $result += $idx }
    }

    if ($result.Count -eq 0) {
        Write-Err 'No agents given.'
        exit 1
    }
    return $result
}

# ─── Main ─────────────────────────────────────────────────────────────────
if ($List) {
    Write-Host 'Supported agents:'
    foreach ($a in $Agents) {
        Write-Host ("  {0,-20} {1}" -f $a.Binary, $a.Name)
    }
    return
}

$vt = Enable-VirtualTerminal
$esc = [char]27
if ($vt) {
    $script:bold   = "$esc[1m"
    $script:reset  = "$esc[0m"
    $script:green  = "$esc[32m"
    $script:red    = "$esc[31m"
    $script:blue   = "$esc[34m"
    $script:yellow = "$esc[33m"
    $script:clr    = "$esc[K"
} else {
    $script:bold = ''; $script:reset = ''; $script:green = ''; $script:red = ''
    $script:blue = ''; $script:yellow = ''; $script:clr = ''
}

Initialize-Node

if ($All) {
    $script:selected = @(0..($Agents.Count - 1))
    Install-Selected
    return
}

if ($Install) {
    $script:selected = @(Select-AgentsByName -Csv $Install)
    Install-Selected
    return
}

Start-Menu
