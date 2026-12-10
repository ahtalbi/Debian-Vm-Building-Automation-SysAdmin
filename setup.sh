
#!/bin/bash
set -euo pipefail

echo "SETUP; Preparing environment..."

# Verify dependencies
for tool in vagrant VBoxManage ssh-keygen; do
    if ! command -v "$tool"; then
        echo "SETUP_ERROR: Missing: $tool"
        exit 1
    fi
done

# Prepare SSH directory
mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

KEY="$HOME/.ssh/ssh_key_vm"

# Generate SSH keys if missing
if [ ! -e "$KEY" ] && [ ! -e "$KEY.pub" ]; then
    ssh-keygen -t ed25519 -N "" -f "$KEY"
elif [ ! -f "$KEY" ] || [ ! -f "$KEY.pub" ]; then
    echo "SETUP_ERROR: Incomplete SSH key pair. Check $KEY and $KEY.pub"
    exit 1
fi

# Remove outdated SSH host key if present
if [ -f "$HOME/.ssh/known_hosts" ]; then
    ssh-keygen -R "[127.0.0.1]:2222" -f "$HOME/.ssh/known_hosts"
fi

echo "SETUP; Environment ready!"
