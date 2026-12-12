
#!/bin/bash
set -e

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

echo "SETUP; Environment ready!"
