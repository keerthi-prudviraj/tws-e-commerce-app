#!/bin/bash

set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

exec > >(tee -a /var/log/install-tools.log) 2>&1

echo "Starting DevOps tools installation..."

# ==========================================
# 1. Install system dependencies
# ==========================================

apt-get update

apt-get install -y \
    ca-certificates \
    curl \
    wget \
    gnupg \
    unzip \
    git \
    fontconfig \
    openjdk-21-jre \
    docker.io \
    snapd

install -d -m 0755 /etc/apt/keyrings

# ==========================================
# 2. Configure 2GB swap
# ==========================================

if [ ! -f /swapfile ]; then
    fallocate -l 2G /swapfile
    chmod 600 /swapfile
    mkswap /swapfile
fi

if ! swapon --show=NAME --noheadings | grep -qx /swapfile; then
    swapon /swapfile
fi

if ! grep -q '^/swapfile ' /etc/fstab; then
    echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# ==========================================
# 3. Install Jenkins
# ==========================================

curl -fsSL \
    https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key \
    -o /etc/apt/keyrings/jenkins-keyring.asc

chmod 644 /etc/apt/keyrings/jenkins-keyring.asc

echo "deb [signed-by=/etc/apt/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/" \
    > /etc/apt/sources.list.d/jenkins.list

apt-get update
apt-get install -y jenkins

# ==========================================
# 4. Configure Docker
# ==========================================

systemctl enable --now docker

usermod -aG docker ubuntu
usermod -aG docker jenkins

systemctl enable jenkins
systemctl restart jenkins

# ==========================================
# 5. Install Trivy
# ==========================================

curl -fsSL \
    https://aquasecurity.github.io/trivy-repo/deb/public.key \
    | gpg --batch --yes --dearmor \
    -o /etc/apt/keyrings/trivy.gpg

chmod 644 /etc/apt/keyrings/trivy.gpg

echo "deb [signed-by=/etc/apt/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" \
    > /etc/apt/sources.list.d/trivy.list

apt-get update
apt-get install -y trivy

# ==========================================
# 6. Install AWS CLI v2
# ==========================================

TEMP_DIR=$(mktemp -d)

curl -fsSL \
    https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip \
    -o "$TEMP_DIR/awscliv2.zip"

unzip -q "$TEMP_DIR/awscliv2.zip" -d "$TEMP_DIR"

"$TEMP_DIR/aws/install" --update

rm -rf "$TEMP_DIR"

# ==========================================
# 7. Install kubectl 1.35
# ==========================================

curl -fsSL \
    https://pkgs.k8s.io/core:/stable:/v1.35/deb/Release.key \
    | gpg --batch --yes --dearmor \
    -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

chmod 644 /etc/apt/keyrings/kubernetes-apt-keyring.gpg

echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.35/deb/ /" \
    > /etc/apt/sources.list.d/kubernetes.list

apt-get update
apt-get install -y kubectl

# ==========================================
# 8. Install Helm
# ==========================================

systemctl enable --now snapd.socket

snap wait system seed.loaded

if ! snap list helm >/dev/null 2>&1; then
    snap install helm --classic
fi

# ==========================================
# 9. Configure Jenkins tool PATH
# ==========================================

mkdir -p /etc/systemd/system/jenkins.service.d

cat > /etc/systemd/system/jenkins.service.d/path.conf <<'EOF'
[Service]
Environment="PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/snap/bin"
EOF

systemctl daemon-reload
systemctl restart jenkins

# ==========================================
# 10. Verify installations
# ==========================================

echo "Verifying installed tools..."

java -version
jenkins --version
docker --version
git --version
trivy --version
aws --version
kubectl version --client
/snap/bin/helm version

systemctl is-active docker
systemctl is-active jenkins

runuser -u jenkins -- docker ps

free -h
df -h /

apt-get clean

echo "=========================================="
echo "DevOps tools installation completed!"
echo "=========================================="