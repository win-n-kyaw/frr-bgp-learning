#!/usr/bin/env bash
# ============================================================
#  setup.sh — Bootstrap netlab + containerlab on Ubuntu 22.04
#  Run as a non-root user with sudo access.
# ============================================================
set -euo pipefail

CEOS_TAG="4.32.2F"
CEOS_IMAGE="cEOS64-lab-${CEOS_TAG}.tar.xz"   # download from arista.com (free account)

echo "=== [1/5] System dependencies ==="
sudo apt-get update -qq
sudo apt-get install -y python3 python3-pip python3-venv \
    docker.io docker-compose-v2 git curl wget \
    qemu-kvm libvirt-daemon-system virtinst \
    bridge-utils cpu-checker

sudo usermod -aG docker,libvirt "$USER"
echo "→ Log out and back in, OR run: newgrp docker"

echo "=== [2/5] containerlab ==="
bash -c "$(curl -sL https://get.containerlab.dev)"

echo "=== [3/5] netlab (pip) ==="
pip3 install --upgrade networklab

echo "=== [4/5] Arista cEOS image ==="
echo "Download ${CEOS_IMAGE} from https://www.arista.com/en/support/software-download"
echo "Then run:"
echo "  docker import ${CEOS_IMAGE} ceos:${CEOS_TAG}"
echo ""
echo "Verify: docker images | grep ceos"

echo "=== [5/5] Cisco ASAv libvirt image ==="
echo "Download asav*.qcow2 from https://software.cisco.com (CCO account required)"
echo "Then run:"
echo "  netlab libvirt package asav <path-to-asav.qcow2>"
echo ""
echo "Verify: netlab show images"

echo ""
echo "=== Setup complete. Run the lab with: ==="
echo "  cd netlab-lab/"
echo "  netlab up"
echo "  netlab connect spine1    # SSH into spine1"
echo "  netlab connect fw1       # SSH into ASAv"
echo "  netlab down              # Tear down lab"
