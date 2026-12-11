#!/bin/bash

PASS=0
FAIL=0
cd /tmp

# must run as root
if [ "$EUID" -ne 0 ]; then
    echo "run as root: sudo bash verify.sh"
    exit 1
fi

# PASS if the command works
should_work() {
    local msg=$1 output
    shift
    if output=$("$@" 2>&1); then
        echo "PASS: $msg"; PASS=$((PASS+1))
    else
        echo "FAIL: $msg"; FAIL=$((FAIL+1))
        if [ -n "$output" ]; then
            printf '%s\n' "$output"
        fi
        return 1
    fi
}

# PASS if the command is denied
should_fail() {
    msg=$1; shift
    if "$@" > /dev/null 2>&1; then
        echo "FAIL: $msg"; FAIL=$((FAIL+1))
    else
        echo "PASS: $msg"; PASS=$((PASS+1))
    fi
}

# ---------- developer and deploy ----------
for user in dev1 deploy1; do
    echo "== sudo: $user =="
    should_work "$user sudo rules can be listed" sudo -n -l -U "$user" || continue

    # no full root access
    should_fail "$user has no full sudo"         sh -c "sudo -l -U $user | grep -Eq '\) (NOPASSWD: )?ALL$'"

    # cannot install packages
    for cmd in /usr/bin/apt /usr/bin/apt-get; do
        should_fail "$user cannot install with $cmd" sudo -n -l -U "$user" -- "$cmd" install acl
    done
    should_fail "$user cannot install with dpkg" sudo -n -l -U "$user" -- /usr/bin/dpkg -i /tmp/audit.deb

    # cannot manage users
    for cmd in /usr/sbin/adduser /usr/sbin/useradd /usr/sbin/userdel; do
        should_fail "$user cannot use $cmd" sudo -n -l -U "$user" -- "$cmd" audituser
    done
    should_fail "$user cannot use usermod" sudo -n -l -U "$user" -- /usr/sbin/usermod -aG sudo audituser
    should_fail "$user cannot change admin1's password" sudo -n -l -U "$user" -- /usr/bin/passwd admin1

    # cannot restart other services
    should_fail "$user cannot restart ssh" sudo -n -l -U "$user" -- /usr/bin/systemctl restart ssh

done

# Restart the service once, as the developer.
should_work "deploy1 can restart myservice" sudo -u deploy1 sudo -n -l /usr/bin/systemctl restart myservice
should_work "dev1 really restarts myservice" sudo -u dev1 sudo -n /usr/bin/systemctl restart myservice

# ---------- admin ----------
echo "== sudo: admin1 =="
should_work "admin1 has full sudo" sh -c "sudo -l -U admin1 | grep -q 'ALL) ALL'"

# ---------- PROJECT DIRECTORY ----------
echo "== /srv/project =="

# deploy and outsiders cannot write or read
should_fail "deploy1 cannot create a file"      sudo -u deploy1 touch "/srv/project/.audit-deploy"
should_fail "nobody cannot read /srv/project"   sudo -u nobody ls /srv/project

# one member creates, another edits without chmod
should_work "dev1 creates a file"               sudo -u dev1 sh -c "echo dev > /srv/project/.audit-project"
should_work "admin1 edits dev1's file"          sudo -u admin1 sh -c "echo admin >> /srv/project/.audit-project"

# deploy reads but cannot write
should_work "deploy1 reads the file"            sudo -u deploy1 cat "/srv/project/.audit-project"
should_fail "deploy1 cannot write to the file"  sudo -u deploy1 sh -c "echo x >> /srv/project/.audit-project"

# clean up
rm -f "/srv/project/.audit-project" "/srv/project/.audit-deploy"

# ---------- SCRATCH DIRECTORY ----------
echo "== /srv/scratch =="

# check sticky bit
should_work "scratch is drwxrwxrwt" test "$(stat -c %A /srv/scratch)" = "drwxrwxrwt"

# users can delete only their own files
if should_work "dev1 creates a scratch file" sudo -u dev1 touch "/srv/scratch/.audit-scratch"; then
    should_fail "deploy1 cannot delete dev1's file" sudo -u deploy1 rm -f "/srv/scratch/.audit-scratch"
    should_work "dev1 deletes own file"             sudo -u dev1 rm "/srv/scratch/.audit-scratch"
    rm -f "/srv/scratch/.audit-scratch"
fi

# ---------- PASSWORDS ----------
echo "== passwords =="

# passwords expire
for user in admin1 dev1 deploy1; do
    should_work "$user password expires" bash -o pipefail -c '
        age=$(LC_ALL=C chage -l "$1" | sed -n "s/^Maximum number of days between password change[[:space:]]*:[[:space:]]*//p") || exit 1
        test "$age" -gt 0 && test "$age" -lt 99999
    ' bash "$user"
done

# accounts lock after failed logins
should_work "faillock deny is set"               grep -Eq '^\s*deny\s*=' /etc/security/faillock.conf
should_work "pam_faillock is used in common-auth" grep -Eq '^\s*auth.*pam_faillock\.so' /etc/pam.d/common-auth

# ---------- SSH ----------
echo "== ssh =="

# keys only, no passwords
should_work "password login disabled"             sh -c "sshd -T | grep -q '^passwordauthentication no'"
should_work "keyboard-interactive login disabled" sh -c "sshd -T | grep -q '^kbdinteractiveauthentication no'"
should_work "key login enabled"                   sh -c "sshd -T | grep -q '^pubkeyauthentication yes'"

# ---------- RESULT ----------
echo
echo "PASS=$PASS FAIL=$FAIL"

if [ $FAIL -eq 0 ]; then
    exit 0
else
    exit 1
fi