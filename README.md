# Linux Optimizer

## This Bash script automates the optimization of your Linux server.
#### Notes:
 1. This script is designed for execution on Linux server environments, including VPS, VDS, Dedicated, and Bare Metal systems. It is not recommended for use on Linux desktop environments.
 2. Modifying the kernel (options 1 and 11) may result in removing or resetting some GPU drivers.
 3. Some VMs do not support kernel changes (options 1 and 11). Installing XanMod could cause the VM to break. Please be cautious and test beforehand.

### It performs the following tasks:
       
0. Fix `hosts` file and DNS _(temporarily)_:
    - Check and add 127.0.1.1 and server hostname to `/etc/hosts`.
    
    *Original `hosts` file is backed up at `/etc/hosts.bak`.*
    - Only if DNS is **not** working: add `Cloudflare-Security` DNS servers _`(1.1.1.2, 1.0.0.2)`_ to `/etc/resolv.conf`, keeping the old nameservers as fallback. A working DNS is left untouched.
    
    *Original `dns` file is backed up at `/etc/resolv.conf.bak`.*

    *Backups are only made on the first run, so running the script again never overwrites your original files.*


1. Update, Upgrade, and Clean the server:
    - _Update_
    - _Upgrade_
    - _Full-Upgrade_
    - _AutoRemove_
    - _AutoClean_
    - _Clean_
    - _Limit the systemd journal to 200MB (100MB with menu option 3)_


2. Disable Terminal Ads _(Only on Ubuntu)_.


3. Install XanMod Kernel _(Only on Ubuntu 24.04+ & Debian 12+, x86-64)_:
    - Enable BBRv3.
    - CloudFlare TCP Optimizations.
    - Skipped automatically on containers (LXC/OpenVZ), Secure Boot, and releases XanMod doesn't support.
    - Options **1** and **11** use [official XanMod](https://xanmod.org/) by default. On servers in Iran where upstream is blocked, select `tuna` for [Tsinghua University's TUNA mirror](https://mirrors.tuna.tsinghua.edu.cn/help/xanmod/) in China. Enter keeps the current choice. Option **1** asks this at the start, then runs without questions until the reboot prompt. The ArvanCloud setting is only a hint.
    - To change or repair the repository while running XanMod, choose **11**, answer **y**, then enter `official` to return to `https://deb.xanmod.org` or `tuna` to use `https://mirrors.tuna.tsinghua.edu.cn/xanmod`. This only updates the repository and key. Option 11 skips the general upgrade and cleanup.
    - For scripted menu input, run `sudo XANMOD_MIRROR=tuna bash linux-optimizer.sh` or `sudo XANMOD_MIRROR=official bash linux-optimizer.sh` and select **1** or **11**. These are the only accepted values. Piped input gets no extra mirror questions. With the variable unset, a running XanMod kernel normally skips setup.
    - The optimizer checks the installed key, then tries XanMod's `archive.key` and Ubuntu's HTTPS keyserver against the pinned primary fingerprint `D38D 7D1D A134 9567 ADED  882D 86F7 D09E E734 E623`. Key download failures stop setup independently of the package mirror.
    - Each source must provide signed metadata for the system codename and an amd64 package in `main` for the CPU level or its LTS fallback. The optimizer prefers upstream if TUNA's signed date or package version is behind. If upstream is unavailable, check the displayed signed date. The optimizer enforces repository expiry, a 30-day age limit and a check against previously verified releases.
    - If a package is only half-installed (e.g. `grub-pc` after a failed update), XanMod is not installed and the script shows how to fix it.
    - The managed files are `/etc/apt/sources.list.d/xanmod-release.list` and `/usr/share/keyrings/xanmod-archive-keyring.gpg`. A failed install restores their previous contents. The installer leaves the current kernel available and prompts before rebooting.

4. Install Useful Packages:

    _`apt-transport-https`_ _`apt-utils`_ _`autoconf`_ _`automake`_ _`bash-completion`_ _`bc`_ _`bind9-dnsutils`_ _`binutils`_ _`binutils-common`_ _`binutils-x86-64-linux-gnu`_ _`btop`_ _`build-essential`_ _`busybox`_ _`ca-certificates`_ _`certbot`_ _`cron`_ _`curl`_ _`dialog`_ _`epel-release`_ _`file`_ _`gnupg2`_ _`git`_ _`haveged`_ _`htop`_ _`iperf3`_ _`jq`_ _`keyring`_ _`libsodium-dev`_ _`libssl-dev`_ _`libsqlite3-dev`_ _`libtool`_ _`locales`_ _`lsof`_ _`lsb-release`_ _`make`_ _`mtr-tiny`_ _`nano`_ _`ncdu`_ _`net-tools`_ _`nload`_ _`pkg-config`_ _`preload`_ _`python3`_ _`python3-pip`_ _`qrencode`_ _`rsync`_ _`socat`_ _`screen`_ _`software-properties-common`_ _`strace`_ _`tcpdump`_ _`tmux`_ _`traceroute`_ _`tree`_ _`ufw`_ _`unzip`_ _`vim`_ _`vnstat`_ _`wget`_ _`wireguard-tools`_ _`xxd`_ _`zip`_

    *Packages that don't exist on your release (e.g. `software-properties-common` on Debian 13) are skipped instead of breaking the install.*


5. Enable Packages at Server Boot.


6. Create & Enable `SWAP` File:
    - Swap Path: `"/swapfile"`
    - Swap Size: `2Gb`
    - **Skipped if the server already has SWAP** (e.g. created by your VPS provider).


7. Optimize the SYSCTL ([code](scripts/optimizer.sh)) Configs:
    - Optimize File System Settings.
    - Optimize Network Core Settings.
    - Optimize `SWAP`.
    - Optimize `TCP` and `UDP` Settings.
    - Optimize `UNIX` Domain Sockets Settings.
    - Optimize `Virtual memory (VM)` Settings.
    - Optimize Network Configuration Settings.
    - Optimize the Kernel.
    - Activate `BBR` _(`BBRv3` with XanMod)_.

    *Settings are written to `/etc/sysctl.d/99-linux-optimizer.conf` (Debian 13 and Ubuntu 26.04 no longer have `/etc/sysctl.conf`). If `/etc/sysctl.conf` exists, it is backed up at `/etc/sysctl.conf.bak`.*

    
8. Optimize SSH ([code](scripts/optimizer.sh)):
    - Disable DNS lookups for connecting clients.
    - Enable and Configure TCP keep-alive messages.
    - Allow TCP forwarding.
    - Enable gateway ports, Tunneling and compression.
    - Enable X11 Forwarding.

    *Settings are written to `/etc/ssh/sshd_config.d/01-linux-optimizer.conf`. The config is checked with `sshd -t` before restarting SSH, and rolled back if invalid. Original file is backed up at `/etc/ssh/sshd_config.bak`.*
   

9. Optimize the System Limits ([code](scripts/optimizer.sh)):
    - Soft and Hard *ulimit* `-c -d -f -i -l -n -q -s -u -v -x` optimizations.
    - Open files limit (`1048576`) for systemd services too (xray, nginx, ...), not only login shells.
    
    
10. Optimize `UFW` and open Common Ports:
    - Open Ports `SSH` (all ports sshd really listens on), `80`, `443`.
    - With `IPv6`, `TCP` & `UDP`.
    - `firewalld` is removed, but only after `UFW` is installed.


11. Install `Fail2ban` for SSH brute-force protection _(Ubuntu & Debian)_:
    - 5 failed logins in 10 minutes = 1 hour ban.
    - Reads logins from the systemd journal, so it works on Debian 12/13 without `/var/log/auth.log`.


12. Install `Nginx` from the official [nginx.org repository](https://nginx.org/en/linux_packages.html) _(Ubuntu 22.04+ & Debian 11+)_:
    - Choose `mainline` (newest features, default) or `stable`.
    - Newer than the distro's nginx, and updated by `apt upgrade` from nginx.org.
    - Only the official nginx signing keys are trusted.
    - Already using the distro's nginx? `/etc/nginx` is backed up, and your `sites-enabled` sites and nginx user (`www-data`) are kept.
    - Installs the `certbot` nginx plugin, so you can get SSL with `certbot --nginx`.


13. Remove `Snapd` and all snap packages _(Only on Ubuntu)_:
    - **This permanently deletes the data of every snap** (e.g. LXD containers, Nextcloud). The script lists the snaps and asks first.
    - Snaps are removed first, then `snapd`, leftovers in `/snap`, `/var/snap`, `/var/lib/snapd`, `~/snap`.
    - `snapd` is pinned so it is never installed again.


14. Remove unneeded packages _(Only on Ubuntu)_:
    - `apport`, `whoopsie`, `popularity-contest`, `landscape-common`, `lxd-installer`, `modemmanager`, `pollinate`.


15. Install `Docker` with the ArvanCloud mirrors, all in one (first option of the Docker group):
    - Ubuntu & Debian: change APT to the ArvanCloud mirror, use the ArvanCloud Docker Hub mirror, then install Docker.
    - CentOS, AlmaLinux & Fedora: use the ArvanCloud Docker Hub mirror, then install Docker.
    - The mirrors are set before Docker is installed, so Docker starts with them. Running it again never removes a mirror.


16. Install `Docker` + `Docker Compose`:
    - From Docker's official repository (`docker-ce`, `buildx` & `compose` plugins). Only Docker's official signing key is trusted.
    - `download.docker.com` blocks Iranian servers, so the ArvanCloud copy is tried next. If neither works, the distro's `docker.io` package can be installed instead _(Ubuntu & Debian)_.
    - Ports published with `docker run -p` bypass `UFW`. Use `-p 127.0.0.1:PORT:PORT` for ports that should stay private.


17. Use the [ArvanCloud](https://www.arvancloud.ir) mirror for Docker Hub images (`https://docker.arvancloud.ir`):
    - Docker Hub blocks Iranian servers. With the mirror, `docker pull nginx` works as usual.
    - Added to `registry-mirrors` in `/etc/docker/daemon.json`. Your other settings are kept. Original file is backed up at `/etc/docker/daemon.json.bak`.
    - Docker is reloaded, not restarted, so running containers keep running.
    - **Run the option again to remove the mirror.**


18. Change the APT repositories to the [ArvanCloud mirror](https://www.arvancloud.ir/en/dev/linux-repository) _(Ubuntu & Debian)_:
    - Faster inside Iran, and works when the official mirrors are filtered.
    - Written to `/etc/apt/sources.list.d/ubuntu.sources` (or `debian.sources`), including security updates. Other repositories (Nginx, Docker, XanMod) are not touched.
    - Original sources are backed up at `/etc/apt/linux-optimizer-sources-backup`. If `apt update` fails on the mirror, they are restored automatically.
    - Ubuntu: `amd64` only (ArvanCloud has no `ubuntu-ports` for ARM).
    - **Run the option again to restore the original repositories.**


19. Show Server Status (`s` in the menu): OS, kernel, virtualization, RAM, SWAP, BBR, limits, UFW, Fail2ban, Nginx, Docker, mirrors.

    
**Reboot at the end is recommended.**


## Prerequisites

### Ensure that the `sudo` and `wget` packages are installed on your system:

- Ubuntu & Debian:
```
sudo apt update -q && sudo apt install -y sudo wget
```
- CentOS & Fedora:
```
sudo dnf up -y && sudo dnf install -y sudo wget
```


## Run
#### **Tested on:** Ubuntu 20.04 - 26.04, Debian 11 - 13, CentOS Stream 8+, AlmaLinux 8+, Fedora 37+

#### Root Access is Required. If the user is not root, first run:
```
sudo -i
```
#### Then:
```
wget -4 "https://raw.githubusercontent.com/amirmohamadamini/linux-optimizer/refs/heads/main/linux-optimizer.sh" -O linux-optimizer.sh && chmod +x linux-optimizer.sh && bash linux-optimizer.sh 
```



## Menu
### Ubuntu & Debian _(Debian has no `Cleanup` section)_:
```
Presets:
1  - Apply Everything + XanMod Kernel. (RECOMMENDED)
2  - Optimize the Network, SSH & System Limits only. (No updates or installs)
3  - Complete Update + Useful Packages + Make SWAP + Optimize Network, SSH & System Limits + UFW + Journal 100MB
4  - Complete Update + Make SWAP + Optimize Network, SSH & System Limits + UFW
5  - Complete Update + Make SWAP + Optimize Network, SSH & System Limits

System:
6  - Complete Update & Clean the OS.
7  - Change the APT repositories to the ArvanCloud mirror. (Run again to restore)
8  - Install Useful Packages.
9  - Make SWAP (2Gb). (Skipped if SWAP already exists)
10 - Optimize the System Limits.
11 - Install XanMod Kernel or change its repository.

Network:
12 - Optimize the Network settings. (sysctl, BBR)
13 - Install & Optimize UFW.

SSH:
14 - Optimize SSH + Install Fail2ban. (15 + 16)
15 - Optimize the SSH settings.
16 - Install Fail2ban (SSH brute-force protection).

Nginx:
17 - Install Nginx from the official nginx.org repository.

Docker:
18 - Install Docker with the ArvanCloud APT & Docker Hub mirrors. (7 + 19 + 20)
19 - Install Docker + Docker Compose.
20 - Use the ArvanCloud mirror for Docker Hub images. (Run again to remove)

Cleanup:
21 - Remove Snapd + ALL snap packages.
22 - Remove Unneeded Packages (apport, landscape, lxd-installer, modemmanager, ...).

s  - Show Server Status.
q  - Exit.
```

### CentOS, AlmaLinux & Fedora:
```
Presets:
1  - Apply Everything. (RECOMMENDED)
2  - Complete Update + Make SWAP + Optimize Network, SSH & System Limits + UFW
3  - Complete Update + Make SWAP + Optimize Network, SSH & System Limits
4  - Optimize the Network, SSH & System Limits only. (No updates or installs)

System:
5  - Complete Update & Clean the OS.
6  - Install Useful Packages.
7  - Make SWAP (2Gb).
8  - Optimize the System Limits.

Network:
9  - Optimize the Network settings. (sysctl, BBR)
10 - Install & Optimize UFW.

SSH:
11 - Optimize the SSH settings.

Docker:
12 - Install Docker with the ArvanCloud Docker Hub mirror. (13 + 14)
13 - Install Docker + Docker Compose.
14 - Use the ArvanCloud mirror for Docker Hub images. (Run again to remove)

q  - Exit.
```


## Tests
```
bash tests/shared.sh   # no root needed; needs gpg and sshd
bash tests/xanmod.sh   # Ubuntu or Debian, amd64
```


## Disclaimer
This script is provided as-is, without any warranty or guarantee. Use it at your own risk.


## License
This script is licensed under the MIT License.

