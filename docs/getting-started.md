# Set up the Ubuntu environment

Run the commands in this guide **inside the Ubuntu environment** as your development user. After obtaining the checkout below, run Ansible from its repository root. If you have not connected yet, start with the [host connection guide](host.md). Ansible uses a local inventory: launching it on a host computer does not provision a remote VM. For WSL, complete the [WSL prerequisites](#wsl-2) before installing.

Workstation targets Ubuntu 24.04 and 26.04 LTS on a VM, physical machine or WSL 2. The machine needs internet access and a non-root user with `sudo` access. Roles support x86_64 and aarch64 assets; the full installation CI currently runs on x86_64 for both LTS releases. Other Ubuntu releases at least as new as 24.04 pass platform validation but are not CI targets. Other distributions and older Ubuntu releases are rejected before package changes.

## Install Ansible

Install Git, Ansible and the Debian support library once. Ubuntu 26.04 sudo prompt handling is explained in [sudo compatibility](operations.md#sudo-compatibility).

```bash
sudo apt-get update
sudo apt-get install --yes git ansible-core python3-debian sudo
```

## Obtain the checkout

For a new installation, clone inside the Ubuntu filesystem and enter the repository:

```sh
mkdir -p ~/projects
cd ~/projects
git clone https://github.com/alikayar/workstation.git
cd workstation
```

If the checkout already exists, enter it and inspect local changes instead of cloning over it. Use [the update procedure](maintenance.md#update-an-existing-workstation) when adopting newer source. All remaining Ansible commands in this guide run from this checkout; `ansible.cfg` selects its local inventory.

## Apply the workstation configuration

The default security baseline enables key-only SSH for the development user and opens TCP/22 in UFW. Confirm that public-key SSH works and keep a console recovery route before applying. See the [security baseline and opt-out](security.md#ubuntu-server-baseline).

### Interactive setup

From the Workstation checkout inside Ubuntu, start the menu.

```bash
./workstation configure
```

To choose the scope interactively and preview the selected tasks in Ansible check mode, run this instead.

```bash
./workstation configure --check
```

| Screen | Controls |
| --- | --- |
| Checklist | **↑/↓** moves the highlight. **Space** selects or deselects the highlighted item. **Enter** opens the review. **Esc** skips Workstation. |
| Numbered fallback | Type comma-separated item numbers and press **Enter** to review. Type **-** to clear the selection or **S** to skip Workstation. |
| Review | **A** confirms the scope and continues. **B** or **Enter** returns to editing with your selections intact. **S** skips Workstation. In Ubuntu, submit the review choice with **Enter**. |

All optional items start unchecked. The review lists selected tools and any languages added as dependencies. The base Ubuntu setup, shell and security tasks remain included even with an empty checklist. **Ctrl+C** cancels the command. When **Ubuntu dotfiles** is selected, the Ubuntu launcher asks for Git author details if the local host variables file is absent. It offers the current global Git identity when available.

The Ubuntu menu and [Windows `wvm create`](hyperv.md#ubuntu-server-2604-clones) read the same [option catalog](../ansible/setup-options.json) and invoke `ansible/site.yml` with the chosen scope. Available options depend on the guest platform.

### Direct Ansible

Use direct Ansible when you already know the desired tags or local overrides. It reads that scope immediately and only prompts for sudo when requested. An untagged run uses the default-enabled roles and all five supported languages unless you override them. This applies to check mode too.

#### Optional Ubuntu dotfiles

The Ubuntu and Hyper-V menus start with **Ubuntu dotfiles** unchecked. For direct Ansible runs, set `-e workstation_dotfiles_enabled=true` to opt in. The option applies personal settings for the tools in the selected installation scope. A fresh Plasma installation uses its stock appearance unless you opt in to the [Hollow desktop profile](../dotfiles/plasma). Skipping dotfiles on a later run leaves existing personal settings in place.

Without dotfiles, selected runtimes and CLI tools are installed using a separate mise manifest. Use `MISE_GLOBAL_CONFIG_FILE="$HOME/.local/share/workstation/toolchain/config.toml" ~/.local/bin/mise exec -- COMMAND` to run them with Workstation's pins. SSH, xrdp and other service settings still follow the selected installation options.

#### Set your Git identity when using Git dotfiles

Create the ignored local host variables file if it does not already exist. Set the Git author name and email for the managed `.gitconfig`.

```bash
cp -n ansible/host_vars/localhost.example.yml ansible/host_vars/localhost.yml
nano ansible/host_vars/localhost.yml
```

Preview that direct scope and show pending file diffs.

```bash
ansible-playbook ansible/site.yml --check --diff --ask-become-pass
```

To apply it, run the playbook without check mode. To apply only one role, use its tag.

```bash
ansible-playbook ansible/site.yml --ask-become-pass
ansible-playbook ansible/site.yml --tags shell --ask-become-pass
ansible-playbook ansible/site.yml --tags docker --ask-become-pass
```

## Choose the installation scope

The table maps tools to their Ansible tags and flags. Optional roles still honor their enable flags when selected by tag. Omitted components stay installed if you applied them previously.

For example, merge these non-secret overrides into ignored `ansible/host_vars/localhost.yml`, preserving your Git identity:

```yaml
workstation_languages: [node, python]
agent_tools_browser_enabled: false
agent_tools_graphify_enabled: true
docker_add_user_to_group: false
workstation_security_enabled: true
```

This example narrows languages, skips managed Chrome/MCP activation and avoids adding Docker-group membership. It still installs Docker when its role is selected and does not remove existing membership/software. On ARM64, keep the architecture-derived browser default rather than forcing Chrome on. To omit a role entirely, select a reviewed tag set or use `--skip-tags`.

| Scope | Tags or setting | Prerequisites and effects |
| --- | --- | --- |
| Common prerequisites | `base` | Installer/network/archive tools, system Python and user-session support; native build tools when any language is selected |
| Shell | `shell` | Installs Zsh packages and Starship. Ubuntu dotfiles also select Zsh as the login shell and configure the prompt and navigation shortcuts. |
| Git | `git` | Installs Git. With dotfiles enabled, uses the supplied Git identity for the managed user config |
| Runtimes/shared tool binaries | `runtimes` or `mise` | Selected languages plus always-included CLI entries; PHP prerequisites/Composer follow PHP selection |
| Ubuntu CLI packages/operations | `cli_tools` | APT packages, `workstation-doctor` and task service helper; see [operations](operations.md) |
| Codex | `codex`; `codex_config` or `codex_plugins` on a prepared install | Installs the CLI. Ubuntu dotfiles enable managed settings and plugins. See [Codex ownership](codex.md) |
| Editor machine settings | `vscode` | With Ubuntu dotfiles enabled, adds missing settings for the Stable VS Code Remote-SSH server |
| Containers | `docker` | Requires systemd; service and optional Docker-group access |
| Browser | `chrome` plus `codex_config` on a prepared install | Installs Chrome and its libraries and policy on x86_64. The matching Codex MCP configuration requires Ubuntu dotfiles. |
| Indexer | `graphify` with its enabled flag | Existing mise/uv; its own pinned Python |
| Ubuntu desktop | `desktop` with `workstation_desktop_enabled: true` | Loopback xrdp, Cinnamon X11 and ChatGPT Desktop on x86_64 Ubuntu 24.04 and 26.04. Plasma X11 is an optional profile on 26.04. |
| Tailscale | `tailscale` with `workstation_tailscale_enabled: true` | Requires systemd. Installs the package and starts the daemon. Enrollment is separate. |
| Server baseline | `security`; enabled by default | Key-only SSH/UFW and other access changes; [prepare access first](security.md#ubuntu-server-baseline) |

The base role supplies native build tools when any language is selected. It also supplies the system Python used by Ansible. The Python checklist item selects the development runtime managed by mise.

The `agent_tools` tag selects its enabled helper-tool tasks together. Use the full role for a first installation because configuration-only tags assume existing tools and directories. Workstation provisioning leaves repository indexing, Codex sign-in and application tests to the user.

After Docker adds the user to its group, start a new terminal or run:

```bash
newgrp docker
```

## Add an Ubuntu desktop

Select **Ubuntu desktop + xrdp** in either setup menu. Select **Chrome for Testing** as well if you want the managed browser for desktop sign-in links. If you already know the desired scope, apply the desktop and browser tags from inside Ubuntu as the development user.

```bash
ansible-playbook ansible/site.yml --tags chrome,desktop --ask-become-pass -e workstation_desktop_enabled=true
```

To include the desktop in normal untagged Workstation applies, set `workstation_desktop_enabled: true` in `ansible/host_vars/localhost.yml`. Keep the existing Git identity and other host variables when reapplying the full playbook. The role starts xrdp with a loopback listener, adds a Cinnamon X11 session for users without a `~/.xsession`, and installs the official ChatGPT Desktop preview if the package is absent. On Ubuntu 26.04, the role prepares the xrdp session socket directories on each apply and before the session manager starts. Rerun the same apply after an interrupted installation. Use the supported APT update procedure for an installed desktop app. [ChatGPT Desktop for Linux](https://learn.chatgpt.com/docs/linux/linux-app)

With Ubuntu dotfiles selected, Cinnamon uses a Catppuccin Macchiato Cinnamon panel and terminal palette, the Yaru dark application theme and the CC0 *Sublime Purple Night Sky* wallpaper. The single bottom panel puts the Cinnamon menu on the left, grouped application icons in the center, and the system tray, keyboard indicator and clock on the right. Open the Cinnamon menu for Terminal, Chrome for Testing and ChatGPT favorites when their launchers are installed. Use the keyboard indicator to switch between Turkish Q and English US. The role also adopts this panel layout for existing sessions using Cinnamon's stock layout. Custom panel layouts and the settings of retained applets, including pinned applications, are preserved. Sign out of Cinnamon and sign back in after applying the role to load the new defaults. [Catppuccin palette](https://catppuccin.com/palette/) · [Wallpaper and CC0 dedication](https://commons.wikimedia.org/wiki/File:Sublime_purple_night_sky_(Unsplash).jpg)

### Connect to the desktop over SSH

Open a tunnel on the computer running your RDP client. Replace `workstation` with the SSH alias that reaches the VM from that computer.

```sh
ssh -N -o ExitOnForwardFailure=yes -L 127.0.0.1:13389:127.0.0.1:3389 workstation
```

Keep the tunnel open and point your RDP client at `127.0.0.1:13389`. On Windows, run `mstsc /v:127.0.0.1:13389`. In the xrdp login window, select **Xorg** and enter the VM user's password. Press **Ctrl+C** in the SSH terminal to close the tunnel. In Cinnamon, open **ChatGPT** from the menu to sign in. The role uses Workstation Chrome for Cinnamon sign-in links when Chrome is available and the user has no default browser.

### Try Plasma X11 on Ubuntu 26.04

Run the desktop role from inside the VM as the user who signs in to RDP. Save open work and sign out of Cinnamon before connecting again. Keep the existing SSH tunnel and select **Xorg** in xrdp.

```bash
ansible-playbook ansible/site.yml --tags desktop --ask-become-pass \
  -e workstation_desktop_enabled=true -e workstation_desktop_session=plasma-x11
```

On a fresh system, this command starts Plasma with its stock appearance. Add `-e workstation_dotfiles_enabled=true` to apply Hollow. To keep that choice on future runs, set the same variable to `true` in the local host variables. A custom `~/.xsession` must be backed up and moved aside before the role can select Plasma. Existing Plasma user settings and saved layouts take precedence over the supplied defaults. Plasma X11 is experimental on this release. [Kubuntu session support](https://kubuntu.org/news/kubuntu-26-04-release-notes/)

#### Using the Hollow desktop

| Area | What to expect |
| --- | --- |
| Panels | The top bar holds the launcher, Projects folder, minimize-all, resource monitors, tray and 24-hour clock. The bottom dock holds pinned and running apps, including Kitty, Kate and VS Code. |
| Resource details | Click CPU or RAM for the busiest processes. Click disk for per-process I/O, then open **Folders** to measure directory sizes on demand. Network shows upload and download activity. |
| Kate | Open a parent folder and choose a discovered repository in the Git panel. Left-click a changed file to reuse the diff preview in the current split. Middle-click to keep a diff open. After a save, Git status preserves the selection and scroll position. In the project tree, editing or pinning a preview also keeps that file open. |
| Terminal and editor | Kitty and Konsole use JetBrains Mono. Fastfetch shows the Moon Moth in Kitty, ANSI artwork in Konsole, and readings only below 76 columns. Kitty closes without a confirmation prompt. VS Code opened from the menu uses the [Ubuntu desktop settings](vscode.md#ubuntu-desktop-client). |
| Workspace | The Code and Review desktops use Hollow colors, Papirus Dark icons and the Altgeçit wallpaper. The lock screen uses the same wallpaper. KWin seeds a 65/35 split for an unused default tile layout. Hold **Shift** while dragging to tile a window. The profile shortens animations and disables blur and file indexing. |
| Shortcuts | **Meta+C** opens Kitty, **Meta+B** Kate, **Meta+E** Dolphin and **Alt+Space** KRunner. The tray includes clipboard history, notifications and the keyboard indicator. |

#### RDP keyboard and session selection

The role fills in missing Turkish Q support for xrdp releases using INI keyboard maps.

On an Ubuntu 26.04 Workstation with Docker, set `workstation_desktop_xrdp_evdev_enabled: true` to use the pinned upstream development build with evdev keycodes. This corrects AltGr being interpreted as Left Arrow in some Chromium/Electron applications. It keeps the SSH tunnel's loopback RDP endpoint at port 3389. Sign out of the old desktop before its first apply and reconnect after the listener switches. Set it back to `false` and reapply the desktop role to use Ubuntu's packaged listener. [xrdp keyboard mappings](https://github.com/neutrinolabs/xrdp/wiki/Keyboard-mappings)

To return to Cinnamon, sign out and use this command over SSH before reconnecting to RDP. A normal desktop apply also selects Cinnamon by default. Set `workstation_desktop_session: plasma-x11` in `ansible/host_vars/localhost.yml` to keep selecting Plasma on future applies.

```bash
printf '%s\n' cinnamon > ~/.config/workstation/desktop-session
```

## Install Tailscale on a VM

Select **Tailscale** in either setup menu. To add it separately after the Ubuntu base setup, run this command from the Workstation checkout inside the VM.

```bash
ansible-playbook ansible/site.yml --tags tailscale --ask-become-pass \
  -e workstation_tailscale_enabled=true
```

Set `workstation_tailscale_enabled: true` in ignored `ansible/host_vars/localhost.yml` to include Tailscale in future untagged Ansible runs. The role installs the official stable package when needed and enables and starts `tailscaled`. Manage account sign-in, tailnet enrollment, access grants, DNS, routes and service exposure separately. [Tailscale for Linux](https://tailscale.com/docs/install/linux)

Check the daemon with `systemctl status tailscaled` and read its logs with `journalctl -u tailscaled`. For optional tailnet-only RDP, follow the [desktop access boundaries](security.md#desktop-and-tailnet-access).

## Recognize completion

The playbook must finish without failed tasks. Open a new SSH/login session for shell and group changes. Connect to the intended VM account, confirm command resolution from the active project using the [inspection procedure](operations.md#inspect-the-agent-environment), and complete Codex/Git-host sign-in separately when needed. No credentials or application dependencies are supplied by the playbook.

Next, [connect your editor or Codex](host.md#prepare-the-vm-and-connect-the-app). Use [maintenance](maintenance.md#update-an-existing-workstation) for later updates and [verification](verification.md) for test commands and coverage.

## WSL 2

Use a WSL 2 Ubuntu distribution and clone projects into its Linux filesystem, for example `~/projects/`, rather than a Windows-mounted project directory. Windows-specific prerequisites stay outside this Linux playbook.

The default security baseline and native Docker Engine require systemd. Check `ps -p 1 -o comm=` before applying it. If PID 1 is not systemd, merge the following into `/etc/wsl.conf`, preserving any existing sections:

```ini
[boot]
systemd=true
```

Then run `wsl --shutdown` from Windows PowerShell and reopen Ubuntu. The Docker role reports a prerequisite error before installation when systemd is unavailable. See [Microsoft's WSL systemd instructions](https://learn.microsoft.com/en-us/windows/wsl/systemd).

If you use Docker Desktop with WSL integration, keep systemd available for the default security baseline. Leave **Docker** unchecked in the Workstation menu so Docker Desktop manages the engine. For a direct Ansible apply, skip the Docker role.

```bash
ansible-playbook ansible/site.yml --skip-tags docker --ask-become-pass
```

GPU drivers and AI model environments are not managed by Workstation. NVIDIA's Windows driver supplies WSL CUDA access; do not install a Linux NVIDIA display driver inside WSL. See [NVIDIA's WSL guide](https://docs.nvidia.com/cuda/wsl-user-guide/).
