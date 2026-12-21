#!/bin/sh

# Common color definitions
PURPLE='\033[0;35m'
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
BOLD='\033[1m'
DIM='\033[2m'
NC='\033[0m'

# Common logger function
log() {
    level=$1
    message=$2
    color=$3
    
    if [ -z "$color" ]; then
        color="$NC"
    fi
    
    printf "${color}[$level]${NC} $message\n"
}

# Function to detect architecture
detect_architecture() {
    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64)
            echo "amd64"
        ;;
        aarch64)
            echo "arm64"
        ;;
        riscv64)
            echo "riscv64"
        ;;
        *)
            log "ERROR" "Unsupported CPU architecture: $ARCH" "$RED" >&2
            return 1
        ;;
    esac
}

# Function to print the main banner
print_main_banner() {
    printf "\033c"
    printf "\n"
    printf "            ${PURPLE}${BOLD}██╗   ██╗██████╗ ███████╗    ███████╗ ██████╗  ██████╗${NC}\n"
    printf "            ${PURPLE}${BOLD}██║   ██║██╔══██╗██╔════╝    ██╔════╝██╔════╝ ██╔════╝${NC}\n"
    printf "            ${PURPLE}${BOLD}██║   ██║██████╔╝███████╗    █████╗  ██║  ███╗██║  ███╗${NC}\n"
    printf "            ${PURPLE}${BOLD}╚██╗ ██╔╝██╔═══╝ ╚════██║    ██╔══╝  ██║   ██║██║   ██║${NC}\n"
    printf "             ${PURPLE}${BOLD}╚████╔╝ ██║     ███████║    ███████╗╚██████╔╝╚██████╔╝${NC}\n"
    printf "              ${PURPLE}${BOLD}╚═══╝  ╚═╝     ╚══════╝    ╚══════╝ ╚═════╝  ╚═════╝${NC}\n"
    printf "\n"
    printf "                        ${GREEN}Lightweight • Fast • Reliable${NC}\n"
    printf "\n"
    printf "                           ${DIM}© 2021 - $(date +%Y) ${PURPLE}@ysdragon${NC}\n"
    printf "\n"
}

# Function to print the help banner
print_help_banner() {
    printf "\n"
    printf "  ${CYAN}${BOLD}AVAILABLE COMMANDS${NC}\n"
    printf "\n"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "clear, cls" "Clear the terminal screen"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "exit" "Shutdown the container server"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "history" "Display command history"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "reinstall" "Reinstall the operating system"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "install-ssh" "Install custom SSH server"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "start-ssh" "Start SSH server in background"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "stop-ssh" "Stop SSH server"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "install-app" "Install app: wordpress, nextcloud, minecraft"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "status" "Show detailed system status"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "backup" "Create a complete system backup"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "restore" "Restore from a system backup"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "help" "Display this help information"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "update" "Update scripts to latest version"
    printf "\n"
    printf "  ${CYAN}${BOLD}GUI / REMOTE DESKTOP${NC}\n"
    printf "\n"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "install-gui" "Install desktop environment + VNC"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "start-vnc" "Start VNC server"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "stop-vnc" "Stop VNC server"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "start-novnc" "Start noVNC (browser access)"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "stop-novnc" "Stop noVNC"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "install-tunnel" "Install tunnel, choose Cloudflare or OpenTunnel"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "start-tunnel" "Start configured tunnel (public URL)"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "stop-tunnel" "Stop tunnel"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "install-xrdp" "Install XRDP (needs install-gui first)"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "start-xrdp" "Start XRDP server"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "stop-xrdp" "Stop XRDP server"
    printf "  ${YELLOW}${BOLD}%-20s${NC}  ${WHITE}%s${NC}\n" "gui-status" "Show GUI server status"
    printf "\n"
    printf "  ${DIM}Tip: Type any command to get started.${NC}\n"
    printf "\n"
}
