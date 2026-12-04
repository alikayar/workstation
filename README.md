<h1 align="center"><img src="docs/assets/workstation-logo.png" alt="Workstation" width="680"></h1>

<p align="center"><strong>A rebuildable Ubuntu environment for development.</strong></p>

<p align="center">
  <a href="https://github.com/alikayar/workstation/actions/workflows/ci.yml"><img src="https://github.com/alikayar/workstation/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue" alt="MIT license"></a>
  <a href="docs/getting-started.md"><img src="https://img.shields.io/badge/Ubuntu-24.04%20%7C%2026.04-E95420?logo=ubuntu&amp;logoColor=white" alt="Ubuntu 24.04 and 26.04"></a>
  <a href="docs/windows.md"><img src="https://img.shields.io/badge/Windows%2011%20Pro-Hyper--V-0078D4" alt="Windows 11 Pro with Hyper-V"></a>
  <a href="docs/getting-started.md"><img src="https://img.shields.io/badge/Provisioning-Ansible-EE0000?logo=ansible&amp;logoColor=white" alt="Ansible provisioning"></a>
</p>

Run project code, dependencies and coding agents inside a dedicated Ubuntu environment. Connect from the host over SSH, and use Ansible to recreate the development setup. Optional Windows tooling builds reusable Hyper-V images and manages independent guest clones.

## Get started

| Starting point | Guide |
| --- | --- |
| Existing Ubuntu VM or physical Ubuntu system | [Install prerequisites and launch the Ubuntu setup menu](docs/getting-started.md) |
| Windows 11 Pro with Hyper-V | [Install wvm](docs/windows.md#the-wvm-command), then [create a VM](docs/hyperv.md#create-a-vm) |
| WSL 2 Ubuntu | [Prepare WSL and choose Docker integration](docs/getting-started.md#wsl-2) |
| Environment already installed | [Connect Codex or VS Code over SSH](docs/host.md) |

The base setup includes the Ubuntu shell, Git and shared CLI tools. Choose optional languages, Docker, Codex, Graphify, Chrome, an Ubuntu desktop or Tailscale in the setup menu. The Windows VM creator and the Ubuntu launcher share the same catalog and Ansible playbook. See the [tool inventory](docs/tools.md) and [documentation home](docs/index.md).

The default Ubuntu baseline changes SSH and firewall policy. Select Ubuntu dotfiles to apply the personal shell, Git, editor and desktop profiles. The option is off by default. Selecting Codex together with dotfiles applies the full-access Codex profile. Selecting Docker grants root-equivalent authority through its default group. Review [installation scope](docs/getting-started.md#choose-the-installation-scope) and [security boundaries](docs/security.md).

## Ubuntu desktop

On x86_64 Ubuntu 24.04 and 26.04, select **Ubuntu desktop + xrdp** for a Cinnamon X11 session. Ubuntu 26.04 also offers an experimental KDE Plasma X11 session. Both use the same SSH tunnel and RDP login. [Desktop installation and connection](docs/getting-started.md#add-an-ubuntu-desktop)

Select **Ubuntu dotfiles** with Plasma for the Hollow desktop. The top panel shows CPU, memory, disk and network activity. Click CPU or memory to see busy processes, or disk to inspect I/O and folder sizes. The dock opens Kitty, Kate and VS Code. In Kate you can browse several repositories from a parent folder and review changes in a single diff preview. [Plasma setup and shortcuts](docs/getting-started.md#try-plasma-x11-on-ubuntu-2604)

## License

[MIT](LICENSE). Bundled third-party assets are covered by their [own license notices](THIRD_PARTY_NOTICES.md).
