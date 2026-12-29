#!/bin/bash
## Checks for the code shared by all distributions. No root or network needed.
## Every system path is moved into a temporary directory and system commands are stubs.
# shellcheck disable=SC2034,SC2329
set -e
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export GNUPGHOME="$root/gnupg" TERM=dumb
mkdir -m 700 "$GNUPGHOME"
mkdir -p "$root"/etc/{ssh/sshd_config.d,sysctl.d,modules-load.d,default,yum.repos.d,pki/rpm-gpg,docker} "$root/run"
printf 'ID=almalinux\nVERSION_ID=9.6\nVERSION_CODENAME=\n' > "$root/etc/os-release"
script_dir=$(dirname "$0")
# shellcheck disable=SC1090
source <(sed -e '/^check_if_running_as_root$/d; /^main$/d' -e "s@/etc/@$root/etc/@g" \
    -e "s@/swapfile@$root/swapfile@g" "$script_dir/../scripts/optimizer.sh")
fail() { echo "FAIL: $*" >&2; exit 1; }
green_msg() { echo "$1"; }
yellow_msg() { echo "$1"; }
red_msg() { echo "$1"; }
sleep() { :; }
systemctl() { :; }
modprobe() { :; }
sysctl() { :; }
is_container() { return 1; }

## Only the pinned key may come out of a downloaded key file.
key() { gpg -q --batch --pinentry-mode loopback --passphrase '' --quick-gen-key "$1" rsa2048 sign 0 2>/dev/null; }
fpr() { gpg --with-colons --list-keys "$1" | awk -F: '$1 == "fpr" {print $10; exit}'; }
key official; key attacker
official=$(fpr official)
gpg --export > "$root/both"
gpg --export attacker > "$root/bad"
for out in key.gpg key.asc; do
    pinned_key "$root/both" "$root/$out" "$official" || fail "pinned key $out"
    [ "$(gpg --with-colons --show-keys "$root/$out" | grep -c '^pub')" = 1 ] || fail "extra key $out"
done
grep -q 'BEGIN PGP PUBLIC KEY BLOCK' "$root/key.asc" || fail armor
if pinned_key "$root/bad" "$root/none" "$official"; then fail 'wrong key accepted'; fi
[ ! -e "$root/none" ] || fail 'wrong key written'
echo '<html></html>' > "$root/html"
if pinned_key "$root/html" "$root/none" "$official"; then fail 'web page accepted as key'; fi

## The DNF repository file always checks signatures against the pinned key.
(
    command() { [ "$2" != docker ] && builtin command "$@"; }
    pinned_key() { echo key > "$2"; }
    curl() { while [ "$1" != -o ]; do shift; done; echo x > "$2"; }
    pkg_install() { :; }
    docker() { :; }
    install_docker > /dev/null
)
repo="$root/etc/yum.repos.d/docker-ce.repo"
grep -Fxq 'gpgcheck=1' "$repo" || fail gpgcheck
# shellcheck disable=SC2016
grep -Fxq 'baseurl=https://download.docker.com/linux/centos/$releasever/$basearch/stable' "$repo" || fail baseurl
grep -Fxq "gpgkey=file://$root/etc/pki/rpm-gpg/RPM-GPG-KEY-docker-ce.asc" "$repo" || fail gpgkey

## SSH: settings must work with a Match block at the end, on a second run too.
sshd_bin=$(PATH="$PATH:/usr/sbin:/sbin" command -v sshd)
ssh-keygen -q -t ed25519 -N '' -f "$root/hostkey"
sshd() { "$sshd_bin" "$@" -f "$SSH_PATH" -h "$root/hostkey"; }
## Debian and Ubuntu only create this directory when the service starts.
[ "$(id -u)" != 0 ] || mkdir -p /run/sshd
printf 'Port 2222\nMatch User backup\n    AllowTcpForwarding no\n' > "$SSH_PATH"
update_sshd_conf > /dev/null || fail 'Match block'
update_sshd_conf > /dev/null || fail 'second SSH run'
[ "$(grep -c '^TCPKeepAlive yes' "$SSH_PATH")" = 1 ] || fail 'duplicate SSH settings'
sshd -T -C user=root,host=h,addr=1.2.3.4 | grep -Fxiq 'gatewayports yes' || fail 'SSH settings not active'
sshd -T -C user=backup,host=h,addr=1.2.3.4 | grep -Fxiq 'allowtcpforwarding no' || fail 'Match rule lost'

## A failed check restores the config from just before this run, not the first backup.
printf 'Port 2222\nPasswordAuthentication no\nBrokenOption yes\n' > "$SSH_PATH"
cp "$SSH_PATH" "$root/before"
if update_sshd_conf > /dev/null 2>&1; then fail 'broken config accepted'; fi
cmp "$root/before" "$SSH_PATH" || fail 'SSH rollback'
printf 'Include %s/etc/ssh/sshd_config.d/*.conf\nBrokenOption yes\n' "$root" > "$SSH_PATH"
echo '# old drop-in' > "$SSH_DROPIN"
if update_sshd_conf > /dev/null 2>&1; then fail 'broken config accepted'; fi
[ "$(cat "$SSH_DROPIN")" = '# old drop-in' ] || fail 'drop-in rollback'

## Every SSH port is opened, including one set in a drop-in.
rm "$SSH_DROPIN"
printf 'Port 22\nPort 2200\n' > "$SSH_PATH"
echo 'Port 2222' > "$root/etc/ssh/sshd_config.d/10-port.conf"
(sshd() { return 1; }; find_ssh_port > /dev/null; [ "$SSH_PORT" = '22 2200 2222' ]) || fail 'SSH ports'
(sshd() { echo 'Port 2345'; }; find_ssh_port > /dev/null; [[ " $SSH_PORT " == *' 2345 '* ]]) || fail 'port from sshd -T'

## firewalld stays when UFW can't be installed.
: > "$root/log"
dnf() { echo "dnf $*" >> "$root/log"; }
ufw() { echo "ufw $*" >> "$root/log"; }
if (is_installed() { [ "$1" = firewalld ]; }; ufw_optimizations > /dev/null); then fail 'UFW missing'; fi
if grep -q 'remove firewalld' "$root/log"; then fail 'firewalld removed first'; fi
: > "$root/etc/default/ufw"
(is_installed() { :; }; SSH_PORT='22 2222' ufw_optimizations > /dev/null) || fail UFW
grep -q 'ufw allow 22/tcp' "$root/log" && grep -q 'ufw allow 2222/tcp' "$root/log" || fail 'UFW ports'

## A second run keeps the first backup, cleans old bad values and adds swap once.
printf 'net.ipv4.tcp_mem = 65536 1048576 33554432\nvm.overcommit_memory = 2\nkernel.sysrq = 0\n' > "$SYS_PATH"
cp "$SYS_PATH" "$root/before"
sysctl_optimizations > /dev/null; sysctl_optimizations > /dev/null
cmp "$root/before" "$SYS_PATH.bak" || fail 'sysctl backup'
[ "$(cat "$SYS_PATH")" = 'kernel.sysrq = 0' ] || fail 'old sysctl values'
if grep -Eq '^(net.ipv4.(tcp|udp)_mem|vm.overcommit_memory = 2)' "$SYSCTL_DROPIN"; then fail 'memory limits'; fi
: > "$root/etc/fstab"
(
    swapon() { :; }
    mkswap() { :; }; fallocate() { :; }; chattr() { :; }
    df() { printf 'h\nd 1 1 99999 1 /\n'; }
    swap_maker > /dev/null; swap_maker > /dev/null
)
[ "$(wc -l < "$root/etc/fstab")" = 1 ] || fail 'swap in fstab'

## The menu ends with its input, and DNF numbers reach the right option.
for fn in done_msg sysctl_optimizations install_docker remove_snapd; do eval "$fn() { echo ran-$fn; }"; done
[ "$(main <<< 9 | grep -c '^ran-sysctl_optimizations$')" = 1 ] || fail 'DNF option 9'
[ "$(main <<< 13 | grep -c '^ran-install_docker$')" = 1 ] || fail 'DNF option 13'
[ "$(main <<< $'21\ns\n08' | grep -c 'Wrong input')" = 3 ] || fail 'DNF wrong input'

## Removing snaps needs a yes.
family=apt ID=ubuntu
snap() { :; }
[ "$(main <<< $'21\nn' | grep -c '^ran-remove_snapd$')" = 0 ] || fail 'snap without yes'
[ "$(main <<< $'21\ny' | grep -c '^ran-remove_snapd$')" = 1 ] || fail 'snap with yes'
echo 'Shared checks passed.'
