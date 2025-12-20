#!/bin/bash

set -ouex pipefail

mkdir -p /usr/libexec/
cat << 'EOF' > /usr/libexec/install-ace.sh
#!/bin/bash
set -euxo pipefail
echo "Importing OCI image into local container storage..."
skopeo copy \
    --preserve-digests \
    "oci:/etc/ace-os:stable" \
    "containers-storage:ghcr.io/zerixal/ace-os:main"
echo "Installing Ace Arch please wait..."
/usr/bin/bootc switch --transport containers-storage "ghcr.io/zerixal/ace-os:main"
echo "Cleaning up local image..."
podman image rm "ghcr.io/zerixal/ace-os:main"
echo "Rebooting"
reboot
EOF
chmod +x /usr/libexec/install-ace.sh

cat << 'EOF' > /etc/systemd/system/install-ace.service
[Unit]
Description=Ace installer
Requires=local-fs.target
RequiresMountsFor=/etc/ace-os
Before=getty@tty1.service
After=local-fs.target sysinit.target

[Service]
Type=oneshot
ExecStart=/usr/libexec/install-ace.sh
StandardOutput=journal+console
StandardError=journal+console
TTYPath=/dev/console
TTYReset=yes
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF

cat << 'EOF' > /usr/lib/systemd/system-preset/02-install-ace.preset
enable install-ace.service
EOF

if ! rpm -q dnf5 >/dev/null; then
    rpm-ostree install dnf5 dnf5-plugins
fi

rm -f /root && mkdir -p /root
dnf5 -y install @core @container-management @hardware-support @base-graphical
systemctl enable install-ace.service
systemctl mask systemd-remount-fs
systemctl set-default graphical.target

sed -i -e 's/^SELINUX=.*/SELINUX=disabled/' /etc/selinux/config
sed -i -e 's|^PRETTY_NAME=.*|PRETTY_NAME="Ace Arch Installer"|' /usr/lib/os-release
