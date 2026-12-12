# Add VM

![Overview](./assets/overview.png)


This repository rebuilds the Linux and login exercises using Vagrant. It starts from the minimal Debian 12 `debian/bookworm64` box and provisions it automatically; there is no interactive Debian installer. For example, `linux.sh` creates the static network configuration and systemd service that previously had to be configured by hand, while `login.sh` creates the users, permissions and SSH policy.

We chose the minimal base box approach because the subject does not require a specific disk layout, and a ready-made Debian box keeps the configuration simple. Vagrant creates the VM and runs the provisioning scripts without asking installation questions. If the VM is deleted, the same files can build it again.

## Install Vagrant

This configuration uses an x86-64 computer with hardware virtualization enabled. It assumes VirtualBox, Git, SSH and `ssh-keygen` are already available on the host. Internet access is needed to download the Debian box and packages. You do not need host `sudo` access to install Vagrant in your home directory.

Download Vagrant 2.4.9 directly from [HashiCorp](https://releases.hashicorp.com/vagrant/2.4.9/) and install it in your home directory:

```sh
mkdir -p ~/.local/bin
curl -fL https://releases.hashicorp.com/vagrant/2.4.9/vagrant_2.4.9_linux_amd64.zip -o /tmp/vagrant.zip
unzip -o /tmp/vagrant.zip -d ~/.local/bin
chmod +x ~/.local/bin/vagrant
export PATH="$HOME/.local/bin:$PATH"
```

These commands use `curl` and `unzip`, which must already be available. Add the `export PATH` line to your shell's configuration file (such as `~/.bashrc` or `~/.zshrc`) to make it permanent. Check that Vagrant and the already-installed tools are available:

```sh
vagrant --version
VBoxManage --version
ssh -V
```

## Cpu of computer

- To check the cpu type on our computer we run 
```
uname -m
```

## Build the VM

- An x86-64 host with Vagrant, VirtualBox, and `ssh-keygen` installed; hardware virtualization must be available.
- Internet access for the Debian box and packages. The host-only network `192.168.56.0/24` and VM name `ahmed` must be available.
- Clone this repository and run from its directory:

```sh
vagrant up
```

Vagrant uses VirtualBox and the pinned `debian/bookworm64` box version `12.20250126.1`. It creates `~/.ssh/ssh_key_vm` and its public key without a passphrase if they do not exist, then installs that public key for `admin1`, `dev1`, and `deploy1`. An incomplete existing key pair must be repaired before starting. Keep the private key safe. `vagrant ssh` accesses the machine as the Vagrant user; `vagrant ssh -c 'sudo -i'` opens a root shell. The private-network address is `192.168.56.20`.

The lab accounts `root`, `ahmed`, `admin1`, `dev1`, and `deploy1` have the password `123` for local use; SSH password and keyboard-interactive logins are disabled. These credentials and the shared SSH key are for a disposable lab, not production.

## Disk layout

In the previous Linux project, we used LVM with separate logical volumes: 5 GB for `/` (root), 2 GB for `/var`, 2 GB for `/home`, and 1 GB for swap. We also kept 10 GB free for dynamic allocation later.

The minimal box decides the system disk and partitions for us, so this project does not recreate that LVM layout. To see the current layout, run:

```sh
vagrant ssh -c 'lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS'
```

On this machine, the result is:

```text
NAME    SIZE TYPE FSTYPE MOUNTPOINTS
sda     100G disk
└─sda1  100G part ext4   /
```

`sda` is the 100 GB virtual disk, and `sda1` is its ext4 partition mounted at `/`. The root filesystem contains `/var` and `/home`; they do not have separate volumes. This box currently has no active swap and no separate 10 GB of unallocated LVM space. The 100 GB is the virtual disk capacity, not necessarily the space already used on the host. If needed, we could attach another virtual disk and configure it through provisioning.

## Connect with SSH

Connect as the Vagrant user from the project directory:

```sh
vagrant ssh
```

To connect directly as a lab user, use the generated private key and the VM's private IP:

```sh
ssh -i ~/.ssh/ssh_key_vm admin1@192.168.56.20
```

Replace `admin1` with `dev1` or `deploy1` to connect as those users. On the first connection, SSH asks you to confirm the VM's host key. If you create a new key pair after the VM is already running, run `vagrant provision` to install its public key in the VM. Type `exit` to disconnect.

## Verify and rebuild

The login verification script is `provision/verify.sh`; Vagrant runs it at the end of provisioning. Run it again or repeat all provisioning with:

```sh
vagrant ssh -c 'sudo bash /vagrant/provision/verify.sh'
vagrant provision
```

A successful verification ends with `FAIL=0`. To test a clean rebuild, which deletes the VM and everything stored only inside it:

```sh
vagrant destroy -f
vagrant up
vagrant ssh -c 'sudo bash /vagrant/provision/verify.sh'
```

On 12 December 2026, an x86-64 VirtualBox rebuild completed in about 55 seconds with the box already cached; the unchanged repository verification script reported `PASS=43 FAIL=0`. A second `vagrant provision` also reported `PASS=43 FAIL=0`, with one copy of each PAM lockout entry. A real login test confirmed that three failed passwords trigger lockout and a correct password works after resetting it. The snapshot procedure below was tested and printed `rollback-ok`. Download speed and host performance will affect rebuild time.

## Snapshots

Use a snapshot for a short-lived experiment when you want to return to the exact current VM state. For example:

```sh
vagrant snapshot save before-experiment
vagrant ssh -c 'sudo touch /root/snapshot-test'
vagrant snapshot restore before-experiment
vagrant ssh -c 'sudo test ! -e /root/snapshot-test && echo rollback-ok'
vagrant snapshot delete before-experiment
```

Snapshots consume disk space and are not a substitute for backups. Rebuild from code when testing reproducibility, recovering a disposable server, or creating another server: a snapshot can preserve unrecorded changes and does not describe the intended configuration. Shared `/vagrant` files are on the host and are not rolled back with the VM.

## Architecture

The configured and tested target is x86-64 with VirtualBox and the amd64 Debian box above. Apple Silicon requires an ARM-capable provider such as Vagrant QEMU or VMware Fusion, its provider plugin and an ARM64 Debian box compatible with that provider. Change the provider and box in `Vagrantfile` (and check the provider's network configuration); this repository does not yet configure or test that path. Provisioning uses Debian package names rather than architecture-specific downloads.
