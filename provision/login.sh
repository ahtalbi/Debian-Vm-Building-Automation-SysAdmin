#!/bin/bash

set -euo pipefail
export DEBIAN_FRONTEND=noninteractive

echo "LOGIN: Starting configuration"

# Install required packages
apt-get update
apt-get install -y sudo libpam-modules openssh-server acl

echo "LOGIN: Packages installed"

# Create users
id admin1 >/dev/null 2>&1 || useradd -m -s /bin/bash admin1
id dev1 >/dev/null 2>&1 || useradd -m -s /bin/bash dev1
id deploy1 >/dev/null 2>&1 || useradd -m -s /bin/bash deploy1

echo "admin1:123" | chpasswd
echo "dev1:123" | chpasswd
echo "deploy1:123" | chpasswd

echo "LOGIN: Users configured"

# Create role groups
getent group admin >/dev/null || groupadd admin
getent group developer >/dev/null || groupadd developer
getent group deploy >/dev/null || groupadd deploy

usermod -aG admin admin1
usermod -aG developer dev1
usermod -aG deploy deploy1

echo "LOGIN: Role groups configured"

# Configure sudo permissions
echo '%admin ALL=(ALL:ALL) ALL' > /etc/sudoers.d/admin
echo '%developer ALL=(root) NOPASSWD: /usr/bin/systemctl restart myservice' > /etc/sudoers.d/developer
echo '%deploy ALL=(root) NOPASSWD: /usr/bin/systemctl restart myservice' > /etc/sudoers.d/deploy

chmod 440 /etc/sudoers.d/admin
chmod 440 /etc/sudoers.d/developer
chmod 440 /etc/sudoers.d/deploy

visudo -cf /etc/sudoers.d/admin
visudo -cf /etc/sudoers.d/developer
visudo -cf /etc/sudoers.d/deploy

echo "LOGIN: Sudo permissions configured"

# Configure password expiration
chage -m 7 -M 90 -W 14 -I 30 admin1
chage -m 7 -M 90 -W 14 -I 30 dev1
chage -m 7 -M 90 -W 14 -I 30 deploy1

echo "LOGIN: Password aging configured"

# Configure login failure limits
cat > /etc/security/faillock.conf <<'EOF'
deny = 3
fail_interval = 900
unlock_time = 600
EOF

# Skip both authfail and pam_deny when the password is correct.
sed -i '/^[[:space:]]*auth.*pam_unix\.so/s/success=1/success=2/' /etc/pam.d/common-auth
if ! grep -q 'pam_faillock.so preauth' /etc/pam.d/common-auth; then
    sed -i '/^[[:space:]]*auth.*pam_unix\.so/i auth required pam_faillock.so preauth' /etc/pam.d/common-auth
fi
if ! grep -q 'pam_faillock.so authfail' /etc/pam.d/common-auth; then
    sed -i '/^[[:space:]]*auth.*pam_unix\.so/a auth [default=die] pam_faillock.so authfail' /etc/pam.d/common-auth
fi
if ! grep -q 'pam_faillock.so' /etc/pam.d/common-account; then
    echo 'account required pam_faillock.so' >> /etc/pam.d/common-account
fi

echo "LOGIN: Failure limits configured"

# Configure project directory
mkdir -p /srv/project
chown root:developer /srv/project
chmod 2770 /srv/project

setfacl -m g:admin:rwx,g:deploy:rx /srv/project
setfacl -d -m g:admin:rwx,g:deploy:rx /srv/project

echo "LOGIN: Project permissions configured"

# Configure scratch directory
mkdir -p /srv/scratch
chmod 1777 /srv/scratch

echo "LOGIN: Scratch permissions configured"

# Configure SSH public keys
: "${PUBLIC_KEY:?Missing PUBLIC_KEY}"

mkdir -p /home/admin1/.ssh
mkdir -p /home/dev1/.ssh
mkdir -p /home/deploy1/.ssh

echo "$PUBLIC_KEY" > /home/admin1/.ssh/authorized_keys
echo "$PUBLIC_KEY" > /home/dev1/.ssh/authorized_keys
echo "$PUBLIC_KEY" > /home/deploy1/.ssh/authorized_keys

chmod 700 /home/admin1/.ssh
chmod 700 /home/dev1/.ssh
chmod 700 /home/deploy1/.ssh

chmod 600 /home/admin1/.ssh/authorized_keys
chmod 600 /home/dev1/.ssh/authorized_keys
chmod 600 /home/deploy1/.ssh/authorized_keys

chown -R admin1:admin1 /home/admin1/.ssh
chown -R dev1:dev1 /home/dev1/.ssh
chown -R deploy1:deploy1 /home/deploy1/.ssh
echo "LOGIN: SSH keys configured"

# Configure SSH security
cat > /etc/ssh/sshd_config.d/00-hardening.conf <<'EOF'
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
EOF

sshd -t
systemctl enable ssh
systemctl reload ssh

echo "LOGIN: SSH configured"
echo "LOGIN: Setup completed successfully"
