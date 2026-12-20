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
printf "${GREEN}Starting..${NC}\n"
sleep 1
printf "\033c"

# Function to handle cleanup on exit
cleanup() {
    log "INFO" "Session ended. Goodbye!" "$GREEN"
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
    # first deleted the loader and libraries it needs.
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
    
    if pgrep -x "Xvnc" > /dev/null 2>&1 || pgrep -x "Xtightvnc" > /dev/null 2>&1; then
        log "WARNING" "VNC server is already running." "$YELLOW"
        return 0
    fi
    
    log "INFO" "Starting VNC server on port $VNC_PORT..." "$YELLOW"
    
    VNC_DISPLAY_NUM=$((VNC_PORT - 5900))
    if [ "$VNC_DISPLAY_NUM" -lt 1 ]; then
        VNC_DISPLAY_NUM=1
    fi
    
    mkdir -p "$HOME/.vnc" 2>/dev/null
    mkdir -p /tmp/.X11-unix 2>/dev/null || true
    
    pkill -f "Xtigervnc.*:$VNC_DISPLAY_NUM" > /dev/null 2>&1 || true
    pkill -f "Xvnc.*:$VNC_DISPLAY_NUM" > /dev/null 2>&1 || true
    pkill -f "tint2" > /dev/null 2>&1 || true
    sleep 1
    
    start_desktop_env() {
        export DISPLAY=":$VNC_DISPLAY_NUM"
        export HOME="$HOME"
        export XDG_RUNTIME_DIR="/tmp/runtime-$(id -u)"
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
                marco 2>/dev/null &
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
    
    pkill -f "Xvnc" > /dev/null 2>&1
    pkill -f "Xtigervnc" > /dev/null 2>&1
    pkill -f "x11vnc" > /dev/null 2>&1
    pkill -f "Xvfb" > /dev/null 2>&1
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

start_tunnel() {
    if [ ! -f "$GUI_CONFIG_FILE" ]; then
        log "ERROR" "GUI not installed. Run 'install-gui' first." "$RED"
        return 1
    fi
    
    if pgrep -f "cloudflared.*tunnel" > /dev/null 2>&1; then
        log "WARNING" "Tunnel is already running." "$YELLOW"
        return 0
    fi
    
    install_cloudflared || return 1
    
    parse_gui_config
    
    if ! pgrep -f "websockify" > /dev/null 2>&1; then
        start_novnc
        sleep 3
    fi
    
    retries=0
    while [ $retries -lt 10 ]; do
        if netstat -tln 2>/dev/null | grep -q ":$NOVNC_PORT " || ss -tln 2>/dev/null | grep -q ":$NOVNC_PORT "; then
            break
        fi
        sleep 1
        retries=$((retries + 1))
    done
    
    if [ $retries -eq 10 ]; then
        log "ERROR" "noVNC not listening on port $NOVNC_PORT after 10 seconds" "$RED"
        return 1
    fi
    
    log "INFO" "Starting Cloudflare tunnel for noVNC (port $NOVNC_PORT)..." "$YELLOW"
    
    TUNNEL_LOG="/tmp/cloudflared.log"
    cloudflared tunnel --url "http://localhost:$NOVNC_PORT" > "$TUNNEL_LOG" 2>&1 &
    
    sleep 5
    
    TUNNEL_URL=$(grep -o 'https://[^[:space:]]*\.trycloudflare\.com' "$TUNNEL_LOG" | head -1)
    
    if [ -n "$TUNNEL_URL" ]; then
        log "SUCCESS" "Tunnel started!" "$GREEN"
        printf "\n${CYAN}========================================${NC}\n"
        printf "${GREEN}noVNC URL: ${WHITE}${TUNNEL_URL}/vnc.html${NC}\n"
        printf "${CYAN}========================================${NC}\n\n"
        log "INFO" "Share this URL to access your desktop from anywhere" "$YELLOW"
    else
        log "WARNING" "Tunnel started but URL not yet available" "$YELLOW"
        log "INFO" "Check $TUNNEL_LOG for the URL" "$YELLOW"
    fi
}

stop_tunnel() {
    log "INFO" "Stopping Cloudflare tunnel..." "$YELLOW"
    pkill -f "cloudflared.*tunnel" > /dev/null 2>&1
    log "SUCCESS" "Tunnel stopped." "$GREEN"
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
        log "ERROR" "XRDP package not available for $distro." "$RED"
        return 1
    fi
    printf "Enter XRDP port (one of your allocated ports): "
    read -r xrdp_port
    printf "Enter XRDP password: "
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
    if command -v xrdp-sesman > /dev/null 2>&1; then
        xrdp-sesman > /dev/null 2>&1 &
        sleep 1
    fi
    xrdp --nodaemon > /dev/null 2>&1 &
    sleep 2
    if pgrep -x "xrdp" > /dev/null 2>&1; then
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
    if pgrep -f "cloudflared.*tunnel" > /dev/null 2>&1; then
        printf "    Status: ${GREEN}Running${NC}\n"
        TUNNEL_URL=$(grep -o 'https://[^[:space:]]*\.trycloudflare\.com' /tmp/cloudflared.log 2>/dev/null | head -1)
        if [ -n "$TUNNEL_URL" ]; then
            printf "    URL: ${TUNNEL_URL}/vnc.html\n"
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

# Function to show system status
show_system_status() {
    log "INFO" "System Status:" "$GREEN"
    uptime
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