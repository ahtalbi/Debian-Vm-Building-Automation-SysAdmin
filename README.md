# Add VM

This repository rebuilds the Linux and login exercises using Vagrant. It starts from the minimal Debian 12 `debian/bookworm64` box and provisions it automatically; there is no interactive Debian installer. For example, `linux.sh` creates the static network configuration and systemd service that previously had to be configured by hand, while `login.sh` creates the users, permissions and SSH policy.

## Requirements and build

- An x86-64 host with Vagrant, VirtualBox, and `ssh-keygen` installed; hardware virtualization must be available.
- Internet access for the Debian box and packages. The host-only network `192.168.56.0/24` and VM name `ahmed` must be available.
- Clone this repository and run from its directory:

```sh
vagrant up
```

Vagrant uses VirtualBox and the pinned `debian/bookworm64` box version `12.20250126.1`. It creates `~/.ssh/ssh_key_vm` and its public key without a passphrase if they do not exist, then installs that public key for `admin1`, `dev1`, and `deploy1`. An incomplete existing key pair must be repaired before starting. Keep the private key safe. `vagrant ssh` accesses the machine as the Vagrant user; `vagrant ssh -c 'sudo -i'` opens a root shell. The private-network address is `192.168.56.20`.

The lab accounts `root`, `ahmed`, `admin1`, `dev1`, and `deploy1` have the password `123` for local use; SSH password and keyboard-interactive logins are disabled. These credentials and the shared SSH key are for a disposable lab, not production.

The box decides the system disk, partitioning, filesystems and swap; this project does not recreate a custom installer disk layout. An additional disk could be attached with the provider and formatted and mounted by provisioning if needed. Provisioning sets the network, DNS, service, accounts, groups, sudo rules, password aging and lockout, ACLs, and SSH settings.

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
