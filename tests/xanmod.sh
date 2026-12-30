#!/bin/bash
## Run on amd64 Debian/Ubuntu with apt, gpg and gpgv. No root or network needed.
set -e
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
export GNUPGHOME="$root/signing" TERM=dumb
mkdir -m 700 "$GNUPGHOME"
mkdir -p "$root"/{etc/apt/sources.list.d,usr/share/keyrings,var/lib/apt/lists,empty}
touch "$root/status"
## Disable system update hooks and caches, even if the caller runs as root.
cat > "$root/apt.conf" <<EOF
Dir::Etc::parts "$root/empty";
Dir::Etc::main "/dev/null";
Dir::State::status "$root/status";
Dir::Cache "$root";
APT::Sandbox::User "$(id -un)";
EOF
export APT_CONFIG="$root/apt.conf"
script_dir=$(dirname "$0")
# shellcheck disable=SC1090,SC2016
source <(sed -e '/^check_if_running_as_root$/d; /^main$/d' \
    -e "s@/etc/apt/@$root/etc/apt/@g; s@/usr/share/keyrings@$root/usr/share/keyrings@g; s@/var/lib/@$root/var/lib/@g" \
    -e 's/\[ -t 0 \]/[ "$interactive" = yes ]/g' "$script_dir/../scripts/optimizer.sh")
export ID=ubuntu VERSION_ID=24.04 VERSION_CODENAME=noble
green_msg() { echo "$1"; }
yellow_msg() { echo "$1"; }
red_msg() { echo "$1"; }
unset XANMOD_MIRROR
arch=x86_64 kernel=stock
export interactive=no
sleep() { :; }
is_container() { return 1; }
uname() {
    if [ "$1" = -m ]; then echo "$arch"; else echo "$kernel"; fi
}
## Make CPU detection deterministic, including v4 -> v3.
awk() {
    if [ "$1" = -f ]; then echo "${level:-4}"; else command awk "$@"; fi
}
curl() {
    echo "$*" >> "$root/log"
    case "${!#}" in
        https://dl.xanmod.org/archive.key|https://gitlab.com/afrd.gpg) echo 'HTTP 403' >&2; return 22 ;;
        https://keyserver.ubuntu.com/*"$XANMOD_FPR") ;;
        *) return 1 ;;
    esac
    # shellcheck disable=SC2154
    cp "$root/key" "$tmp/download"
}
apt_get() {
    echo "$*" >> "$root/log"
    if [ "${!#}" = update ]; then
        [[ "$*" == *Dir::Etc::sourceparts=-* ]] || return 1
        # shellcheck disable=SC2154
        sed -i "s@$XANMOD_OFFICIAL@file:$root/official@g; s@$XANMOD_TUNA@file:$root/tuna@g" "$dir/repo.list"
        command apt-get -qq "$@" || return 1
    else
        [[ "$*" == *'--no-remove install linux-xanmod-'* ]] || return 1
        [ "${interrupt:-0}" = 0 ]
    fi
}

gpg --batch --pinentry-mode loopback --passphrase '' --quick-gen-key fixture rsa2048 sign 0
XANMOD_FPR=$(gpg --with-colons --list-keys | awk -F: '$1=="fpr" {print $10; exit}')
gpg --export "$XANMOD_FPR" > "$root/key"

today=$(date -Ru)
repo() {
    local dir="$root/$1/dists/noble" index=main/binary-amd64/Packages
    mkdir -p "$dir/main/binary-amd64"
    cat > "$dir/$index" <<EOF
Package: ${3:-linux-xanmod-x64v3}
Version: $2
Architecture: amd64
Filename: pool/test.deb
Size: 1
SHA256: $(printf x | sha256sum | cut -d' ' -f1)
Description: fixture

EOF
    {
        echo "Codename: ${5:-noble}"
        echo "Date: $(date -Ru -d "${4:-$today}")"
        echo 'Architectures: amd64'
        echo 'Components: main'
        echo 'SHA256:'
        echo " $(sha256sum "$dir/$index" | cut -d' ' -f1) $(stat -c %s "$dir/$index") $index"
    } | gpg --batch --yes --clearsign -o "$dir/InRelease"
}

fail() { echo "FAIL: $*" >&2; exit 1; }
expect_failure() {
    if install_xanmod menu; then fail "unexpected success ($*)"; fi
}

for arch in aarch64 arm64 armv7l; do
    install_xanmod
done
[ ! -e "$root/log" ] && [ ! -e "$XANMOD_LIST" ] || fail architecture
arch=x86_64
## The sourced installer calls these functions.
# shellcheck disable=SC2329
(is_container() { return 0; }; install_xanmod)
# shellcheck disable=SC2329
(mokutil() { echo 'SecureBoot enabled'; }; install_xanmod)
VERSION_ID=22.04 install_xanmod
[ ! -e "$root/log" ] || fail guards
XANMOD_MIRROR=unknown expect_failure allowlist
## Half-installed packages stop the kernel install before any download or repository change.
dpkg-query() { printf '%s\n' 'installed bash' 'config-files old' "${grub:-installed} grub-pc"; }
for grub in half-installed unpacked half-configured; do
    expect_failure "$grub" > "$root/out"
    grep -Fq 'dpkg --configure grub-pc' "$root/out" || fail 'GRUB help'
done
[ ! -e "$root/log" ] && [ ! -e "$XANMOD_LIST" ] || fail 'half-installed packages'
grub=installed
repo official 2
repo tuna 2
XANMOD_FPR=0000000000000000000000000000000000000000 expect_failure fingerprint
[ ! -e "$XANMOD_KEY" ] || fail fingerprint
install_xanmod
grep -Fq "$XANMOD_OFFICIAL noble main" "$XANMOD_LIST" || fail default
grep -q 'keyserver.ubuntu.com' "$root/log" || fail keyserver
grep -q 'install linux-xanmod-x64v3=2' "$root/log" || fail selection
kernel=xanmod
: > "$root/log"
install_xanmod
[ ! -s "$root/log" ] || fail repeat

## Option 1 asks for the repository before the long update, and again after a typo.
kernel=stock
(complete_update() { touch "$root/updated"; }
 read() { [ ! -e "$root/updated" ] || touch "$root/late"; builtin read "$@"; }
 ask_remove_snap() { :; }; ask_reboot() { :; }; done_msg() { :; }; show_menu() { :; }; disable_terminal_ads() { :; }
 installations() { exit 0; }
 interactive=yes main <<< $'1\nTUNA\ntuna\nq')
[ -e "$root/updated" ] && [ ! -e "$root/late" ] || fail 'question after the update'
grep -Fq "$XANMOD_TUNA noble main" "$XANMOD_LIST" || fail 'option 1 choice'
XANMOD_MIRROR=official install_xanmod
kernel=xanmod
: > "$root/log"

## Menu 11, including the repository-only prompt.
show_menu() { :; }
done_msg() { :; }
(interactive=yes main <<< $'11\ny\ntuna\nq')
grep -Fq "$XANMOD_TUNA noble main" "$XANMOD_LIST" || fail menu
! grep -Eq 'install |https://dl.xanmod.org' "$root/log" || fail reuse
mv "$root/official" "$root/blocked"
XANMOD_MIRROR=tuna install_xanmod
XANMOD_MIRROR=official expect_failure blocked
repo tuna 1 '' '1 day ago'
XANMOD_MIRROR=tuna expect_failure rollback
repo tuna 1 '' '40 days ago'
XANMOD_MIRROR=tuna expect_failure expiry
repo tuna 2
sed -i 's/^Codename: noble/Codename: tampered/' "$root/tuna/dists/noble/InRelease"
XANMOD_MIRROR=tuna expect_failure signature
repo tuna 2 '' "$today" trixie
XANMOD_MIRROR=tuna expect_failure codename
repo tuna 2
echo corrupt >> "$root/tuna/dists/noble/main/binary-amd64/Packages"
XANMOD_MIRROR=tuna expect_failure index
repo tuna 2 unrelated
XANMOD_MIRROR=tuna expect_failure candidate
VERSION_CODENAME=missing XANMOD_MIRROR=tuna expect_failure suite
grep -Fq "$XANMOD_TUNA noble main" "$XANMOD_LIST" || fail preservation

mv "$root/blocked" "$root/official"
repo tuna 2 '' '1 hour ago'
repo official 2
XANMOD_MIRROR=tuna install_xanmod
grep -Fq "$XANMOD_OFFICIAL noble main" "$XANMOD_LIST" || fail date
repo tuna 1
repo official 2
XANMOD_MIRROR=tuna install_xanmod
grep -Fq "$XANMOD_OFFICIAL noble main" "$XANMOD_LIST" || fail stale
repo tuna 2
XANMOD_MIRROR=tuna install_xanmod
XANMOD_MIRROR=official install_xanmod
grep -Fq "$XANMOD_OFFICIAL noble main" "$XANMOD_LIST" || fail switch
kernel=stock
: > "$root/log"
install_xanmod
grep -Fq "$XANMOD_OFFICIAL noble main" "$XANMOD_LIST" || fail unattended
repo tuna 3 linux-xanmod-lts-x64v3
repo official 3 linux-xanmod-lts-x64v3
echo 'deb http://deb.xanmod.org releases main' > "$XANMOD_LIST"
echo 'deb https://example.org noble main' >> "$XANMOD_LIST"
fix_old_xanmod_repo
grep -q 'example.org' "$XANMOD_LIST" || fail unrelated
[ "$(grep -c 'signed-by=' "$XANMOD_LIST")" = 1 ] || fail duplicates
cp "$XANMOD_LIST" "$root/before"
echo broken > "$XANMOD_KEY"
chmod 600 "$XANMOD_KEY"
interrupt=1 XANMOD_MIRROR=tuna expect_failure interrupted
cmp "$root/before" "$XANMOD_LIST"
grep -Fxq broken "$XANMOD_KEY" || fail restore
[ "$(stat -c %a "$XANMOD_KEY")" = 600 ] || fail permissions
XANMOD_MIRROR=tuna install_xanmod
install_xanmod
grep -Fq "$XANMOD_TUNA noble main" "$XANMOD_LIST" || fail persisted
grep -q 'install linux-xanmod-lts-x64v3=3' "$root/log" || fail fallback
## Option 1 should continue after a skip. Stub every unrelated system operation.
for fn in ask_remove_snap complete_update disable_terminal_ads installations enable_packages \
        swap_maker sysctl_optimizations update_sshd_conf limits_optimizations find_ssh_port ask_reboot; do
    eval "$fn() { :; }"
done
ufw_optimizations() { touch "$root/continued"; }
: > "$root/log"
(arch=arm64 main <<< $'1\nq')
[ -f "$root/continued" ] && [ ! -s "$root/log" ] || fail continuation
[ "$(stat -c %a "$XANMOD_KEY")" = 644 ] && [ "$(stat -c %a "$XANMOD_LIST")" = 644 ] || fail readable
echo 'XanMod checks passed.'
