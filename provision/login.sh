#!/bin/bash

# Configure file to fail if error happend -e (errexit) -- -u (nounset) -- -o pipefail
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

# Check for lockout verify the password and record failures.
cat > /etc/pam.d/common-auth <<'EOF'
# Check whether the account is locked before checking the password.
auth required pam_faillock.so preauth
# Check the password; on success, skip the failure and deny rules.
auth [success=2 default=ignore] pam_unix.so nullok
# Record a failed password and stop authentication.
auth [default=die] pam_faillock.so authfail
# Deny access if the password check did not succeed.
auth requisite pam_deny.so
# Complete authentication unless a required rule has failed.
auth required pam_permit.so
EOF

# Keep Debian account and password expiration checks and reset successful logins.
cat > /etc/pam.d/common-account <<'EOF'
# Check account validity and password expiration skip denial if valid.
account [success=1 new_authtok_reqd=done default=ignore] pam_unix.so
# Deny access if the account check did not succeed.
account requisite pam_deny.so
# Complete the account check unless a required rule has failed.
account required pam_permit.so
# Check the failure record and reset it after successful authentication.
account required pam_faillock.so
EOF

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
