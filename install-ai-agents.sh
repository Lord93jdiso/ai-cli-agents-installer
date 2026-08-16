#!/usr/bin/env bash
# AI CLI Agents Installer — macOS & Linux
# Installs Node.js (if missing) and lets you pick which AI coding agents to install.
#
# Usage:
#   ./install-ai-agents.sh              interactive menu
#   ./install-ai-agents.sh --list       list supported agents
#   ./install-ai-agents.sh --all        install every agent
#   ./install-ai-agents.sh -i claude,codex
#   ./install-ai-agents.sh --help

set -o pipefail

# ─── Colors ───────────────────────────────────────────────────────────────
if [[ -t 1 && "${NO_COLOR:-}" == "" ]]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    CYAN='\033[0;36m'
    BOLD='\033[1m'
    NC='\033[0m'
else
    RED=''; GREEN=''; YELLOW=''; BLUE=''; CYAN=''; BOLD=''; NC=''
fi

# ─── Agents ───────────────────────────────────────────────────────────────
# Format: "Display name|<npm|curl|custom>:<payload>|binary"
AGENTS=(
    "OpenCode|npm:opencode-ai|opencode"
    "Claude Code|npm:@anthropic-ai/claude-code|claude"
    "Gemini CLI|npm:@google/gemini-cli|gemini"
    "Codex CLI|npm:@openai/codex|codex"
    "GitHub Copilot CLI|npm:@github/copilot|copilot"
    "Aider|custom:aider|aider"
    "Qwen Code|npm:@qwen-code/qwen-code|qwen"
    "Crush|npm:@charmland/crush|crush"
    "Cline CLI|npm:cline|cline"
    "Kilo Code CLI|npm:@kilocode/cli|kilo"
    "Goose|curl:https://github.com/block/goose/releases/download/stable/download_cli.sh|goose"
    "Antigravity CLI|curl:https://antigravity.google/cli/install.sh|agy"
    "Grok Build|curl:https://x.ai/cli/install.sh|grok"
    "Kimi Code|npm:@moonshot-ai/kimi-code|kimi"
    "Pi|npm:@earendil-works/pi-coding-agent|pi"
    "MiMo Code|npm:@mimo-ai/cli|mimo"
    "Codebuff|npm:codebuff|codebuff"
    "Amp Code|curl:https://ampcode.com/install.sh|amp"
)

SELECTED=()
CURRENT=0
VIEWPORT=5
SCROLL_OFFSET=0
MENU_HEIGHT=$((VIEWPORT + 3))
TUI_ACTIVE=0

hide_cursor() { [[ $TUI_ACTIVE -eq 1 ]] && printf '\033[?25l'; }
show_cursor() { printf '\033[?25h'; }

cleanup() {
    if [[ $TUI_ACTIVE -eq 1 ]]; then
        show_cursor
        printf '\033[0m'
        stty echo 2>/dev/null
        TUI_ACTIVE=0
    fi
}
trap cleanup EXIT INT TERM

die() {
    echo -e "${RED}$*${NC}" >&2
    exit 1
}

# ─── Node.js ──────────────────────────────────────────────────────────────
check_node() {
    if command -v node >/dev/null 2>&1; then
        echo -e "${GREEN}✓ Node.js $(node --version) already installed${NC}"
        return 0
    fi
    return 1
}

install_node_macos() {
    if command -v brew >/dev/null 2>&1; then
        echo -e "${BLUE}Installing Node.js via Homebrew...${NC}"
        brew install node
        return $?
    fi

    if command -v port >/dev/null 2>&1; then
        echo -e "${BLUE}Installing Node.js via MacPorts...${NC}"
        sudo port install nodejs22
        return $?
    fi

    echo -e "${YELLOW}Homebrew not found. Downloading the official Node.js installer...${NC}"
    local arch pkg url tmp
    case "$(uname -m)" in
        arm64) arch="arm64" ;;
        *)     arch="x64" ;;
    esac

    tmp="$(mktemp -d)"
    url="https://nodejs.org/dist/latest-v22.x/"
    pkg=$(curl -fsSL "$url" 2>/dev/null | grep -o "node-v[0-9.]*-${arch}\.pkg" | head -n1)
    if [[ -z "$pkg" ]]; then
        echo -e "${RED}Could not determine the latest Node.js version.${NC}"
        echo -e "${RED}Please install Node.js manually from https://nodejs.org${NC}"
        return 1
    fi

    echo -e "${BLUE}Downloading $pkg ...${NC}"
    curl -fsSL "${url}${pkg}" -o "$tmp/node.pkg" || return 1
    echo -e "${BLUE}Installing (sudo password may be required)...${NC}"
    sudo installer -pkg "$tmp/node.pkg" -target /
    local rc=$?
    rm -rf "$tmp"
    return $rc
}

install_node_linux() {
    if command -v apt-get >/dev/null 2>&1; then
        echo -e "${BLUE}Installing Node.js via apt...${NC}"
        curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash - && \
            sudo apt-get install -y nodejs
    elif command -v dnf >/dev/null 2>&1; then
        echo -e "${BLUE}Installing Node.js via dnf...${NC}"
        curl -fsSL https://rpm.nodesource.com/setup_lts.x | sudo -E bash - && \
            sudo dnf install -y nodejs
    elif command -v yum >/dev/null 2>&1; then
        echo -e "${BLUE}Installing Node.js via yum...${NC}"
        curl -fsSL https://rpm.nodesource.com/setup_lts.x | sudo -E bash - && \
            sudo yum install -y nodejs
    elif command -v pacman >/dev/null 2>&1; then
        echo -e "${BLUE}Installing Node.js via pacman...${NC}"
        sudo pacman -S --noconfirm nodejs npm
    elif command -v zypper >/dev/null 2>&1; then
        echo -e "${BLUE}Installing Node.js via zypper...${NC}"
        sudo zypper install -y nodejs npm
    elif command -v apk >/dev/null 2>&1; then
        echo -e "${BLUE}Installing Node.js via apk...${NC}"
        sudo apk add --no-cache nodejs npm
    else
        echo -e "${RED}Package manager not supported.${NC}"
        echo -e "${RED}Install Node.js manually from https://nodejs.org${NC}"
        return 1
    fi
}

install_node() {
    case "$(uname -s)" in
        Darwin) install_node_macos ;;
        Linux)  install_node_linux ;;
        *)      die "Unsupported OS: $(uname -s). Use install-ai-agents.ps1 on Windows." ;;
    esac
}

ensure_node() {
    echo ""
    echo -e "${BOLD}${CYAN}╔══════════════════════════════════════════════════╗${NC}"
    echo -e "${BOLD}${CYAN}║               Checking Node.js                   ║${NC}"
    echo -e "${BOLD}${CYAN}╚══════════════════════════════════════════════════╝${NC}"
    echo ""

    if check_node; then
        ensure_npm_prefix
        return
    fi

    echo -e "${YELLOW}Node.js not found. Installing...${NC}"
    echo ""
    install_node
    echo ""
    hash -r 2>/dev/null
    if check_node; then
        echo -e "${GREEN}✓ Node.js installed successfully${NC}"
    else
        die "Node.js installation failed. Install it manually from https://nodejs.org"
    fi
    ensure_npm_prefix
    sleep 1
}

ensure_npm_prefix() {
    command -v npm >/dev/null 2>&1 || {
        echo -e "${YELLOW}⚠ npm not found — npm-based agents will be skipped.${NC}"
        return
    }

    local prefix
    prefix=$(npm config get prefix 2>/dev/null)
    [[ -z "$prefix" || "$prefix" == "undefined" ]] && return
    [[ -w "$prefix" ]] && return

    echo -e "${YELLOW}Directory $prefix is not writable.${NC}"
    echo -e "${BLUE}Setting up a user-local npm prefix in ~/.npm-global...${NC}"
    mkdir -p "$HOME/.npm-global"
    npm config set prefix "$HOME/.npm-global"

    local rc
    if [[ -n "${ZSH_VERSION:-}" || "${SHELL:-}" == *zsh ]]; then
        rc="$HOME/.zshrc"
    elif [[ -f "$HOME/.bashrc" ]]; then
        rc="$HOME/.bashrc"
    else
        rc="$HOME/.profile"
    fi

    if ! grep -q '\.npm-global/bin' "$rc" 2>/dev/null; then
        # shellcheck disable=SC2016  # the line must stay literal inside the rc file
        echo 'export PATH="$HOME/.npm-global/bin:$PATH"' >> "$rc"
        echo -e "${GREEN}✓ PATH added to $rc${NC}"
    fi
    export PATH="$HOME/.npm-global/bin:$PATH"
    echo -e "${GREEN}✓ npm configured for user-local installation${NC}"
    echo ""
}

# ─── Installers ───────────────────────────────────────────────────────────
install_aider() {
    # Aider is a Python tool — the npm package named "aider" is an unrelated project.
    if command -v uv >/dev/null 2>&1; then
        uv tool install --force aider-chat && return 0
    fi
    if command -v pipx >/dev/null 2>&1; then
        pipx install --force aider-chat && return 0
    fi
    local py=""
    for candidate in python3 python; do
        command -v "$candidate" >/dev/null 2>&1 && { py="$candidate"; break; }
    done
    if [[ -z "$py" ]]; then
        echo -e "${RED}  ✗ Python 3 is required for Aider (see https://aider.chat/docs/install.html)${NC}"
        return 1
    fi
    "$py" -m pip install --user --upgrade aider-chat
}

install_agent() {
    local name="$1" inst="$2" binary="$3"

    case "$inst" in
        npm:*)
            local pkg="${inst#npm:}"
            command -v npm >/dev/null 2>&1 || {
                echo -e "${RED}  ✗ npm not found — cannot install $name${NC}"
                return 1
            }
            npm install -g "$pkg"
            ;;
        curl:*)
            local url="${inst#curl:}"
            command -v curl >/dev/null 2>&1 || {
                echo -e "${RED}  ✗ curl not found. Install curl and try again.${NC}"
                return 1
            }
            curl -fsSL "$url" | bash
            ;;
        custom:aider)
            install_aider
            ;;
        *)
            echo -e "${RED}  ✗ Unknown installer type for $name: $inst${NC}"
            return 1
            ;;
    esac
}

install_selected() {
    if [[ ${#SELECTED[@]} -eq 0 ]]; then
        echo -e "${YELLOW}Nothing selected.${NC}"
        return
    fi

    local installed_agents=()
    local failed_agents=()

    echo ""
    echo -e "${BOLD}Installing selected agents:${NC}"
    echo ""

    local idx name inst binary
    for idx in "${SELECTED[@]}"; do
        IFS='|' read -r name inst binary <<< "${AGENTS[$idx]}"
        echo -e "${BLUE}→ ${BOLD}$name${NC}..."

        if install_agent "$name" "$inst" "$binary"; then
            hash -r 2>/dev/null
            if command -v "$binary" >/dev/null 2>&1; then
                echo -e "${GREEN}  ✓ $name installed${NC}"
            else
                echo -e "${YELLOW}  ⚠ $name installed, but '$binary' is not in PATH yet${NC}"
            fi
            installed_agents+=("$binary|$name")
        else
            echo -e "${RED}  ✗ Error installing $name${NC}"
            failed_agents+=("$name")
        fi
        echo ""
    done

    if [[ ${#failed_agents[@]} -eq 0 ]]; then
        echo -e "${GREEN}${BOLD}Installation complete!${NC}"
    else
        echo -e "${YELLOW}${BOLD}Finished with errors: ${failed_agents[*]}${NC}"
    fi

    local rc_file=""
    if [[ -f "$HOME/.zshrc" ]]; then
        rc_file="$HOME/.zshrc"
    elif [[ -f "$HOME/.bashrc" ]]; then
        rc_file="$HOME/.bashrc"
    elif [[ -f "$HOME/.bash_profile" ]]; then
        rc_file="$HOME/.bash_profile"
    fi
    if [[ -n "$rc_file" ]]; then
        echo ""
        echo -e "${YELLOW}Run in terminal: source $rc_file${NC}"
    fi

    if [[ ${#installed_agents[@]} -gt 0 ]]; then
        echo ""
        echo -e "${BOLD}Commands to run:${NC}"
        local item bin
        for item in "${installed_agents[@]}"; do
            IFS='|' read -r bin name <<< "$item"
            echo -e "  ${CYAN}$ ${BOLD}$bin${NC}"
        done
    fi

    [[ ${#failed_agents[@]} -eq 0 ]]
}

# ─── TUI ──────────────────────────────────────────────────────────────────
is_selected() {
    local needle="$1" v
    for v in "${SELECTED[@]}"; do
        [[ "$v" == "$needle" ]] && return 0
    done
    return 1
}

toggle_selected() {
    local needle="$1" v new=()
    if is_selected "$needle"; then
        for v in "${SELECTED[@]}"; do
            [[ "$v" != "$needle" ]] && new+=("$v")
        done
        SELECTED=("${new[@]}")
    else
        SELECTED+=("$needle")
    fi
}

draw() {
    local total=${#AGENTS[@]}

    local offset=$SCROLL_OFFSET
    if [[ $CURRENT -lt $offset ]]; then
        offset=$CURRENT
    elif [[ $CURRENT -ge $((offset + VIEWPORT)) ]]; then
        offset=$((CURRENT - VIEWPORT + 1))
    fi
    local max_offset=$((total - VIEWPORT))
    [[ $max_offset -lt 0 ]] && max_offset=0
    [[ $offset -gt $max_offset ]] && offset=$max_offset
    [[ $offset -lt 0 ]] && offset=0
    SCROLL_OFFSET=$offset

    local out=""
    out+=" ${BOLD}AI CLI Agents Installer${NC}\033[K\n"

    local end=$((offset + VIEWPORT))
    [[ $end -gt $total ]] && end=$total

    local i name inst binary check mark status_text
    for ((i = offset; i < end; i++)); do
        IFS='|' read -r name inst binary <<< "${AGENTS[$i]}"

        check=" "
        is_selected "$i" && check="${GREEN}*${NC}"

        mark=" "
        [[ $i -eq $CURRENT ]] && mark="${BOLD}${BLUE}›${NC}"

        if command -v "$binary" >/dev/null 2>&1; then
            status_text="${GREEN}installed${NC}"
        else
            status_text="${RED}not installed${NC}"
        fi

        out+=" $mark [$check] $name $status_text\033[K\n"
    done

    # pad if fewer agents than the viewport, so the redraw height stays constant
    for ((i = end - offset; i < VIEWPORT; i++)); do
        out+="\033[K\n"
    done

    if [[ $offset -gt 0 || $end -lt $total ]]; then
        out+=" ${YELLOW}↑${offset} ↓$((total - end))${NC}\033[K\n"
    else
        out+="\033[K\n"
    fi

    out+=" ${BOLD}↑/↓${NC} move  ${BOLD}Space${NC} select  ${BOLD}a${NC} all  ${BOLD}Enter${NC} install  ${BOLD}q${NC} quit\033[K"
    echo -ne "$out"
}

run_menu() {
    if [[ ! -t 0 ]]; then
        echo -e "${RED}Interactive menu requires a terminal.${NC}" >&2
        echo -e "${YELLOW}Non-interactive usage: $0 --install claude,codex  (see --help)${NC}" >&2
        exit 1
    fi

    TUI_ACTIVE=1
    stty -echo 2>/dev/null
    hide_cursor

    echo ""
    local first=1 k seq

    while true; do
        if [[ $first -eq 1 ]]; then
            draw
            first=0
        else
            echo -ne "\033[$((MENU_HEIGHT - 1))A\033[J"
            draw
        fi

        k=''
        seq=''
        IFS= read -rsn1 k

        if [[ "$k" == $'\x1b' ]]; then
            IFS= read -rsn2 -t 0.1 seq 2>/dev/null || true
        fi

        if [[ "$seq" == '[A' || "$seq" == 'OA' ]]; then
            ((CURRENT--))
            [[ $CURRENT -lt 0 ]] && CURRENT=$((${#AGENTS[@]} - 1))
        elif [[ "$seq" == '[B' || "$seq" == 'OB' ]]; then
            ((CURRENT++))
            [[ $CURRENT -ge ${#AGENTS[@]} ]] && CURRENT=0
        elif [[ "$k" == 'k' ]]; then
            ((CURRENT--))
            [[ $CURRENT -lt 0 ]] && CURRENT=$((${#AGENTS[@]} - 1))
        elif [[ "$k" == 'j' ]]; then
            ((CURRENT++))
            [[ $CURRENT -ge ${#AGENTS[@]} ]] && CURRENT=0
        elif [[ "$k" == ' ' ]]; then
            toggle_selected "$CURRENT"
        elif [[ "$k" == 'a' || "$k" == 'A' ]]; then
            if [[ ${#SELECTED[@]} -eq ${#AGENTS[@]} ]]; then
                SELECTED=()
            else
                SELECTED=()
                local n
                for ((n = 0; n < ${#AGENTS[@]}; n++)); do SELECTED+=("$n"); done
            fi
        elif [[ -z "$k" || "$k" == $'\x0a' || "$k" == $'\x0d' ]]; then
            echo ""
            cleanup
            if [[ ${#SELECTED[@]} -gt 0 ]]; then
                install_selected
                exit $?
            fi
            echo -e "${YELLOW}Exiting...${NC}"
            exit 0
        elif [[ "$k" == 'q' || "$k" == 'Q' || "$k" == $'\x03' ]]; then
            echo ""
            cleanup
            echo -e "${YELLOW}Exiting...${NC}"
            exit 0
        fi
    done
}

# ─── CLI ──────────────────────────────────────────────────────────────────
usage() {
    cat <<EOF
AI CLI Agents Installer — macOS & Linux

Usage:
  $0                        Interactive menu
  $0 -l, --list             List supported agents
  $0 -a, --all              Install every supported agent
  $0 -i, --install a,b,c    Install agents by binary name (e.g. claude,codex)
  $0 -h, --help             Show this help

Keys in the menu:
  ↑/↓ or j/k  move    Space  select    a  select all    Enter  install    q  quit
EOF
}

list_agents() {
    local i name inst binary
    for ((i = 0; i < ${#AGENTS[@]}; i++)); do
        IFS='|' read -r name inst binary <<< "${AGENTS[$i]}"
        printf '  %-20s %s\n' "$binary" "$name"
    done
}

lc() { echo "$1" | tr '[:upper:]' '[:lower:]'; }

select_by_names() {
    local csv="$1" wanted found i name inst binary
    SELECTED=()
    IFS=',' read -ra wanted <<< "$csv"
    local w
    for w in "${wanted[@]}"; do
        w="$(echo "$w" | tr -d '[:space:]')"
        [[ -z "$w" ]] && continue
        found=0
        for ((i = 0; i < ${#AGENTS[@]}; i++)); do
            IFS='|' read -r name inst binary <<< "${AGENTS[$i]}"
            if [[ "$binary" == "$w" || "$(lc "$name")" == "$(lc "$w")" ]]; then
                is_selected "$i" || SELECTED+=("$i")
                found=1
                break
            fi
        done
        [[ $found -eq 0 ]] && die "Unknown agent: $w (see --list)"
    done
    [[ ${#SELECTED[@]} -eq 0 ]] && die "No agents given."
}

main() {
    case "${1:-}" in
        -h|--help)
            usage
            ;;
        -l|--list)
            echo -e "${BOLD}Supported agents:${NC}"
            list_agents
            ;;
        -a|--all)
            ensure_node
            SELECTED=()
            local n
            for ((n = 0; n < ${#AGENTS[@]}; n++)); do SELECTED+=("$n"); done
            install_selected
            ;;
        -i|--install)
            [[ -z "${2:-}" ]] && die "Usage: $0 --install claude,codex"
            ensure_node
            select_by_names "$2"
            install_selected
            ;;
        "")
            ensure_node
            run_menu
            ;;
        *)
            die "Unknown option: $1 (try --help)"
            ;;
    esac
}

main "$@"
