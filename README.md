# RHEL + Windows Server Infrastructure Lab

A small enterprise server environment built from virtual machines: a **RHEL** server providing DHCP, DNS (BIND), web (Apache), NFS and Samba, and a **Windows Server** domain controller providing Active Directory, DNS, Group Policy and access-controlled file shares. The two DNS servers are linked, so each side resolves the other's names, and clients use services from both.

Everything is deployed from scripts in this repo (Bash for RHEL, PowerShell for Windows), so the whole lab can be rebuilt from scratch.

## Architecture

```
                      Internal network "labnet" 192.168.50.0/24

   +------------------+      +------------------+      +---------------+      +---------------+
   |   DC01           |      |   rhel-srv01     |      |  win-client   |      |  rhel-client  |
   |   Windows Server |      |   RHEL           |      |  Windows      |      |  RHEL         |
   |   192.168.50.10  |      |   192.168.50.20  |      |  DHCP         |      |  DHCP         |
   |                  |      |                  |      |               |      |               |
   |  AD DS, DNS      |      |  DHCP, BIND      |      |  domain       |      |  NFS, SSH     |
   |  GPO, SMB shares |      |  Apache, NFS     |      |  member       |      |  client       |
   |  corp.lab        |      |  Samba, firewalld|      |               |      |               |
   |                  |      |  SELinux, SSH    |      |               |      |               |
   +------------------+      +------------------+      +---------------+      +---------------+
          ^   DNS: linux.lab -> RHEL  |  corp.lab -> DC   ^
          +---------------------------------------------+
```

| Machine | OS | IP | Role |
|---|---|---|---|
| DC01 | Windows Server 2022 | 192.168.50.10 (static) | AD DS, DNS for `corp.lab`, GPO, SMB shares |
| rhel-srv01 | RHEL 9 | 192.168.50.20 (static) | DHCP, DNS for `linux.lab`, Apache, NFS, Samba |
| win-client | Windows 10/11 | 192.168.50.100-150 (DHCP) | Domain member |
| rhel-client | RHEL 9 | 192.168.50.100-150 (DHCP) | NFS and SSH client |

## What it implements

**RHEL server**
- **DHCP:** `dhcpd` hands out leases from 192.168.50.100-150 with both DNS servers and search domains.
- **DNS:** BIND is authoritative for `linux.lab` (forward and reverse zones) and forwards `corp.lab` queries to the domain controller.
- **Web:** Apache virtual host `web.linux.lab` serving content from `/srv/web`, a non-default path, so the SELinux label has to be set correctly.
- **File sharing:** NFS export for Linux clients (`root_squash`) and a Samba share for Windows clients, limited to the `smbusers` group.
- **Hardening:** firewalld allows only the required services, SELinux stays in enforcing mode, and SSH is key-only with root login disabled.

**Windows Server**
- **Active Directory:** forest `corp.lab` with an OU for each of IT, HR and Sales, a global security group and a test user per department.
- **DNS:** AD-integrated DNS with a conditional forwarder for `linux.lab` to the RHEL server.
- **File shares:** one share per department; NTFS and share permissions allow only that department's group, with access-based enumeration on.
- **Group Policy:** blocks Control Panel for the Sales OU and locks every domain computer after 10 minutes idle.
- **Domain policy:** 10-character minimum, complexity on, 5-attempt lockout.

## Repository structure

```
rhel-windows-infra-lab/
├── README.md
├── rhel/
│   ├── deploy.sh             # installs packages, copies configs, applies SELinux and firewall, starts services
│   └── configs/
│       ├── dhcpd.conf
│       ├── named.conf
│       ├── linux.lab.zone
│       ├── 50.168.192.rev
│       ├── web.linux.lab.conf
│       ├── index.html
│       ├── exports
│       ├── smb.conf
│       └── 10-hardening.conf # SSH hardening, applied after key login works
├── windows/
│   ├── 01-network.ps1
│   ├── 02-promote-dc.ps1
│   ├── 03-dns-and-ad.ps1
│   ├── 04-shares.ps1
│   ├── 05-gpo.ps1
│   └── 06-join-client.ps1    # run on the Windows client
└── screenshots/
```

## Build steps

### 1. Virtual machines (VirtualBox or VMware)

- Create 4 VMs. Put all of them on one **Internal Network** called `labnet`. No other DHCP server may be on that network.
- `rhel-srv01` also gets a second adapter set to **NAT**, used only for package installs.
- Suggested RAM: DC01 2 GB, rhel-srv01 2 GB, win-client 4 GB, rhel-client 1.5 GB. Shut down the VMs you are not testing.
- RHEL 9 is free with the Red Hat Developer subscription. Windows Server and Windows client use the Microsoft evaluation ISOs.

### 2. RHEL server

Set the hostname and the static IP on the internal NIC (find its connection name with `nmcli con show`):

```bash
sudo hostnamectl set-hostname rhel-srv01.linux.lab
sudo nmcli con mod "<internal-connection>" ipv4.method manual ipv4.addresses 192.168.50.20/24
sudo nmcli con up "<internal-connection>"
```

Deploy the services and set the two passwords:

```bash
cd rhel
sudo ./deploy.sh
sudo passwd sysadmin
sudo smbpasswd -a labuser
```

### 3. Windows Server (DC01)

Run the scripts in order from an elevated PowerShell. `01` and `02` restart the machine; run the next script after it comes back.

```
01-network.ps1  ->  02-promote-dc.ps1  ->  03-dns-and-ad.ps1  ->  04-shares.ps1  ->  05-gpo.ps1
```

### 4. Clients

- **win-client:** set the adapter to DHCP and run `windows/06-join-client.ps1`.
- **rhel-client:** set the connection to DHCP. Mount NFS with:
  ```bash
  sudo dnf install -y nfs-utils
  sudo mkdir -p /mnt/shared
  sudo mount -t nfs rhel-srv01.linux.lab:/srv/nfs/shared /mnt/shared
  ```

### 5. SSH key-only login

On `rhel-client`:

```bash
ssh-keygen -t ed25519
ssh-copy-id sysadmin@rhel-srv01.linux.lab
ssh sysadmin@rhel-srv01.linux.lab        # confirm key login works first
```

Then on `rhel-srv01`, with the key session still open as a safety net:

```bash
sudo cp rhel/configs/10-hardening.conf /etc/ssh/sshd_config.d/10-hardening.conf
sudo sshd -t && sudo systemctl reload sshd
```

## Test plan

| # | Test | Expected result |
|---|---|---|
| 1 | `ipconfig /all` on win-client | Lease in 192.168.50.100-150, DHCP server 192.168.50.20 |
| 2 | `nslookup web.linux.lab` on win-client | 192.168.50.20 (DC forwards to RHEL) |
| 3 | `dig @192.168.50.20 dc01.corp.lab` on rhel-srv01 | DC's IP (BIND forwards to DC) |
| 4 | `dig -x 192.168.50.20 @192.168.50.20` | `rhel-srv01.linux.lab.` |
| 5 | Open `http://web.linux.lab` from win-client | Page loads |
| 6 | Skip the `restorecon` step on `/srv/web` | 403 Forbidden, `ausearch -m avc` shows the denial; fixed by `restorecon` |
| 7 | Create a file in `/mnt/shared` on rhel-client | File appears in `/srv/nfs/shared` on the server |
| 8 | Open `\\rhel-srv01.linux.lab\Share` from win-client as `labuser` | Can read and write |
| 9 | `systeminfo \| findstr Domain` on win-client | `corp.lab` |
| 10 | Log in as `hr.user1`, open `\\DC01\HR` and `\\DC01\IT` | HR opens, IT shows access denied |
| 11 | Log in as `sales.user1`, open Control Panel; run `gpresult /r` | Blocked; both GPOs listed as applied |
| 12 | Set a weak password, then fail login 5 times | Weak password rejected; account locks out |
| 13 | SSH as `sysadmin` with key; try password login and `root` | Key works; password and root refused |
| 14 | `getenforce` and `firewall-cmd --list-services` on rhel-srv01 | `Enforcing`; only the services listed in `deploy.sh` |

## Key takeaways

- **DNS integration:** two DNS servers can serve different zones and still act as one. A conditional forwarder on each side (BIND to the DC, DC to BIND) lets any client resolve both `corp.lab` and `linux.lab` names.
- **SELinux is separate from file permissions:** Apache can have correct Unix permissions on `/srv/web` and still return 403, because the files need the `httpd_sys_content_t` label. `semanage fcontext` plus `restorecon` makes the label permanent.
- **Firewall as an allow-list:** each service is opened by name with firewalld and nothing else is reachable.
- **NFS vs Samba:** NFS suits Linux clients and trusts the client's user IDs (hence `root_squash`); Samba authenticates users by name and suits Windows clients.
- **Group-based permissions in AD:** users go into a department group and the share permissions reference the group, so adding or removing access means changing group membership, not folder permissions.
- **GPO scope:** user policies only apply to users stored in the linked OU, while computer policies need to link where the computer objects are. New domain-joined computers land in the default Computers container, so the computer policy is linked at the domain root.
- **Safe SSH hardening:** key login is tested before password login is disabled, to avoid locking yourself out.
- **Next steps:** join the RHEL client to AD with `realmd` and `sssd`, and automate the RHEL deployment with Ansible.

## Tools

RHEL 9, Windows Server 2022, VirtualBox / VMware, BIND, ISC DHCP, Apache httpd, NFS, Samba, firewalld, SELinux, OpenSSH, Active Directory, PowerShell, Bash.
