#!/bin/bash

set -ouex pipefail

# Copy the contents of system_files/ of the git repo to /
cp -avf "/ctx/system_files"/. /

### Install packages

# Packages can be installed from any enabled yum repo on the image.
# RPMfusion repos are available by default in ublue main images
# List of rpmfusion packages can be found here:
# https://mirrors.rpmfusion.org/mirrorlist?path=free/fedora/updates/43/x86_64/repoview/index.html&protocol=https&redirect=1

# this installs a package from fedora repos
dnf5 install -y tmux
# Firmware of the MediaTek MT7925 for Bluetooth and WLAN. ucore-minimal on Fedora 45 lacks it, and btusb
# then resets the device several times a second, see docs/adr/0072-firmware-fuer-das-funkmodul-ins-image.adoc
dnf5 install -y mt7xxx-firmware
# WLAN for the uplink over Freifunk, see docs/adr/0080-ueber-freifunk-ins-internet.adoc. ucore-minimal ships
# NetworkManager without its Wi-Fi plugin and without wpa_supplicant, which also handles OWE
dnf5 install -y NetworkManager-wifi wpa_supplicant
# NetworkManager ignores profiles that others can read, and git only knows 644
chmod 600 /usr/lib/NetworkManager/system-connections/freifunk-kreisgt.nmconnection

# Use a COPR Example:
#
# dnf5 -y copr enable ublue-os/staging
# dnf5 -y install package
# Disable COPRs so they don't end up enabled on the final image:
# dnf5 -y copr disable ublue-os/staging

#### Example for enabling a System Unit File

systemctl enable podman.socket

### Zammad test environment, see docs/adr/0043-eine-testumgebung-auf-manuel-betreiben.adoc
# The compose file comes from the submodule quellen/zammad-docker-compose, the overrides from testumgebung/
install -d /usr/share/manuel/zammad-docker-compose /usr/share/manuel/testumgebung
cp -a /ctx/zammad-docker-compose/docker-compose.yml /ctx/zammad-docker-compose/scenarios /ctx/zammad-docker-compose/LICENSE \
    /usr/share/manuel/zammad-docker-compose/
cp -a /ctx/testumgebung/. /usr/share/manuel/testumgebung/
# Setup for Zammad as in zammad/compose.yml, with the paths relative to /usr/share/manuel
install -d /usr/share/manuel/zammad /usr/share/manuel/katalog
cp -a /ctx/zammad/. /usr/share/manuel/zammad/
cp -a /ctx/katalog/kategorien.tsv /usr/share/manuel/katalog/
install -D -m 644 /ctx/eval/categorizer/abc.tsv /usr/share/manuel/eval/categorizer/abc.tsv
# Check of the device type with d3:9b, with the same paths as in the repository
install -d /usr/share/manuel/category_check /usr/share/manuel/quellen/anstiftung /usr/share/manuel/eval/decision
cp -a /ctx/category_check/. /usr/share/manuel/category_check/
cp -a /ctx/katalog/entries.py /usr/share/manuel/katalog/
cp -a /ctx/quellen/anstiftung/kategorien.csv /usr/share/manuel/quellen/anstiftung/
cp -a /ctx/eval/decision/decision.py /ctx/eval/decision/real2.py /ctx/eval/decision/follow_up.py /usr/share/manuel/eval/decision/
test -s /usr/share/manuel/zammad-docker-compose/docker-compose.yml

# Tailscale is part of uCore. It connects the mini PC until NetBird runs, see docs/adr/0042-tailscale-als-uebergang-bis-netbird-nutzen.adoc
systemctl enable tailscaled.service

# Containers with a restart policy come back after a reboot
systemctl enable podman-restart.service

# Logs load, memory, GPU, temperatures and power once a minute to /var/log/manuel
systemctl enable manuel-metrics.timer

# Tells the admins about firmware updates, a staged image and failures, see docs/adr/0044-admins-ueber-wartung-informieren.adoc
systemctl enable manuel-status.timer

### Trust our own signing key for updates of this image
# The key is copied to /etc/pki/containers/makerspace-gt.pub by the Containerfile
jq '.transports.docker["ghcr.io/makerspace-gt/manuel"] = [{
      "type": "sigstoreSigned",
      "keyPath": "/etc/pki/containers/makerspace-gt.pub",
      "signedIdentity": {"type": "matchRepository"}
    }]' /etc/containers/policy.json > /tmp/policy.json
install -Dpm 0644 /tmp/policy.json /etc/containers/policy.json

### SSH keys of the admins, fetched from GitHub at build time
# The list of users is in build_files/github-users
# sshd reads this file via /etc/ssh/sshd_config.d/10-manuel-authorized-keys.conf
keys=/usr/share/manuel/authorized_keys/core
install -d -m 0755 "$(dirname "$keys")"
: > "$keys"
while read -r user _; do
    [[ -z "$user" || "$user" == \#* ]] && continue
    curl -fsSL --retry 3 "https://github.com/${user}.keys" | sed "s|\$| ${user}@github|" >> "$keys"
done < /ctx/github-users
chmod 0644 "$keys"
# Refuse to build an image nobody can log into
test -s "$keys"
