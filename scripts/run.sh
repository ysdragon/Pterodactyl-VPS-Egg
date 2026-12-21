#!/bin/sh

# Source common functions and variables
. /common.sh

# Configuration
HOSTNAME="MyVPS"
HISTORY_FILE="${HOME}/.custom_shell_history"
MAX_HISTORY=1000

# Check if not installed
if [ ! -e "/.installed" ]; then
    # Check if rootfs.tar.xz or rootfs.tar.gz exists and remove them if they do
    if [ -f "/rootfs.tar.xz" ]; then
        rm -f "/rootfs.tar.xz"
    fi
    
    if [ -f "/rootfs.tar.gz" ]; then
        rm -f "/rootfs.tar.gz"
    fi
    
    # Wipe the files we downloaded into /tmp previously
    rm -rf /tmp/sbin

    # Add DNS Resolver nameservers to resolv.conf
    printf "nameserver 1.1.1.1\nnameserver 1.0.0.1\n" > /etc/resolv.conf
    
    # Mark as installed.
    touch "/.installed"
fi

# Check if the autorun script exists
if [ ! -e "/autorun.sh" ]; then
    touch /autorun.sh
    chmod +x /autorun.sh
fi

printf "\033c"
printf "${GREEN}Starting...${NC}\n"
sleep 1
printf "\033c"

# Function to handle cleanup on exit
cleanup() {
    log "INFO" "Session ended. Goodbye!" "$YELLOW"
    exit 0
}

# Function to get formatted directory
get_formatted_dir() {
    current_dir="$PWD"
    case "$current_dir" in
        "$HOME"*)
            printf "~${current_dir#$HOME}"
        ;;
        *)
            printf "$current_dir"
        ;;
    esac
}

print_instructions() {
    log "INFO" "Type 'help' to view a list of available custom commands." "$YELLOW"
}

# Function to print prompt
print_prompt() {
    user="$1"
    printf "\n${GREEN}${user}@${HOSTNAME}${NC}:${RED}$(get_formatted_dir)${NC}# "
}

# Function to save command to history
save_to_history() {
    cmd="$1"
    if [ -n "$cmd" ] && [ "$cmd" != "exit" ]; then
        printf "$cmd\n" >> "$HISTORY_FILE"
        # Keep only last MAX_HISTORY lines
        if [ -f "$HISTORY_FILE" ]; then
            tail -n "$MAX_HISTORY" "$HISTORY_FILE" > "$HISTORY_FILE.tmp"
            mv "$HISTORY_FILE.tmp" "$HISTORY_FILE"
        fi
    fi
}

# Function reinstall the OS
reinstall() {
    log "INFO" "Reinstalling the OS..." "$YELLOW"

    # Some rootfs images ship no findutils, so delete with the shell itself.
    # dev, proc and sys are proot binds of the host and must stay. The
    # directories holding the shell, rm and their libraries go last, or
    # deleting them first breaks every rm after that point.
    for entry in /.[!.]* /*; do
        [ -e "$entry" ] || [ -L "$entry" ] || continue
        case "$entry" in
            /dev|/proc|/sys|/.trash|/bin|/sbin|/lib|/lib64|/usr|/etc) continue ;;
        esac
        rm -rf "$entry" 2>/dev/null
    done
    # One rm for everything left: a second rm could not start once the
    # first deleted the loader and libraries it needs. Deleting the
    # rootfs system directories is the whole point of reinstall.
    # shellcheck disable=SC2114
    rm -rf /etc /sbin /bin /lib /lib64 /usr 2>/dev/null
}

install_pkg() {
    pkg="$1"
    distro=$(grep -E '^ID=' /etc/os-release | cut -d= -f2 | tr -d '"')

    case "$distro" in
        "debian"|"ubuntu"|"devuan"|"linuxmint"|"kali"|"altlinux")
            apt-get update -qq && apt-get install -y -qq "$pkg" > /dev/null 2>&1
        ;;
        "void")
            xbps-install -Sy "$pkg" > /dev/null 2>&1
        ;;
        "centos"|"fedora"|"rocky"|"almalinux"|"openEuler"|"amzn"|"ol")
            if command -v dnf > /dev/null 2>&1; then
                dnf install -y -q "$pkg" > /dev/null 2>&1
            else
                yum install -y -q "$pkg" > /dev/null 2>&1
            fi
        ;;
        "opensuse"|"opensuse-tumbleweed"|"opensuse-leap"|"sles")
            zypper --non-interactive --quiet install "$pkg" > /dev/null 2>&1
        ;;
        "alpine"|"chimera")
            echo y | apk add --no-cache "$pkg" > /dev/null 2>&1
        ;;
        "gentoo"|"funtoo")
            emerge -q "$pkg" > /dev/null 2>&1
        ;;
        "arch"|"archlinux")
            pacman -Sy --noconfirm --needed "$pkg" > /dev/null 2>&1
        ;;
        "slackware")
            yes | slackpkg install "$pkg" > /dev/null 2>&1
        ;;
        *)
            log "ERROR" "Unsupported distribution: $distro" "$RED"
            return 1
        ;;
    esac
}

install_wget() {
    install_pkg wget
}

ensure_tar() {
    if command -v tar > /dev/null 2>&1; then
        return 0
    fi
    log "INFO" "Installing tar." "$YELLOW"
    # Chimera ships GNU tar as the gtar package, without a tar binary
    if [ "$(grep -E '^ID=' /etc/os-release | cut -d= -f2 | tr -d '"')" = "chimera" ]; then
        install_pkg gtar
        [ -x /usr/bin/gtar ] && ln -sf /usr/bin/gtar /usr/local/bin/tar
    else
        install_pkg tar
    fi
    if ! command -v tar > /dev/null 2>&1; then
        log "ERROR" "tar is not installed and could not be installed." "$RED"
        return 1
    fi
}

GUI_CONFIG_FILE="/gui_config.yml"
VNC_DIR="$HOME/.vnc"

install_gui() {
    if [ -f "/gui_config.yml" ]; then
        log "WARNING" "GUI is already installed. Run 'reinstall-gui' to reinstall." "$YELLOW"
        return 1
    fi
    
    if [ -f "/vnc_install.sh" ]; then
        sh /vnc_install.sh install
    else
        log "ERROR" "GUI installation script not found." "$RED"
        return 1
    fi
}

reinstall_gui() {
    rm -f "$GUI_CONFIG_FILE"
    rm -rf "$VNC_DIR"
    rm -f "$HOME/.xsession"
    install_gui
}

parse_gui_config() {
    if [ -f "$GUI_CONFIG_FILE" ]; then
        GUI_SERVER_TYPE="vnc"
        GUI_DE_STARTUP=$(grep -E '^\s*startup_command:' "$GUI_CONFIG_FILE" | sed 's/.*: *"\?\([^"]*\)"\?/\1/' | tr -d ' ')
        GUI_DE=$(grep -E '^\s*environment:' "$GUI_CONFIG_FILE" | sed 's/.*: *"\?\([^"]*\)"\?/\1/' | tr -d ' ')
        VNC_PORT=$(grep -A5 '^vnc:' "$GUI_CONFIG_FILE" | grep -E '^\s*port:' | head -1 | sed 's/.*: *"\?\([^"]*\)"\?/\1/' | tr -d ' ')
        VNC_PASSWORD=$(grep -A5 '^vnc:' "$GUI_CONFIG_FILE" | grep -E '^\s*password:' | sed 's/.*: *"\?\([^"]*\)"\?/\1/' | tr -d ' ')
        NOVNC_PORT=$(grep -A3 '^novnc:' "$GUI_CONFIG_FILE" | grep -E '^\s*port:' | sed 's/.*: *"\?\([^"]*\)"\?/\1/' | tr -d ' ')
        XRDP_PORT=$(grep -A5 '^xrdp:' "$GUI_CONFIG_FILE" | grep -E '^\s*port:' | head -1 | sed 's/.*: *"\?\([^"]*\)"\?/\1/' | tr -d ' ')
        XRDP_USER=$(grep -A5 '^xrdp:' "$GUI_CONFIG_FILE" | grep -E '^\s*username:' | head -1 | sed 's/.*: *"\?\([^"]*\)"\?/\1/' | tr -d ' ')
        
        VNC_PORT="${VNC_PORT:-5901}"
        NOVNC_PORT="${NOVNC_PORT:-6080}"
        
        if [ -z "$GUI_DE_STARTUP" ]; then
            case "$GUI_DE" in
                "xfce4") GUI_DE_STARTUP="startxfce4" ;;
                "lxde") GUI_DE_STARTUP="startlxde" ;;
                "lxqt") GUI_DE_STARTUP="startlxqt" ;;
                "mate") GUI_DE_STARTUP="mate-session" ;;
                *) GUI_DE_STARTUP="startxfce4" ;;
            esac
        fi
    fi
}

start_vnc() {
    if [ ! -f "$GUI_CONFIG_FILE" ]; then
        log "ERROR" "GUI not installed. Run 'install-gui' first." "$RED"
        return 1
    fi
    
    parse_gui_config
    
    if [ "$GUI_SERVER_TYPE" != "vnc" ] && [ "$GUI_SERVER_TYPE" != "both" ]; then
        log "ERROR" "VNC server not configured. Server type: $GUI_SERVER_TYPE" "$RED"
        return 1
    fi
    
    VNC_DISPLAY_NUM=$((VNC_PORT - 5900))
    if [ "$VNC_DISPLAY_NUM" -lt 1 ]; then
        VNC_DISPLAY_NUM=1
    fi

    # Only this display counts: another Xvnc on a different display is
    # not our server, and the TigerVNC binary is Xtigervnc, not Xtightvnc.
    if pgrep -f "(Xtigervnc|Xvnc) :$VNC_DISPLAY_NUM " > /dev/null 2>&1; then
        log "WARNING" "VNC server is already running." "$YELLOW"
        return 0
    fi

    log "INFO" "Starting VNC server on port $VNC_PORT..." "$YELLOW"
    
    mkdir -p "$HOME/.vnc" 2>/dev/null
    mkdir -p /tmp/.X11-unix 2>/dev/null || true
    
    pkill -f "Xtigervnc.*:$VNC_DISPLAY_NUM" > /dev/null 2>&1 || true
    pkill -f "Xvnc.*:$VNC_DISPLAY_NUM" > /dev/null 2>&1 || true
    pkill -f "tint2" > /dev/null 2>&1 || true
    sleep 1
    
    start_desktop_env() {
        export DISPLAY=":$VNC_DISPLAY_NUM"
        export HOME="$HOME"
        XDG_RUNTIME_DIR="/tmp/runtime-$(id -u)"
        export XDG_RUNTIME_DIR
        mkdir -p "$XDG_RUNTIME_DIR" 2>/dev/null || true
        chmod 700 "$XDG_RUNTIME_DIR" 2>/dev/null || true

        # Start D-Bus session if available
        if command -v dbus-launch > /dev/null 2>&1; then
            eval "$(dbus-launch --sh-syntax)" 2>/dev/null || true
        fi

        # Helper: use tint2 as panel fallback if primary panel fails
        start_panel_with_fallback() {
            primary_panel="$1"
            if command -v "$primary_panel" > /dev/null 2>&1; then
                "$primary_panel" 2>/dev/null &
                sleep 2
                # Check if it's still running
                if ! pgrep -x "$primary_panel" > /dev/null 2>&1; then
                    log "WARNING" "$primary_panel crashed (likely D-Bus), falling back" "$YELLOW"
                    if command -v tint2 > /dev/null 2>&1; then
                        tint2 2>/dev/null &
                    elif command -v lxqt-panel > /dev/null 2>&1; then
                        lxqt-panel 2>/dev/null &
                    fi
                fi
            elif command -v tint2 > /dev/null 2>&1; then
                tint2 2>/dev/null &
            elif command -v lxqt-panel > /dev/null 2>&1; then
                lxqt-panel 2>/dev/null &
            fi
        }

        case "$GUI_DE" in
            xfce4)
                if command -v icewm > /dev/null 2>&1; then
                    # XFCE panel needs Xfconf over D-Bus, which fails
                    # under proot; IceWM has its own taskbar and menu.
                    icewm 2>/dev/null &
                    sleep 1
                else
                    xfwm4 --compositor=off 2>/dev/null &
                    sleep 1
                    start_panel_with_fallback xfce4-panel
                fi
                # Skip xfdesktop — requires D-Bus, causes black screen in containers
                ;;
            lxde)
                openbox 2>/dev/null &
                sleep 1
                start_panel_with_fallback lxpanel
                # Skip pcmanfm --desktop — requires D-Bus
                ;;
            lxqt)
                openbox 2>/dev/null &
                sleep 1
                start_panel_with_fallback lxqt-panel
                # Skip pcmanfm-qt --desktop — requires D-Bus
                ;;
            mate)
                # Marco paints the root window black under proot and
                # xsetroot cannot repaint over it, verified on Alpine.
                if command -v openbox > /dev/null 2>&1; then
                    openbox 2>/dev/null &
                else
                    marco 2>/dev/null &
                fi
                sleep 1
                start_panel_with_fallback mate-panel
                ;;
            *)
                if command -v openbox > /dev/null 2>&1; then
                    openbox 2>/dev/null &
                elif command -v xfwm4 > /dev/null 2>&1; then
                    xfwm4 --compositor=off 2>/dev/null &
                fi
                tint2 2>/dev/null &
                ;;
        esac

        # No desktop manager draws the background, so without this the
        # screen is black behind the panel.
        if command -v xsetroot > /dev/null 2>&1; then
            xsetroot -solid "#2e5a88" 2>/dev/null
            # MATE and XFCE panels can repaint the root black after
            # starting, so set the color once more.
            (sleep 5; xsetroot -solid "#2e5a88" 2>/dev/null) &
        fi

        log "INFO" "Desktop started: $GUI_DE" "$YELLOW"
        sleep 2
    }
    
    VNC_SECURITY="-SecurityTypes None"
    if [ -n "$VNC_PASSWORD" ] && [ "$VNC_PASSWORD" != "" ]; then
        mkdir -p "$HOME/.vnc" 2>/dev/null
        printf "%s\n%s\nn\n" "$VNC_PASSWORD" "$VNC_PASSWORD" | vncpasswd "$HOME/.vnc/passwd" > /dev/null 2>&1
        if [ -f "$HOME/.vnc/passwd" ]; then
            VNC_SECURITY="-SecurityTypes VncAuth -PasswordFile $HOME/.vnc/passwd"
        fi
    fi
    
    if command -v Xtigervnc > /dev/null 2>&1; then
        Xtigervnc ":$VNC_DISPLAY_NUM" -geometry 1280x720 -depth 24 -rfbport "$VNC_PORT" $VNC_SECURITY -pn -ac &
        sleep 2
        start_desktop_env
        
    elif command -v Xvnc > /dev/null 2>&1; then
        Xvnc ":$VNC_DISPLAY_NUM" -geometry 1280x720 -depth 24 -rfbport "$VNC_PORT" $VNC_SECURITY -pn -ac &
        sleep 2
        start_desktop_env
        
    elif command -v x11vnc > /dev/null 2>&1; then
        pkill -f "Xvfb.*:$VNC_DISPLAY_NUM" > /dev/null 2>&1 || true
        
        Xvfb ":$VNC_DISPLAY_NUM" -screen 0 1280x720x24 -ac &
        sleep 2
        start_desktop_env
        
        if [ -n "$VNC_PASSWORD" ]; then
            x11vnc -display ":$VNC_DISPLAY_NUM" -rfbport "$VNC_PORT" -forever -shared -passwd "$VNC_PASSWORD" -bg
        else
            x11vnc -display ":$VNC_DISPLAY_NUM" -rfbport "$VNC_PORT" -forever -shared -nopw -bg
        fi
        sleep 2
    else
        log "ERROR" "No VNC server found (Xtigervnc, Xvnc, or x11vnc)." "$RED"
        return 1
    fi
    
    if pgrep -f "Xvnc.*:$VNC_DISPLAY_NUM" > /dev/null 2>&1 || pgrep -f "Xtigervnc.*:$VNC_DISPLAY_NUM" > /dev/null 2>&1 || pgrep -f "x11vnc" > /dev/null 2>&1; then
        log "SUCCESS" "VNC server started on port $VNC_PORT (display :$VNC_DISPLAY_NUM)" "$GREEN"
        log "INFO" "Connect using: <server-ip>:$VNC_PORT" "$YELLOW"
    else
        log "ERROR" "VNC server failed to start. Check logs at ~/.vnc/" "$RED"
        return 1
    fi
}

stop_vnc() {
    log "INFO" "Stopping VNC server..." "$YELLOW"
    
    parse_gui_config
    VNC_DISPLAY_NUM=$((VNC_PORT - 5900))
    if [ "$VNC_DISPLAY_NUM" -lt 1 ]; then
        VNC_DISPLAY_NUM=1
    fi
    
    if command -v vncserver > /dev/null 2>&1; then
        vncserver -kill ":$VNC_DISPLAY_NUM" > /dev/null 2>&1
    fi
    
    pkill -f "(Xtigervnc|Xvnc|Xvfb) :$VNC_DISPLAY_NUM " > /dev/null 2>&1
    pkill -f "x11vnc -display :$VNC_DISPLAY_NUM " > /dev/null 2>&1
    pkill -f "tint2" > /dev/null 2>&1 || true
    
    log "SUCCESS" "VNC server stopped." "$GREEN"
}

start_novnc() {
    if [ ! -f "$GUI_CONFIG_FILE" ]; then
        log "ERROR" "GUI not installed. Run 'install-gui' first." "$RED"
        return 1
    fi
    
    parse_gui_config
    
    if pgrep -f "websockify" > /dev/null 2>&1; then
        log "WARNING" "noVNC is already running." "$YELLOW"
        return 0
    fi
    
    start_vnc
    
    log "INFO" "Starting noVNC on port $NOVNC_PORT..." "$YELLOW"
    
    NOVNC_PATH=""
    if [ -d "/usr/share/novnc" ]; then
        NOVNC_PATH="/usr/share/novnc"
    elif [ -d "/usr/share/webapps/novnc" ]; then
        NOVNC_PATH="/usr/share/webapps/novnc"
    fi
    
    if command -v websockify > /dev/null 2>&1; then
        if [ -n "$NOVNC_PATH" ]; then
            websockify --web="$NOVNC_PATH" "$NOVNC_PORT" localhost:"$VNC_PORT" > /dev/null 2>&1 &
        else
            websockify "$NOVNC_PORT" localhost:"$VNC_PORT" > /dev/null 2>&1 &
        fi
        sleep 2
        log "SUCCESS" "noVNC started on port $NOVNC_PORT" "$GREEN"
        log "INFO" "Open in browser: http://<server-ip>:$NOVNC_PORT/vnc.html" "$YELLOW"
    else
        log "ERROR" "websockify not found. noVNC may not be installed." "$RED"
        return 1
    fi
}

stop_novnc() {
    log "INFO" "Stopping noVNC..." "$YELLOW"
    pkill -f "websockify" > /dev/null 2>&1
    log "SUCCESS" "noVNC stopped." "$GREEN"
}

install_cloudflared() {
    if command -v cloudflared > /dev/null 2>&1; then
        return 0
    fi
    
    log "INFO" "Installing cloudflared..." "$YELLOW"
    
    arch=$(uname -m)
    case "$arch" in
        x86_64) cf_arch="amd64" ;;
        aarch64) cf_arch="arm64" ;;
        armv7l) cf_arch="arm" ;;
        *) 
            log "ERROR" "Unsupported architecture: $arch" "$RED"
            return 1
            ;;
    esac
    
    cf_url="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${cf_arch}"
    
    if command -v wget > /dev/null 2>&1; then
        wget -q -O /usr/local/bin/cloudflared "$cf_url"
    elif command -v curl > /dev/null 2>&1; then
        curl -sL -o /usr/local/bin/cloudflared "$cf_url"
    else
        log "ERROR" "wget or curl required to download cloudflared" "$RED"
        return 1
    fi
    
    chmod +x /usr/local/bin/cloudflared
    log "SUCCESS" "cloudflared installed" "$GREEN"
}

install_opentunnel() {
    if command -v opentunnel > /dev/null 2>&1; then
        return 0
    fi
    log "INFO" "Installing opentunnel..." "$YELLOW"
    arch=$(uname -m)
    case "$arch" in
        x86_64) ot_arch="x64" ;;
        aarch64) ot_arch="arm64" ;;
        *)
            log "ERROR" "OpenTunnel has no prebuilt binary for $arch. Use Cloudflare instead." "$RED"
            return 1
            ;;
    esac
    ot_file="opentunnel-linux-${ot_arch}.tar.gz"
    ot_base="https://github.com/anomalyco/opentunnel/releases/latest/download"
    ot_tmp=$(mktemp -d) || return 1
    if command -v curl > /dev/null 2>&1; then
        curl -fsSL -o "$ot_tmp/$ot_file" "$ot_base/$ot_file" && curl -fsSL -o "$ot_tmp/SHA256SUMS" "$ot_base/SHA256SUMS"
    elif command -v wget > /dev/null 2>&1; then
        wget -q -O "$ot_tmp/$ot_file" "$ot_base/$ot_file" && wget -q -O "$ot_tmp/SHA256SUMS" "$ot_base/SHA256SUMS"
    else
        log "ERROR" "wget or curl required to download opentunnel" "$RED"
        rm -rf "$ot_tmp"
        return 1
    fi
    if [ ! -s "$ot_tmp/$ot_file" ]; then
        log "ERROR" "Failed to download opentunnel" "$RED"
        rm -rf "$ot_tmp"
        return 1
    fi
    if command -v sha256sum > /dev/null 2>&1 && [ -s "$ot_tmp/SHA256SUMS" ]; then
        ot_expected=$(awk -v f="$ot_file" '$2 == f { print $1 }' "$ot_tmp/SHA256SUMS")
        ot_actual=$(sha256sum "$ot_tmp/$ot_file" | cut -d ' ' -f 1)
        if [ -z "$ot_expected" ] || [ "$ot_expected" != "$ot_actual" ]; then
            log "ERROR" "OpenTunnel checksum verification failed" "$RED"
            rm -rf "$ot_tmp"
            return 1
        fi
    fi
    if ! tar -xzf "$ot_tmp/$ot_file" -C "$ot_tmp" opentunnel 2>/dev/null; then
        log "ERROR" "Failed to extract opentunnel (tar with gzip support required)" "$RED"
        rm -rf "$ot_tmp"
        return 1
    fi
    mkdir -p /usr/local/bin
    mv "$ot_tmp/opentunnel" /usr/local/bin/opentunnel
    chmod +x /usr/local/bin/opentunnel
    rm -rf "$ot_tmp"
    log "SUCCESS" "opentunnel installed" "$GREEN"
}

TUNNEL_CONFIG_FILE="/tunnel_config.yml"

parse_tunnel_config() {
    TUNNEL_PROVIDER=""
    TUNNEL_PORT=""
    if [ -f "$TUNNEL_CONFIG_FILE" ]; then
        TUNNEL_PROVIDER=$(grep -E '^\s*provider:' "$TUNNEL_CONFIG_FILE" | head -1 | sed 's/.*: *"*\([^"]*\)"*/\1/' | tr -d ' ')
        TUNNEL_PORT=$(grep -E '^\s*port:' "$TUNNEL_CONFIG_FILE" | head -1 | sed 's/.*: *"*\([^"]*\)"*/\1/' | tr -d ' ')
    fi
}

install_tunnel() {
    provider="$1"
    if [ -z "$provider" ]; then
        printf "\nChoose tunnel provider:\n"
        printf "  1) Cloudflare\n"
        printf "  2) OpenTunnel\n"
        printf "Enter choice [1-2]:\n"
        read -r choice
        case "$choice" in
            1) provider="cloudflare" ;;
            2) provider="opentunnel" ;;
            *)
                log "ERROR" "Invalid choice. Usage: install-tunnel [cloudflare|opentunnel]" "$RED"
                return 1
                ;;
        esac
    fi
    case "$provider" in
        cloudflare) install_cloudflared || return 1 ;;
        opentunnel) install_opentunnel || return 1 ;;
        *)
            log "ERROR" "Unknown provider: $provider. Usage: install-tunnel [cloudflare|opentunnel]" "$RED"
            return 1
            ;;
    esac

    default_port=""
    if [ -f "$GUI_CONFIG_FILE" ]; then
        parse_gui_config
        default_port="$NOVNC_PORT"
    fi
    if [ -n "$default_port" ]; then
        printf "Local port to expose [%s]:\n" "$default_port"
    else
        printf "Local port to expose:\n"
    fi
    read -r tunnel_port
    tunnel_port="${tunnel_port:-$default_port}"
    case "$tunnel_port" in
        ''|*[!0-9]*)
            log "ERROR" "A numeric local port is required." "$RED"
            return 1
            ;;
    esac

    cat > "$TUNNEL_CONFIG_FILE" <<EOF
tunnel:
  provider: "$provider"
  port: "$tunnel_port"
EOF
    log "SUCCESS" "Tunnel configured: $provider on local port $tunnel_port" "$GREEN"
    log "INFO" "Run 'start-tunnel' to start it." "$YELLOW"
}

start_tunnel() {
    parse_tunnel_config
    provider="$TUNNEL_PROVIDER"
    tunnel_port="$TUNNEL_PORT"

    if [ -z "$provider" ] || [ -z "$tunnel_port" ]; then
        if [ -f "$GUI_CONFIG_FILE" ]; then
            # Backward compat: old setups only had gui_config and Cloudflare.
            parse_gui_config
            provider="cloudflare"
            tunnel_port="$NOVNC_PORT"
            log "INFO" "No tunnel config found, using Cloudflare on noVNC port $tunnel_port. Run 'install-tunnel' to choose a provider." "$YELLOW"
        else
            log "ERROR" "Tunnel not installed. Run 'install-tunnel' first." "$RED"
            return 1
        fi
    fi

    # Only one tunnel at a time: stop the other provider if it is running.
    if [ "$provider" = "opentunnel" ] && pgrep -f "cloudflared.*tunnel" > /dev/null 2>&1; then
        log "INFO" "Stopping Cloudflare tunnel first, only one tunnel can run at a time." "$YELLOW"
        pkill -f "cloudflared.*tunnel" > /dev/null 2>&1
        sleep 1
    fi
    if [ "$provider" = "cloudflare" ] && pgrep -x opentunnel > /dev/null 2>&1; then
        log "INFO" "Stopping OpenTunnel first, only one tunnel can run at a time." "$YELLOW"
        if command -v opentunnel > /dev/null 2>&1; then
            opentunnel down > /dev/null 2>&1
        fi
        pkill -x opentunnel > /dev/null 2>&1
        sleep 1
    fi
    if pgrep -f "cloudflared.*tunnel" > /dev/null 2>&1 || pgrep -x opentunnel > /dev/null 2>&1; then
        log "WARNING" "Tunnel is already running. Run 'stop-tunnel' first." "$YELLOW"
        return 0
    fi

    # If the exposed port is the noVNC port and noVNC is down, start it.
    if [ -f "$GUI_CONFIG_FILE" ]; then
        parse_gui_config
        if [ "$tunnel_port" = "$NOVNC_PORT" ] && ! pgrep -f "websockify" > /dev/null 2>&1; then
            start_novnc
            sleep 3
        fi
    fi

    retries=0
    while [ $retries -lt 10 ]; do
        if netstat -tln 2>/dev/null | grep -q ":$tunnel_port " || ss -tln 2>/dev/null | grep -q ":$tunnel_port "; then
            break
        fi
        sleep 1
        retries=$((retries + 1))
    done
    if [ $retries -eq 10 ]; then
        log "ERROR" "Nothing listening on local port $tunnel_port after 10 seconds" "$RED"
        return 1
    fi

    if [ "$provider" = "opentunnel" ]; then
        install_opentunnel || return 1
        log "INFO" "Starting OpenTunnel for local port $tunnel_port..." "$YELLOW"
        TUNNEL_LOG="/tmp/opentunnel.log"
        opentunnel route add "$tunnel_port" --name novnc > "$TUNNEL_LOG" 2>&1
        sleep 3
        TUNNEL_URL=$(grep -o 'https://[^[:space:]]*\.opentunnel\.xyz' "$TUNNEL_LOG" | head -1)
        if [ -n "$TUNNEL_URL" ]; then
            log "SUCCESS" "Tunnel started!" "$GREEN"
            printf "\n${GREEN}Tunnel URL: ${WHITE}${TUNNEL_URL}${NC}\n\n"
            log "INFO" "Share this URL to access the service from anywhere" "$YELLOW"
        else
            log "WARNING" "Tunnel started but URL not yet available" "$YELLOW"
            log "INFO" "Check $TUNNEL_LOG for the URL" "$YELLOW"
        fi
        return 0
    fi

    install_cloudflared || return 1
    log "INFO" "Starting Cloudflare tunnel for local port $tunnel_port..." "$YELLOW"
    TUNNEL_LOG="/tmp/cloudflared.log"
    cloudflared tunnel --url "http://localhost:$tunnel_port" > "$TUNNEL_LOG" 2>&1 &
    sleep 5
    TUNNEL_URL=$(grep -o 'https://[^[:space:]]*\.trycloudflare\.com' "$TUNNEL_LOG" | head -1)
    if [ -n "$TUNNEL_URL" ]; then
        log "SUCCESS" "Tunnel started!" "$GREEN"
        printf "\n${GREEN}Tunnel URL: ${WHITE}${TUNNEL_URL}${NC}\n\n"
        log "INFO" "Share this URL to access the service from anywhere" "$YELLOW"
    else
        log "WARNING" "Tunnel started but URL not yet available" "$YELLOW"
        log "INFO" "Check $TUNNEL_LOG for the URL" "$YELLOW"
    fi
}

stop_tunnel() {
    log "INFO" "Stopping tunnel..." "$YELLOW"
    pkill -f "cloudflared.*tunnel" > /dev/null 2>&1
    if command -v opentunnel > /dev/null 2>&1; then
        opentunnel down > /dev/null 2>&1
    fi
    pkill -x opentunnel > /dev/null 2>&1
    log "SUCCESS" "Tunnel stopped." "$GREEN"
}


# Arch, Chimera and Void ship no xrdp package, so build it from source there.
build_xrdp_from_source() {
    distro="$1"
    log "INFO" "No XRDP package for $distro, building from source. This takes several minutes." "$YELLOW"
    case "$distro" in
        arch|archlinux)
            rm -f /var/lib/pacman/db.lck; pacman -Sy --noconfirm --needed base-devel openssl libx11 libxfixes libxrandr pam xorg-server-devel pixman nasm pkgconf curl tar > /dev/null 2>&1
            ;;
        chimera)
            for p in gmake pkgconf openssl-devel libx11-devel libxfixes-devel libxrandr-devel linux-pam-devel pixman-devel nasm curl gtar clang linux-headers gsed xserver-xorg xserver-xorg-devel procps; do
                echo y | apk add --no-cache "$p" > /dev/null 2>&1
            done
            ;;
        void)
            xbps-install -y base-devel openssl-devel libx11-devel libxfixes-devel libxrandr-devel pam-devel xorg-server-devel pixman-devel nasm pkg-config curl tar > /dev/null 2>&1
            ;;
    esac
    if ! command -v curl > /dev/null 2>&1 && ! command -v wget > /dev/null 2>&1; then
        install_wget
    fi
    ensure_tar || return 1
    build_dir=/tmp/xrdp-build
    rm -rf "$build_dir"
    mkdir -p "$build_dir"
    for proj in xrdp xorgxrdp; do
        url="https://github.com/neutrinolabs/$proj/releases/download/v0.10.1/$proj-0.10.1.tar.gz"
        log "INFO" "Downloading $proj..." "$YELLOW"
        if command -v curl > /dev/null 2>&1; then
            curl -fsSL -o "$build_dir/$proj.tar.gz" "$url" || { log "ERROR" "Failed to download $proj." "$RED"; return 1; }
        else
            wget -q -O "$build_dir/$proj.tar.gz" "$url" || wget -q --no-check-certificate -O "$build_dir/$proj.tar.gz" "$url" || { log "ERROR" "Failed to download $proj." "$RED"; return 1; }
        fi
        tar -xzf "$build_dir/$proj.tar.gz" -C "$build_dir" || { log "ERROR" "Failed to extract $proj." "$RED"; return 1; }
        log "INFO" "Building $proj..." "$YELLOW"
        (
            cd "$build_dir/$proj-0.10.1" || exit 1
            if command -v gsed > /dev/null 2>&1; then
                mkdir -p /tmp/xrdp-tools
                ln -sf "$(command -v gsed)" /tmp/xrdp-tools/sed
                PATH="/tmp/xrdp-tools:$PATH"
                export PATH
            fi
            if [ "$proj" = "xrdp" ]; then
                CFLAGS="-g -O2 -Wno-error" ./configure --prefix=/usr --sysconfdir=/etc --localstatedir=/var --enable-pam > /tmp/xrdp-build.log 2>&1 || exit 1
            else
                CFLAGS="-g -O2 -Wno-error" ./configure --prefix=/usr > /tmp/xorgxrdp-build.log 2>&1 || exit 1
            fi
            find . -name Makefile -exec sed -i.bak "s/-Werror//g" {} + 2>/dev/null; make -j"$(nproc 2>/dev/null || echo 2)" >> /tmp/$proj-build.log 2>&1 || exit 1
            make install >> /tmp/$proj-build.log 2>&1 || exit 1
        ) || { log "ERROR" "Building $proj failed. Check /tmp/$proj-build.log" "$RED"; return 1; }
    done
    rm -rf "$build_dir"
    command -v xrdp > /dev/null 2>&1
}

install_xrdp() {
    if [ ! -f "$GUI_CONFIG_FILE" ]; then
        log "ERROR" "GUI not installed. Run 'install-gui' first." "$RED"
        return 1
    fi
    parse_gui_config
    if grep -q '^xrdp:' "$GUI_CONFIG_FILE" 2>/dev/null; then
        log "WARNING" "XRDP is already installed. Run 'start-xrdp' to start it." "$YELLOW"
        return 1
    fi
    distro=$(grep -E '^ID=' /etc/os-release | cut -d= -f2 | tr -d '"')
    if command -v xrdp > /dev/null 2>&1; then
        log "INFO" "XRDP package already present, configuring it." "$YELLOW"
    else
    log "INFO" "Installing XRDP for $distro..." "$YELLOW"
    case "$distro" in
        "debian"|"ubuntu"|"linuxmint"|"kali"|"devuan"|"altlinux")
            DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends xrdp xorgxrdp tint2 > /dev/null 2>&1
            ;;
        "fedora")
            dnf install -y --skip-unavailable xrdp xorgxrdp xsetroot tint2 icewm > /dev/null 2>&1
            ;;
        "arch"|"archlinux")
            pacman -Sy --noconfirm --needed xrdp > /dev/null 2>&1
            ;;
        "alpine"|"chimera")
            sed -i 's|^#\(.*\/community\)$|\1|' /etc/apk/repositories 2>/dev/null
            echo y | apk add --no-cache xrdp xorgxrdp > /dev/null 2>&1
            ;;
        "void")
            xbps-install -y xrdp > /dev/null 2>&1
            ;;
        *)
            log "ERROR" "XRDP is not supported on $distro." "$RED"
            return 1
            ;;
    esac
    fi
    if ! command -v xrdp > /dev/null 2>&1; then
        case "$distro" in
            arch|archlinux|chimera|void)
                build_xrdp_from_source "$distro" || return 1
                ;;
            *)
                log "ERROR" "XRDP package not available for $distro." "$RED"
                return 1
                ;;
        esac
    fi
    if ! command -v xrdp > /dev/null 2>&1; then
        log "ERROR" "XRDP package not available for $distro." "$RED"
        return 1
    fi
    printf "Enter XRDP port (one of your allocated ports):\n"
    read -r xrdp_port
    printf "Enter XRDP password:\n"
    read -r xrdp_password
    if [ -z "$xrdp_port" ] || [ -z "$xrdp_password" ]; then
        log "ERROR" "Port and password are required." "$RED"
        return 1
    fi
    # Login user with the chosen password, sesman authenticates via PAM
    if ! id vpsuser > /dev/null 2>&1; then
        useradd -m -s /bin/sh vpsuser 2>/dev/null || adduser -D -s /bin/sh vpsuser 2>/dev/null
    fi
    printf 'vpsuser:%s\n' "$xrdp_password" | chpasswd 2>/dev/null
    printf 'root:%s\n' "$xrdp_password" | chpasswd 2>/dev/null
    # Chimera chpasswd leaves the account locked, passwd works there
    if grep -q '^vpsuser:!' /etc/shadow 2>/dev/null; then
        printf '%s\n%s\n' "$xrdp_password" "$xrdp_password" | passwd vpsuser > /dev/null 2>&1
    fi
    # Session script: same desktop as VNC, blue background included
    mkdir -p /etc/xrdp
    cat > /etc/xrdp/startwm.sh <<'XSTARTWM'
#!/bin/sh
export XDG_RUNTIME_DIR="/tmp/runtime-$(id -u)"
mkdir -p "$XDG_RUNTIME_DIR" 2>/dev/null
if command -v dbus-launch > /dev/null 2>&1; then
    eval "$(dbus-launch --sh-syntax)" 2>/dev/null
fi
if command -v xsetroot > /dev/null 2>&1; then
    xsetroot -solid "#2e5a88" 2>/dev/null
fi
if command -v icewm > /dev/null 2>&1; then
    exec icewm
elif command -v openbox > /dev/null 2>&1; then
    openbox 2>/dev/null &
    sleep 1
    if command -v tint2 > /dev/null 2>&1; then
        exec tint2
    elif command -v lxpanel > /dev/null 2>&1; then
        exec lxpanel
    fi
fi
exec xterm
XSTARTWM
    chmod +x /etc/xrdp/startwm.sh
    # Fedora runs its own startwm path instead of /etc/xrdp/startwm.sh
    if [ -d /usr/libexec/xrdp ]; then
        cp /etc/xrdp/startwm.sh /usr/libexec/xrdp/startwm-bash.sh
        chmod +x /usr/libexec/xrdp/startwm-bash.sh
    fi
    for xorg_path in /usr/lib/Xorg /usr/libexec/Xorg /usr/lib/xorg/Xorg; do
        if [ -x "$xorg_path" ]; then
            sed -i "s|^param=Xorg$|param=$xorg_path|" /etc/xrdp/sesman.ini 2>/dev/null
            break
        fi
    done
    cp /etc/xrdp/startwm.sh "$HOME/.xsession" 2>/dev/null
    chmod +x "$HOME/.xsession" 2>/dev/null
    if [ -f /etc/xrdp/xrdp.ini ]; then
        awk -v p="$xrdp_port" '!done && /^port=/ {print "port=" p; done=1; next} {print}' /etc/xrdp/xrdp.ini > /tmp/xrdp.ini && mv /tmp/xrdp.ini /etc/xrdp/xrdp.ini
        sed -i "s/^security_layer=.*/security_layer=rdp/" /etc/xrdp/xrdp.ini
        sed -i "s/^crypt_level=.*/crypt_level=none/" /etc/xrdp/xrdp.ini
    fi
    cat >> "$GUI_CONFIG_FILE" <<EOF

xrdp:
  enable: true
  port: "$xrdp_port"
  username: "vpsuser"
  password: "$xrdp_password"
EOF
    log "SUCCESS" "XRDP installed. Run 'start-xrdp' to start it." "$GREEN"
    log "INFO" "Connect with an RDP client to <server-ip>:$xrdp_port as vpsuser" "$YELLOW"
}

start_xrdp() {
    if [ ! -f "$GUI_CONFIG_FILE" ]; then
        log "ERROR" "GUI not installed. Run 'install-gui' first." "$RED"
        return 1
    fi
    parse_gui_config
    if [ -z "$XRDP_PORT" ]; then
        log "ERROR" "XRDP not installed. Run 'install-xrdp' first." "$RED"
        return 1
    fi
    if pgrep -x "xrdp" > /dev/null 2>&1; then
        log "WARNING" "XRDP is already running." "$YELLOW"
        return 0
    fi
    log "INFO" "Starting XRDP on port $XRDP_PORT..." "$YELLOW"
    mkdir -p /var/run/xrdp /var/log 2>/dev/null
    rm -f /var/run/xrdp-sesman.pid /var/run/xrdp/xrdp-sesman.pid 2>/dev/null
    if command -v xrdp-sesman > /dev/null 2>&1; then
        xrdp-sesman > /dev/null 2>&1 &
        sleep 1
    fi
    xrdp --nodaemon > /dev/null 2>&1 &
    sleep 2
    if pgrep -x "xrdp" > /dev/null 2>&1 || ls /proc/*/comm > /dev/null 2>&1 && grep -qx xrdp /proc/*/comm 2>/dev/null; then
        log "SUCCESS" "XRDP started on port $XRDP_PORT" "$GREEN"
        log "INFO" "Connect with an RDP client to <server-ip>:$XRDP_PORT as ${XRDP_USER:-vpsuser}" "$YELLOW"
    else
        log "ERROR" "XRDP failed to start." "$RED"
        return 1
    fi
}

stop_xrdp() {
    log "INFO" "Stopping XRDP..." "$YELLOW"
    pkill -x "xrdp" > /dev/null 2>&1
    pkill -x "xrdp-sesman" > /dev/null 2>&1
    log "SUCCESS" "XRDP stopped." "$GREEN"
}

gui_status() {
    printf "\n${CYAN}GUI Server Status:${NC}\n\n"
    
    if [ ! -f "$GUI_CONFIG_FILE" ]; then
        log "INFO" "GUI not installed. Run 'install-gui' to install." "$YELLOW"
        return
    fi
    
    parse_gui_config
    
    printf "  Desktop: $GUI_DE_STARTUP\n\n"
    
    printf "  ${YELLOW}VNC:${NC}\n"
    if pgrep -f "Xvnc" > /dev/null 2>&1 || pgrep -f "Xtigervnc" > /dev/null 2>&1 || pgrep -f "x11vnc" > /dev/null 2>&1; then
        printf "    Status: ${GREEN}Running${NC}\n"
    else
        printf "    Status: ${RED}Stopped${NC}\n"
    fi
    printf "    Port: $VNC_PORT\n\n"
    
    printf "  ${YELLOW}noVNC:${NC}\n"
    if pgrep -f "websockify" > /dev/null 2>&1; then
        printf "    Status: ${GREEN}Running${NC}\n"
    else
        printf "    Status: ${RED}Stopped${NC}\n"
    fi
    printf "    Port: $NOVNC_PORT\n\n"
    
    printf "  ${YELLOW}XRDP:${NC}\n"
    if pgrep -x "xrdp" > /dev/null 2>&1; then
        printf "    Status: ${GREEN}Running${NC}\n"
    else
        printf "    Status: ${RED}Stopped${NC}\n"
    fi
    printf "    Port: ${XRDP_PORT:-not installed}\n\n"
    printf "  ${YELLOW}Tunnel:${NC}\n"
    parse_tunnel_config
    if [ -n "$TUNNEL_PROVIDER" ]; then
        printf "    Configured: $TUNNEL_PROVIDER on local port $TUNNEL_PORT\n"
    fi
    if pgrep -f "cloudflared.*tunnel" > /dev/null 2>&1; then
        printf "    Provider: Cloudflare\n"
        printf "    Status: ${GREEN}Running${NC}\n"
        TUNNEL_URL=$(grep -o 'https://[^[:space:]]*\.trycloudflare\.com' /tmp/cloudflared.log 2>/dev/null | head -1)
        if [ -n "$TUNNEL_URL" ]; then
            printf "    URL: ${TUNNEL_URL}\n"
        fi
    elif pgrep -x opentunnel > /dev/null 2>&1; then
        printf "    Provider: OpenTunnel\n"
        printf "    Status: ${GREEN}Running${NC}\n"
        TUNNEL_URL=$(grep -o 'https://[^[:space:]]*\.opentunnel\.xyz' /tmp/opentunnel.log 2>/dev/null | head -1)
        if [ -n "$TUNNEL_URL" ]; then
            printf "    URL: ${TUNNEL_URL}\n"
        fi
    else
        printf "    Status: ${RED}Stopped${NC}\n"
    fi
    printf "\n"
}

# Function to install SSH from the repository
install_ssh() {
    # Check if SSH is already installed
    if [ -f "/usr/local/bin/ssh" ]; then
        log "ERROR" "SSH is already installed." "$RED"
        return 1
    fi

    # A downloader is enough, most rootfs images already ship curl
    if ! command -v wget > /dev/null 2>&1 && ! command -v curl > /dev/null 2>&1; then
        log "INFO" "Installing wget." "$YELLOW"
        install_wget
    fi
    
    log "INFO" "Installing SSH." "$YELLOW"
    
    # Determine the architecture
    arch=$(detect_architecture)
    
    # URL to download the SSH binary
    url="https://github.com/ysdragon/ssh/releases/latest/download/ssh-$arch"
    
    # Download the SSH binary
    mkdir -p /usr/local/bin
    if command -v curl > /dev/null 2>&1; then
        curl -fsSL -o /usr/local/bin/ssh "$url"
    elif command -v wget > /dev/null 2>&1; then
        # Some rootfs images ship no CA bundle, so wget cannot verify
        # the certificate. Retry without verification only then.
        wget -q -O /usr/local/bin/ssh "$url" || \
            wget -q --no-check-certificate -O /usr/local/bin/ssh "$url"
    fi
    if [ ! -s /usr/local/bin/ssh ]; then
        log "ERROR" "Failed to download SSH." "$RED"
        rm -f /usr/local/bin/ssh
        return 1
    fi
    
    # Make the binary executable
    chmod +x /usr/local/bin/ssh || {
        log "ERROR" "Failed to make ssh executable." "$RED"
        return 1
    }    

    log "SUCCESS" "SSH installed successfully." "$GREEN"
}


start_ssh() {
    if [ ! -x /usr/local/bin/ssh ]; then
        log "ERROR" "SSH not installed. Run 'install-ssh' first." "$RED"
        return 1
    fi
    if pgrep -f "/usr/local/bin/ssh" > /dev/null 2>&1; then
        log "WARNING" "SSH server is already running." "$YELLOW"
        return 0
    fi
    port=$(sed -n 's/^[[:space:]]*port:[[:space:]]*//p' /ssh_config.yml 2>/dev/null | head -1 | tr -d '"')
    # Older binaries have no -d flag and exit on stdin EOF, so hold stdin open.
    if timeout 3 /usr/local/bin/ssh -h 2>&1 | grep -q -- "-d"; then
        /usr/local/bin/ssh -d > /tmp/ssh-server.log 2>&1
    else
        (tail -f /dev/null | nohup /usr/local/bin/ssh > /tmp/ssh-server.log 2>&1 &)
    fi
    sleep 2
    if pgrep -f "/usr/local/bin/ssh" > /dev/null 2>&1; then
        log "SUCCESS" "SSH server started on port ${port:-2222}." "$GREEN"
    else
        log "ERROR" "SSH server failed to start. Check /tmp/ssh-server.log" "$RED"
        return 1
    fi
}

stop_ssh() {
    if pkill -f "/usr/local/bin/ssh" > /dev/null 2>&1; then
        log "SUCCESS" "SSH server stopped." "$GREEN"
    else
        log "WARNING" "SSH server is not running." "$YELLOW"
    fi
}

# Function to show system status
show_system_status() {
    log "INFO" "System Status:" "$YELLOW"
    uptime
    # free and df show host totals under proot, cgroup files show real limits.
    if [ -f /sys/fs/cgroup/memory.max ]; then
        mem_max=$(cat /sys/fs/cgroup/memory.max 2>/dev/null)
        mem_cur=$(cat /sys/fs/cgroup/memory.current 2>/dev/null)
        if [ "$mem_max" = "max" ]; then
            printf "Memory limit: unlimited, using %s MiB\n" "$((mem_cur / 1048576))"
        elif [ -n "$mem_max" ] && [ -n "$mem_cur" ]; then
            printf "Memory: %s MiB used of %s MiB limit\n" "$((mem_cur / 1048576))" "$((mem_max / 1048576))"
        fi
    fi
    if [ -f /sys/fs/cgroup/cpu.max ]; then
        read -r cpu_quota cpu_period < /sys/fs/cgroup/cpu.max
        if [ "$cpu_quota" = "max" ]; then
            printf "CPU limit: unlimited\n"
        elif [ -n "$cpu_quota" ] && [ -n "$cpu_period" ] && [ "$cpu_period" -gt 0 ] 2>/dev/null; then
            printf "CPU limit: %s%% of one core\n" "$((cpu_quota * 100 / cpu_period))"
        fi
    fi
    free -h
    df -h
    ps aux --sort=-%mem | head -n 10
}

# Function to create a backup
create_backup() {
    ensure_tar || return 1

    backup_file="/backup_$(date +%Y%m%d%H%M%S).tar.gz"
    exclude_file="/tmp/exclude-list.txt"

    # Create a file with a list of patterns to exclude. This is more
    # compatible with different versions of tar, including busybox tar.
    # We use relative paths for exclusion as we'll be running tar from /.
    cat > "$exclude_file" <<EOF
./${backup_file#/}
./proc
./tmp
./dev
./sys
./run
./vps.config
${exclude_file#/}
EOF

    log "INFO" "Starting backup process..." "$YELLOW"
    (cd / && tar --numeric-owner -czf "$backup_file" -X "$exclude_file" .) > /dev/null 2>&1
    log "SUCCESS" "Backup created at $backup_file" "$GREEN"

    # Clean up the exclude file
    rm -f "$exclude_file"
}

# Function to restore a backup
restore_backup() {
    backup_file="$1"

    ensure_tar || return 1

    if [ -z "$backup_file" ]; then
        log "INFO" "Usage: restore <backup_file>" "$YELLOW"
        log "INFO" "Example: restore backup_20250620024221.tar.gz" "$YELLOW"
        return 1
    fi

    if [ -f "/$backup_file" ]; then
        log "INFO" "Starting restore process..." "$YELLOW"
        tar --numeric-owner -xzf "/$backup_file" -C / --exclude="$backup_file" > /dev/null 2>&1
        log "SUCCESS" "Backup restored from $backup_file" "$GREEN"
    else
        log "ERROR" "Backup file not found: $backup_file" "$RED"
    fi
}


update_scripts() {
    base="https://raw.githubusercontent.com/ysdragon/pterodactyl-vps-egg/main/scripts"
    if ! command -v curl > /dev/null 2>&1 && ! command -v wget > /dev/null 2>&1; then
        log "INFO" "Installing wget." "$YELLOW"
        install_wget
    fi
    log "INFO" "Downloading latest scripts..." "$YELLOW"
    for f in run.sh common.sh; do
        if command -v curl > /dev/null 2>&1; then
            curl -fsSL -o "/tmp/$f.new" "$base/$f" || { log "ERROR" "Failed to download $f." "$RED"; return 1; }
        else
            wget -q -O "/tmp/$f.new" "$base/$f" || wget -q --no-check-certificate -O "/tmp/$f.new" "$base/$f" || { log "ERROR" "Failed to download $f." "$RED"; return 1; }
        fi
        # Never replace a working script with a broken download.
        if ! sh -n "/tmp/$f.new"; then
            log "ERROR" "Downloaded $f failed syntax check, keeping current version." "$RED"
            rm -f /tmp/run.sh.new /tmp/common.sh.new
            return 1
        fi
    done
    if command -v curl > /dev/null 2>&1; then
        curl -fsSL -o /tmp/vnc-install.sh.new "$base/vnc/install.sh" 2>/dev/null
    else
        wget -q -O /tmp/vnc-install.sh.new "$base/vnc/install.sh" 2>/dev/null
    fi
    if [ -s /tmp/vnc-install.sh.new ] && sh -n /tmp/vnc-install.sh.new; then
        mkdir -p /usr/local/share/vps-egg
        mv /tmp/vnc-install.sh.new /usr/local/share/vps-egg/vnc-install.sh
    fi
    cp /run.sh /run.sh.bak 2>/dev/null
    cp /common.sh /common.sh.bak 2>/dev/null
    mv /tmp/run.sh.new /run.sh
    mv /tmp/common.sh.new /common.sh
    chmod +x /run.sh /common.sh
    log "SUCCESS" "Scripts updated. Restart the server to use the new version." "$GREEN"
}


install_app() {
    app="$1"
    distro=$(grep -E '^ID=' /etc/os-release | cut -d= -f2 | tr -d '"')
    case "$app" in
        wordpress|nextcloud|minecraft) ;;
        *)
            log "ERROR" "Usage: install-app <wordpress|nextcloud|minecraft>" "$RED"
            return 1
        ;;
    esac
    if ! command -v curl > /dev/null 2>&1 && ! command -v wget > /dev/null 2>&1; then
        install_wget
    fi
    download() {
        if command -v curl > /dev/null 2>&1; then curl -fsSL -o "$2" "$1"; else wget -q -O "$2" "$1" || wget -q --no-check-certificate -O "$2" "$1"; fi
    }
    download_stdout() {
        if command -v curl > /dev/null 2>&1; then curl -fsSL "$1"; else wget -q -O - "$1" || wget -q --no-check-certificate -O - "$1"; fi
    }
    log "INFO" "Installing $app on $distro. This can take a while." "$YELLOW"
    if [ "$app" = "minecraft" ]; then
        case "$distro" in
            debian|ubuntu|devuan|linuxmint|kali|altlinux) pkgs="openjdk-21-jre-headless" ;;
            fedora|centos|rocky|almalinux|ol|amzn|openEuler) pkgs="java-21-openjdk-headless" ;;
            alpine|chimera) pkgs="openjdk21-jre-headless" ;;
            arch|archlinux) pkgs="jre21-openjdk-headless" ;;
            void) pkgs="openjdk21-jre" ;;
            opensuse*|sles) pkgs="java-21-openjdk-headless" ;;
            *) pkgs="openjdk-21-jre-headless" ;;
        esac
        for p in $pkgs; do install_pkg "$p"; done
        mkdir -p /opt/minecraft
        paper_url=$(download_stdout "https://fill.papermc.io/v3/projects/paper/versions/1.21.4/builds/latest" 2>/dev/null | sed -n 's/.*"url":"\(https:[^"]*\.jar\)".*/\1/p' | head -1)
        if [ -n "$paper_url" ] && download "$paper_url" /opt/minecraft/server.jar; then
            printf 'eula=true\n' > /opt/minecraft/eula.txt
            log "SUCCESS" "Minecraft installed in /opt/minecraft" "$GREEN"
            log "INFO" "Run: cd /opt/minecraft && java -Xmx1G -jar server.jar nogui" "$YELLOW"
            log "INFO" "It listens on port 25565. Set server-port in server.properties to one of your allocated ports." "$YELLOW"
        else
            log "ERROR" "Failed to download the server jar. Java was installed, download a jar manually into /opt/minecraft." "$RED"
            return 1
        fi
        return 0
    fi
    # wordpress and nextcloud both run on PHP
    case "$distro" in
        debian|ubuntu|devuan|linuxmint|kali|altlinux) pkgs="php php-mysql php-gd php-curl php-mbstring php-xml php-zip php-intl mariadb-server unzip" ;;
        fedora|centos|rocky|almalinux|ol|amzn|openEuler) pkgs="php php-mysqlnd php-gd php-mbstring php-xml php-zip php-intl mariadb-server unzip" ;;
        alpine|chimera) pkgs="php83 php83-mysqli php83-gd php83-curl php83-mbstring php83-xml php83-zip php83-intl mariadb unzip" ;;
        arch|archlinux) pkgs="php php-gd mariadb unzip" ;;
        void) pkgs="php php-gd mariadb unzip" ;;
        opensuse*|sles) pkgs="php8 php8-mysql php8-gd php8-curl php8-mbstring php8-xml php8-zip php8-intl mariadb unzip" ;;
        *) pkgs="php unzip" ;;
    esac
    for p in $pkgs; do install_pkg "$p"; done
    ensure_tar || return 1
    if [ "$app" = "wordpress" ]; then
        mkdir -p /var/www
        download "https://wordpress.org/latest.tar.gz" /tmp/wordpress.tar.gz || { log "ERROR" "Download failed." "$RED"; return 1; }
        tar -xzf /tmp/wordpress.tar.gz -C /var/www || { log "ERROR" "Extract failed." "$RED"; return 1; }
        log "SUCCESS" "WordPress extracted to /var/www/wordpress" "$GREEN"
        log "INFO" "Start MariaDB, create a database and user, then run:" "$YELLOW"
        log "INFO" "php -S 0.0.0.0:8080 -t /var/www/wordpress" "$YELLOW"
        log "INFO" "Use one of your allocated ports instead of 8080, then open it in your browser to finish setup." "$YELLOW"
    else
        mkdir -p /var/www
        download "https://download.nextcloud.com/server/releases/latest.tar.bz2" /tmp/nextcloud.tar.bz2 || { log "ERROR" "Download failed." "$RED"; return 1; }
        tar -xjf /tmp/nextcloud.tar.bz2 -C /var/www || { log "ERROR" "Extract failed. Your tar may lack bzip2 support." "$RED"; return 1; }
        log "SUCCESS" "Nextcloud extracted to /var/www/nextcloud" "$GREEN"
        log "INFO" "Start MariaDB, create a database and user, then run:" "$YELLOW"
        log "INFO" "php -S 0.0.0.0:8080 -t /var/www/nextcloud" "$YELLOW"
        log "INFO" "Use one of your allocated ports instead of 8080, then open it in your browser to finish setup." "$YELLOW"
    fi
}

# Function to print initial banner
print_banner() {
    print_main_banner
}

# Function to print a beautiful help message
print_help_message() {
    print_help_banner
}

# Function to handle command execution
execute_command() {
    cmd="$1"
    user="$2"
    
    # Save command to history
    save_to_history "$cmd"
    
    # Handle special commands
    case "$cmd" in
        "clear"|"cls")
            printf "\033c"
            print_prompt "$user"
            return 0
        ;;
        "exit")
            cleanup
        ;;
        "history")
            if [ -f "$HISTORY_FILE" ]; then
                cat "$HISTORY_FILE"
            fi
            print_prompt "$user"
            return 0
        ;;
        "reinstall")
            reinstall
            exit 2
        ;;
        "sudo"*|"su"*)
            log "ERROR" "You are already running as root." "$RED"
            print_prompt "$user"
            return 0
        ;;
        "install-ssh")
            install_ssh
            print_prompt "$user"
            return 0
        ;;
        "install-app")
            install_app
            print_prompt "$user"
            return 0
        ;;
        "install-app "*)
            install_app "$(echo "$cmd" | cut -d' ' -f2)"
            print_prompt "$user"
            return 0
        ;;
        "start-ssh")
            start_ssh
            print_prompt "$user"
            return 0
        ;;
        "stop-ssh")
            stop_ssh
            print_prompt "$user"
            return 0
        ;;
        "install-gui")
            install_gui
            print_prompt "$user"
            return 0
        ;;
        "reinstall-gui")
            reinstall_gui
            print_prompt "$user"
            return 0
        ;;
        "start-vnc")
            start_vnc
            print_prompt "$user"
            return 0
        ;;
        "stop-vnc")
            stop_vnc
            print_prompt "$user"
            return 0
        ;;
        "start-novnc")
            start_novnc
            print_prompt "$user"
            return 0
        ;;
        "stop-novnc")
            stop_novnc
            print_prompt "$user"
            return 0
        ;;
        "install-xrdp")
            install_xrdp
            print_prompt "$user"
            return 0
        ;;
        "start-xrdp")
            start_xrdp
            print_prompt "$user"
            return 0
        ;;
        "stop-xrdp")
            stop_xrdp
            print_prompt "$user"
            return 0
        ;;
        "start-tunnel")
            start_tunnel
            print_prompt "$user"
            return 0
        ;;
        "install-tunnel")
            install_tunnel
            print_prompt "$user"
            return 0
        ;;
        "install-tunnel "*)
            install_tunnel "$(echo "$cmd" | cut -d' ' -f2)"
            print_prompt "$user"
            return 0
        ;;
        "stop-tunnel")
            stop_tunnel
            print_prompt "$user"
            return 0
        ;;
        "gui-status")
            gui_status
            print_prompt "$user"
            return 0
        ;;
        "status")
            show_system_status
            print_prompt "$user"
            return 0
        ;;
        "backup")
            create_backup
            print_prompt "$user"
            return 0
        ;;
        "restore")
            log "ERROR" "No backup file specified. Usage: restore <backup_file>" "$RED"
            print_prompt "$user"
            return 0
        ;;
        "restore "*)
            backup_file=$(echo "$cmd" | cut -d' ' -f2-)
            restore_backup "$backup_file"
            print_prompt "$user"
            return 0
        ;;
        "help")
            print_help_message
            print_prompt "$user"
            return 0
        ;;
        "update")
            update_scripts
            print_prompt "$user"
            return 0
        ;;
        *)
            eval "$cmd"
            print_prompt "$user"
            return 0
        ;;
    esac
}

# Function to run command prompt for a specific user
run_prompt() {
    user="$1"
    read -r cmd
    
    execute_command "$cmd" "$user"
    print_prompt "$user"
}

# Create history file if it doesn't exist
touch "$HISTORY_FILE"

# Set up trap for clean exit
trap cleanup INT TERM

# Print the initial banner
print_banner

# Print the initial instructions
print_instructions

# Print initial command
printf "${GREEN}root@${HOSTNAME}${NC}:${RED}$(get_formatted_dir)${NC}#\n"

# Execute autorun.sh
sh "/autorun.sh"

# Main command loop
while true; do
    run_prompt "user"
done