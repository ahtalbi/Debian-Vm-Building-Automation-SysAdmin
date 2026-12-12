
#!/bin/bash

# Configure file to fail if error happend -e (errexit) -- -u (nounset) -- -o pipefail
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
echo "LINUX: setup started"

# Configure users
echo "root:123" | chpasswd
if ! id ahmed >/dev/null 2>&1; then
    useradd -m -s /bin/bash ahmed
fi
echo "ahmed:123" | chpasswd
echo "LINUX: users configured"

# Configure network
cat > /etc/network/interfaces <<'EOF'
auto lo
iface lo inet loopback

auto eth0
iface eth0 inet dhcp

auto eth1
iface eth1 inet static
    address 192.168.56.20
    netmask 255.255.255.0
EOF
if ! ifquery --state eth1; then
    ifup eth1
fi
echo "LINUX: static IP configured"

# Configure DNS
echo "nameserver 1.1.1.1" > /etc/resolv.conf
echo "LINUX: DNS configured"

# Create custom service script
cat > /home/myservice.sh <<'EOF'
#!/bin/bash

count=1

while true; do
    echo "At ($(date)) the count is $count"
    count=$((count + 1))
    sleep 3
done
EOF
chmod 755 /home/myservice.sh

# Create systemd unit
cat > /etc/systemd/system/myservice.service <<'EOF'
[Service]
ExecStart=/home/myservice.sh
Restart=always

[Install]
WantedBy=multi-user.target
EOF

# Enable and start service
systemctl daemon-reload
systemctl enable myservice.service
systemctl restart myservice.service
echo "LINUX: configuration completed"
