#!/usr/bin/env bash
# Deploys all lab services on the RHEL server.
# Prerequisite: static IP 192.168.50.20 already set on the internal NIC (see README).
# Run from the rhel/ directory:  sudo ./deploy.sh
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Run as root (sudo ./deploy.sh)"; exit 1; }
cd "$(dirname "$0")"

echo "[1/7] Installing packages"
dnf install -y dhcp-server bind bind-utils httpd nfs-utils samba policycoreutils-python-utils

echo "[2/7] Creating users, groups and directories"
mkdir -p /srv/web /srv/nfs/shared /srv/samba/share
groupadd -f smbusers
id labuser  &>/dev/null || useradd -M -s /sbin/nologin -G smbusers labuser
id sysadmin &>/dev/null || useradd -m -G wheel sysadmin
chmod 1777 /srv/nfs/shared
chgrp smbusers /srv/samba/share
chmod 2770 /srv/samba/share

echo "[3/7] Installing config files"
install -m 644 configs/dhcpd.conf          /etc/dhcp/dhcpd.conf
install -m 640 -o root -g named configs/named.conf       /etc/named.conf
install -m 640 -o root -g named configs/linux.lab.zone   /var/named/linux.lab.zone
install -m 640 -o root -g named configs/50.168.192.rev   /var/named/50.168.192.rev
install -m 644 configs/web.linux.lab.conf  /etc/httpd/conf.d/web.linux.lab.conf
install -m 644 configs/index.html          /srv/web/index.html
install -m 644 configs/smb.conf            /etc/samba/smb.conf
install -m 644 configs/exports             /etc/exports

echo "[4/7] Validating configs"
named-checkconf /etc/named.conf
named-checkzone linux.lab /var/named/linux.lab.zone
named-checkzone 50.168.192.in-addr.arpa /var/named/50.168.192.rev
dhcpd -t -cf /etc/dhcp/dhcpd.conf
httpd -t
testparm -s /etc/samba/smb.conf > /dev/null

echo "[5/7] Applying SELinux contexts"
label() {  # label <type> <path-regex>
    semanage fcontext -a -t "$1" "$2" 2>/dev/null || semanage fcontext -m -t "$1" "$2"
}
label httpd_sys_content_t "/srv/web(/.*)?"
label samba_share_t       "/srv/samba/share(/.*)?"
restorecon -Rv /srv/web /srv/samba/share

echo "[6/7] Opening firewall services"
for svc in ssh dhcp dns http nfs mountd rpc-bind samba; do
    firewall-cmd --permanent --add-service="$svc"
done
firewall-cmd --reload

echo "[7/7] Enabling services"
exportfs -ra
systemctl enable --now named dhcpd httpd nfs-server smb

echo
echo "Done. Next, set passwords manually:"
echo "  sudo passwd sysadmin"
echo "  sudo smbpasswd -a labuser"
