#!/usr/bin/env bash
# ============================================================
#  setup.sh — Docker-only netlab bootstrap
#  Supports: Ubuntu 22.04 · macOS (Docker Desktop / OrbStack)
#  No KVM, no libvirt, no VMs required.
# ============================================================
set -euo pipefail

OS="$(uname -s)"
CEOS_TAG="4.32.2F"

# ── Detect platform ──────────────────────────────────────────────
if [[ "$OS" == "Linux" ]]; then
  echo "=== [1/4] Installing system packages (Ubuntu 22.04) ==="
  sudo apt-get update -qq
  sudo apt-get install -y python3 python3-pip docker.io git curl

  # Add current user to docker group
  sudo usermod -aG docker "$USER"
  echo "⚠  Run 'newgrp docker' or log out/in before continuing."

elif [[ "$OS" == "Darwin" ]]; then
  echo "=== [1/4] macOS detected — checking Docker ==="
  if ! command -v docker &>/dev/null; then
    echo "Install Docker Desktop: https://www.docker.com/products/docker-desktop/"
    echo "Or OrbStack (recommended, faster): https://orbstack.dev"
    exit 1
  fi
  echo "→ Docker found: $(docker --version)"
fi

# ── containerlab ────────────────────────────────────────────────
echo ""
echo "=== [2/4] Installing containerlab ==="

if [[ "$OS" == "Darwin" ]]; then
  # containerlab has no macOS binary — run it inside an OrbStack Linux VM
  if ! command -v orb &>/dev/null; then
    echo "OrbStack is required on macOS. Install it:"
    echo "  brew install orbstack"
    echo "  or download from https://orbstack.dev"
    exit 1
  fi
  echo "→ OrbStack found: $(orb --version 2>/dev/null || orbctl version 2>/dev/null | head -1)"
  echo "→ Creating OrbStack Ubuntu machine 'clab' (skipped if it already exists)..."
  orb create ubuntu clab 2>/dev/null || echo "  (machine 'clab' already exists, continuing)"
  echo "→ Installing containerlab inside 'clab' VM..."
  curl -sL https://get.containerlab.dev | orb run -m clab bash
  echo "→ containerlab $(orb run -m clab clab version 2>/dev/null | grep 'version:'| xargs)"
  CLAB_CMD="orb run -m clab"
else
  bash -c "$(curl -sL https://get.containerlab.dev)"
  echo "→ containerlab $(clab version | head -1)"
  CLAB_CMD=""
fi

# ── netlab ──────────────────────────────────────────────────────
echo ""
echo "=== [3/4] Installing netlab ==="
if [[ "$OS" == "Darwin" ]]; then
  echo "→ Installing netlab inside 'clab' VM..."
  orb run -m clab sudo apt-get install -y python3-pip python3-venv -q
  orb run -m clab sudo bash -c "python3 -m venv /opt/netlab && /opt/netlab/bin/pip install --upgrade networklab"
  orb run -m clab sudo ln -sf /opt/netlab/bin/netlab /usr/local/bin/netlab
  echo "→ $(orb run -m clab netlab version 2>/dev/null | head -1)"
else
  pip3 install --upgrade networklab
  echo "→ netlab $(netlab --version)"
fi

# ── Image instructions ───────────────────────────────────────────
echo ""
echo "=== [4/4] Container images needed ==="

cat << IMAGES
┌─────────────────────────────────────────────────────────────┐
│  Image 1: Arista cEOS (free Arista account required)        │
│  Download: https://www.arista.com/en/support/software-download
│  File:     cEOS64-lab-${CEOS_TAG}.tar.xz                        │
│  Import:   docker import cEOS64-lab-${CEOS_TAG}.tar.xz ceos:${CEOS_TAG}
│  Verify:   docker images | grep ceos                        │
├─────────────────────────────────────────────────────────────┤
│  Image 2: VyOS (public, no account needed)                  │
│  Pull:     docker pull vyos/vyos:1.3-epa2   │
│  Verify:   docker images | grep vyos                        │
├─────────────────────────────────────────────────────────────┤
│  Image 3: Linux multitool (public)                          │
│  Pull:     docker pull ghcr.io/hellt/network-multitool      │
└─────────────────────────────────────────────────────────────┘
IMAGES

echo ""
if [[ -t 0 ]]; then
  echo "Pull the public images now? [y/N]"
  read -r PULL
else
  PULL="N"
fi
if [[ "$PULL" =~ ^[Yy]$ ]]; then
  docker pull vyos/vyos:1.3-epa2
  docker pull ghcr.io/hellt/network-multitool
  echo "→ Done. Still need to manually import cEOS (see above)."
fi

echo ""
echo "=== Ready. Next steps: ==="
if [[ "$OS" == "Darwin" ]]; then
  echo "  # Your Mac home dir is auto-mounted in the VM at /Users/$(whoami)"
  echo "  orb shell clab                        # open a shell in the VM"
  echo "  cd /Users/$(whoami)/pt-gloo/frr-bgp-learning/final"
  echo "  clab deploy -t lab.yml                # start the lab"
  echo "  clab destroy -t lab.yml               # tear down"
else
  echo "  cd netlab-lab-docker/"
  echo "  netlab up            # start the lab"
  echo "  netlab connect fw1   # SSH into VyOS firewall"
  echo "  netlab connect spine1"
  echo "  netlab down          # tear down"
fi