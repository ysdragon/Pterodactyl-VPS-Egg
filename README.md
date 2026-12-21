<div align="center">

# Pterodactyl VPS Egg

[![License](https://img.shields.io/github/license/ysdragon/Pterodactyl-VPS-Egg?style=for-the-badge)](https://github.com/ysdragon/Pterodactyl-VPS-Egg/blob/main/LICENSE)
[![CodeFactor](https://img.shields.io/codefactor/grade/github/ysdragon/pterodactyl-vps-egg?style=for-the-badge)](https://www.codefactor.io/repository/github/ysdragon/pterodactyl-vps-egg)
[![GitHub Stars](https://img.shields.io/github/stars/ysdragon/Pterodactyl-VPS-Egg?style=for-the-badge)](https://github.com/ysdragon/Pterodactyl-VPS-Egg/stargazers)
[![GitHub Issues](https://img.shields.io/github/issues/ysdragon/Pterodactyl-VPS-Egg?style=for-the-badge)](https://github.com/ysdragon/Pterodactyl-VPS-Egg/issues)

**A powerful and lightweight Virtual Private Server (VPS) egg for Pterodactyl, Pelican and Calagopus panels**

*Supporting multiple architectures and 20+ Linux distributions*

[📋 Quick Start](#-quick-start) • [🔧 Commands](#-available-custom-commands) • [🔐 SSH Setup](#-ssh-configuration) • [🖥️ GUI/VNC Setup](#%EF%B8%8F-guiremote-desktop-configuration) • [🤝 Contributing](#-contributing)

</div>

---

## Sponsors

<p align="center">
  <a href="https://cubepath.com/?utm_source=open-source&utm_medium=referral&utm_campaign=hosted-on-cubepath">
    <img alt="" src="https://cubepath.com/brand/cubepath-icon.png" width="64" height="64">
    <br>
    <strong>Hosted on CubePath</strong>
  </a>
</p>

---

## ✨ Features

- 🚀 **Easy Deployment** - One-click installation and setup
- 🔧 **Customizable** - Flexible configurations for various use cases
- 🏗️ **Multi-Architecture** - Support for AMD64, ARM64, and RISCV64
- 🐧 **20+ Linux Distros** - Wide range of operating systems supported
- 🔌 **Port Management** - TCP/UDP support with dynamic port mapping
- 🖥️ **GUI/Remote Desktop** - VNC with browser access via noVNC, plus XRDP for native RDP clients
- 🧩 **Application Installer** - One-command WordPress, Nextcloud, and Minecraft setup
- 🌐 **Flexible Tunnels** - Expose any local port through Cloudflare or OpenTunnel
- 🔄 **Self-Update** - Refresh the management scripts without reinstalling

## 🏗️ Supported Architectures

| Architecture | Status | Notes |
|-------------|--------|-------|
| amd64 | ✅ Full Support | Recommended for most users |
| arm64 | ✅ Full Support | Ideal for ARM-based servers |
| riscv64 | ✅ Full Support | Ideal for RISCV-based servers |

> [!NOTE]
> This egg supports most rootfs images for the `riscv64` architecture, including native support for Chimera Linux.

## <img width="20" height="20" src="https://www.kernel.org/theme/images/logos/favicon.png" /> Available Linux Distributions
- <img width="16" height="16" src="https://rockylinux.org/favicon.png" /> Rocky Linux
- <img width="16" height="16" src="https://almalinux.org/fav/favicon.ico" /> AlmaLinux
- <img width="16" height="16" src="https://www.centos.org/assets/img/favicon.png" /> CentOS
- <img width="16" height="16" src="https://www.oracle.com/asset/web/favicons/favicon-32.png" /> Oracle Linux
- <img width="16" height="16" src="https://netplan.readthedocs.io/en/latest/_static/favicon.png" /> Ubuntu
- <img width="16" height="16" src="https://www.debian.org/favicon.ico" /> Debian
- <img width="16" height="16" src="https://github.com/bin456789/reinstall/assets/7548515/f74b3d5b-085f-4df3-bcc9-8a9bd80bb16d" /> Kali Linux
- <img width="16" height="16" src="https://www.devuan.org/ui/img/favicon.ico" /> Devuan Linux
- <img width="16" height="16" src="https://www.alpinelinux.org/alpine-logo.ico" /> Alpine Linux
- <img width="16" height="16" src="https://archlinux.org/static/favicon.png" /> Arch Linux
- <img width="16" height="16" src="https://www.gentoo.org/assets/img/logo/gentoo-g.png" /> Gentoo Linux
- <img width="16" height="16" src="https://voidlinux.org/assets/img/favicon.png" /> Void Linux
- <img width="16" height="16" src="http://www.slackware.com/favicon.ico" /> Slackware Linux
- <img width="16" height="16" src="https://static.opensuse.org/favicon.ico" /> openSUSE
- <img width="16" height="16" src="https://fedoraproject.org/favicon.ico" /> Fedora
- <img width="16" height="16" src="https://chimera-linux.org/assets/icons/favicon48.png" /> Chimera Linux
- <img width="16" height="16" src="https://aws.amazon.com/favicon.ico" /> Amazon Linux
- <img width="16" height="16" src="https://www.plamolinux.org/images/garland_logo.jpg" /> Plamo Linux
- <img width="16" height="16" src="https://linuxmint.com/web/img/favicon.ico" /> Linux Mint
- <img width="16" height="16" src="https://en.altlinux.org/favicon.svg" /> Alt Linux
- <img width="16" height="16" src="https://www.openeuler.org/favicon.ico" /> openEuler

## 🚀 Quick Start

### 📥 Installation

1. **Download the Egg**
   - Download the [`egg-vps.json`](egg-vps.json) configuration file from this repository.

2. **Import to your panel**
   - Navigate to your Pterodactyl, Pelican or Calagopus admin panel
   - Go to **Nests** > **Import Egg** (or the equivalent egg import in your panel)
   - Upload the `egg-vps.json` file
   - Configure the egg settings as needed

3. **Deploy Your VPS**
   - Create a new server using the VPS egg
   - Configure system resources (RAM, CPU, Disk, etc.)
   - Start your instance

### 🖥️ First Steps

Once your VPS is running:

1. **Access the Console** - Use your panel's web console to interact with your VPS
2. **Run `help`** - View all available custom commands
3. **Customize Settings** - Configure your environment as needed

## 🔧 Available Custom Commands

The VPS egg includes several built-in commands to help you manage your server:

| Command | Description | Usage |
|---------|-------------|-------|
| `help` | Display available commands | `help` |
| `clear` / `cls` | Clear the screen | `clear` or `cls` |
| `exit` | Shutdown the server | `exit` |
| `history` | Show command history | `history` |
| `reinstall` | Reinstall the operating system | `reinstall` |
| `install-ssh` | Install the custom SSH server | `install-ssh` |
| `start-ssh` | Start the SSH server in the background | `start-ssh` |
| `stop-ssh` | Stop the SSH server | `stop-ssh` |
| `install-app` | Install a supported application | `install-app <wordpress\|nextcloud\|minecraft>` |
| `status` | Show system status information | `status` |
| `backup` | Create a system backup | `backup` |
| `restore` | Restore a system backup | `restore <backup_file>` |
| `install-gui` | Install desktop environment + VNC server | `install-gui` |
| `start-vnc` | Start the VNC server | `start-vnc` |
| `stop-vnc` | Stop the VNC server | `stop-vnc` |
| `start-novnc` | Start noVNC for browser access | `start-novnc` |
| `stop-novnc` | Stop noVNC | `stop-novnc` |
| `install-xrdp` | Install XRDP (requires `install-gui`) | `install-xrdp` |
| `start-xrdp` | Start the XRDP server | `start-xrdp` |
| `stop-xrdp` | Stop the XRDP server | `stop-xrdp` |
| `install-tunnel` | Install and configure a tunnel provider | `install-tunnel [cloudflare\|opentunnel]` |
| `start-tunnel` | Start the configured tunnel | `start-tunnel` |
| `stop-tunnel` | Stop the tunnel | `stop-tunnel` |
| `gui-status` | Show GUI and tunnel status | `gui-status` |
| `update` | Update the management scripts | `update` |

> [!NOTE]
> All commands are available immediately after the server starts. Use `help` to view this list anytime.

> [!WARNING]
> The `reinstall` command will completely wipe all data on the server. Use with caution.

## 🔐 SSH Configuration

### Install the Custom SSH Server:
   - After installing the desired distro, use the `install-ssh` command to install our custom SSH server.

### SSH Service Control

Use `start-ssh` to launch the SSH server in the background and `stop-ssh` to stop it:

```sh
start-ssh
stop-ssh
```

`start-ssh` checks `/ssh_config.yml` for the configured port and writes server output to `/tmp/ssh-server.log`.

### Configuration Options

The configuration file is located at `/ssh_config.yml` and supports the following options:

### SSH Options

| Option | Description | Default |
|--------|-------------|---------|
| `port` | Port number for SSH server | `2222` |
| `user` | Username for SSH authentication | `root` |
| `password` | Password for SSH authentication (supports plain text, bcrypt hash, or argon2 hash) | `password` |
| `timeout` | Connection timeout in seconds (comment out or set to 0 to disable) | `300` |

### SFTP Options

| Option | Description | Default |
|--------|-------------|---------|
| `enable` | Enable or disable SFTP support | `true` |

> [!NOTE] 
> The `timeout` setting is optional and can be omitted from the configuration.

> [!WARNING]
> The default password "password" is insecure and **MUST** be changed immediately after installation for security reasons.

### Example `/ssh_config.yml` Configuration

Here is an example configuration file:

```yml
ssh:
  port: "2222"
  user: "root"
  password: "password"
  # timeout: 30

sftp:
  enable: true
```

## 🧩 Application Installer

Install a supported application with `install-app`:

| Application | Install Location | Notes |
|-------------|------------------|-------|
| WordPress | `/var/www/wordpress` | Installs PHP, MariaDB, and required extensions |
| Nextcloud | `/var/www/nextcloud` | Installs PHP, MariaDB, and required extensions |
| Minecraft | `/opt/minecraft` | Installs Java 21 and the Paper server |

```sh
install-app wordpress
install-app nextcloud
install-app minecraft
```

WordPress and Nextcloud are extracted but not configured. Start MariaDB, create a database and user, then launch the PHP development server on one of your allocated ports:

```sh
php -S 0.0.0.0:8080 -t /var/www/wordpress
php -S 0.0.0.0:8080 -t /var/www/nextcloud
```

For Minecraft, start the server from its directory and set `server-port` in `server.properties` to an allocated port:

```sh
cd /opt/minecraft
java -Xmx1G -jar server.jar nogui
```

## 🖥️ GUI/Remote Desktop Configuration

The VPS egg supports full GUI/remote desktop functionality with VNC server and browser-based access via noVNC.

### Install the Desktop Environment:
   - After installing the desired distro, use the `install-gui` command to install a desktop environment and VNC server.

### Available Desktop Environments

| Desktop Environment | Description | Approximate Size |
|---------------------|-------------|------------------|
| XFCE4 | Lightweight and full-featured | ~200MB |
| LXDE | Very lightweight | ~100MB |
| LXQt | Modern lightweight Qt-based | ~150MB |
| MATE | Traditional desktop experience | ~300MB |

### Supported Distributions for GUI

| Distribution | Status |
|-------------|--------|
| Debian/Ubuntu/Kali/Devuan/Linux Mint | ✅ Full Support |
| Alpine/Chimera | ✅ Full Support |
| Arch Linux | ✅ Full Support |
| Fedora | ✅ Full Support |
| Void Linux | ✅ Full Support |
| CentOS/Rocky/AlmaLinux/Oracle Linux | ❌ Not Supported |
| openSUSE | ❌ Not Supported |

### Configuration Options

The configuration file is located at `/gui_config.yml` and is automatically created during installation:

### Desktop Options

| Option | Description | Default |
|--------|-------------|---------|
| `environment` | Selected desktop environment | User selected |
| `startup_command` | Command to start the DE | Auto-detected |

### VNC Options

| Option | Description | Default |
|--------|-------------|---------|
| `port` | Port number for VNC server | `5901` |
| `password` | Password for VNC authentication | User defined |
| `resolution` | Screen resolution | `1280x720` |
| `depth` | Color depth | `24` |

### noVNC Options

| Option | Description | Default |
|--------|-------------|---------|
| `enable` | Enable noVNC web access | `true` |
| `port` | Port number for noVNC web interface | `6080` |

### XRDP Options

XRDP provides native RDP access to the desktop. Run `install-xrdp` after `install-gui`, then use `start-xrdp` and `stop-xrdp` to control the server.

| Option | Description | Default |
|--------|-------------|---------|
| `enable` | Enable XRDP | `true` |
| `port` | Port number for XRDP | User selected |
| `username` | Username for RDP login | `vpsuser` |
| `password` | Password for RDP login | User defined |

**XRDP is supported on:** Debian, Ubuntu, Kali, Devuan, Linux Mint, Alt Linux, Fedora, Arch Linux, Alpine, Chimera and Void Linux.

> [!NOTE]
> On Arch Linux, Chimera Linux and Void Linux, XRDP is built from source because those repositories do not provide a package. The build can take several minutes.

> [!NOTE]
> Remember to configure the VNC, noVNC and XRDP ports in your panel allocations!

> [!WARNING]
> The default VNC password should be changed immediately after installation for security reasons.

### Example `/gui_config.yml` Configuration

Here is an example configuration file:

```yml
desktop:
  environment: "xfce4"
  startup_command: "startxfce4"

vnc:
  port: "5901"
  password: "your_secure_password"
  resolution: "1280x720"
  depth: "24"

novnc:
  enable: true
  port: "6080"

xrdp:
  enable: true
  port: "3389"
  username: "vpsuser"
  password: "your_secure_password"
```

### Accessing Your Desktop

1. **Via VNC Client**: Connect to `<server-ip>:<vnc_port>` using any VNC client
2. **Via Browser (noVNC)**: Navigate to `http://<server-ip>:<novnc_port>` in your web browser
3. **Via RDP Client**: After `install-xrdp` and `start-xrdp`, connect to `<server-ip>:<xrdp_port>` as the configured XRDP user
4. **Via Tunnel**: Run `install-tunnel` once, then `start-tunnel` to expose a local port through Cloudflare or OpenTunnel

## 🌐 Tunnel Configuration

Tunnels expose a local service through a public URL, which is useful when the server is behind NAT or you do not want to open inbound ports.

### Install a Tunnel Provider

```sh
install-tunnel
```

You can also choose the provider directly:

```sh
install-tunnel cloudflare
install-tunnel opentunnel
```

The installer asks which local port to expose. If a GUI is installed, it defaults to the noVNC port (`6080`).

### Tunnel Options

The configuration is stored in `/tunnel_config.yml`:

```yml
tunnel:
  provider: "cloudflare"
  port: "6080"
```

| Option | Description | Default |
|--------|-------------|---------|
| `provider` | Tunnel provider: `cloudflare` or `opentunnel` | User selected |
| `port` | Local port to expose | noVNC port when GUI is installed |

### Start and Stop

```sh
start-tunnel
stop-tunnel
```

`start-tunnel` verifies that something is listening on the configured local port before launching the tunnel. Only one tunnel can run at a time; starting a provider stops the other one first. Use `gui-status` to see the configured provider, running state, and public URL.

> [!NOTE]
> OpenTunnel provides prebuilt binaries for amd64 and arm64 only. Use Cloudflare on other architectures.
>
> Existing GUI installations without `/tunnel_config.yml` fall back to Cloudflare on the noVNC port.

## 🔄 Updating the Scripts

Use `update` to fetch the latest management scripts without reinstalling the server:

```sh
update
```

The command downloads the latest `run.sh` and `common.sh`, checks them for syntax errors, and keeps the previous versions as `/run.sh.bak` and `/common.sh.bak`. Restart the server from the panel after updating.

## 🤝 Contributing

Contributions are welcome! If you have any suggestions, improvements, or bug fixes, feel free to submit a pull request or open an issue.

### How to Contribute
1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add some amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📄 License
This project is open-source and available under the MIT License. See the [LICENSE](LICENSE) file for more details.
