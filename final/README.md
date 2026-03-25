# AI Security Lab — Docker / containerlab only

All 7 nodes run as Docker containers via containerlab. No KVM, no libvirt.

## Device map

| Node | Image | Role |
|---|---|---|
| `fw1` | VyOS 1.5 | Perimeter firewall, eBGP AS 65100, zone policy, NAT |
| `spine1` | cEOS 4.32.2F | iBGP route reflector, OSPF area 0 |
| `spine2` | cEOS 4.32.2F | Spine, OSPF |
| `leaf1` | cEOS 4.32.2F | Leaf, OSPF, host-facing |
| `leaf2` | cEOS 4.32.2F | Leaf, OSPF, host-facing |
| `compute1` | network-multitool | AI workload host |
| `storage1` | network-multitool | NFS/S3 sim host |

## Quick start

```bash
# 1. Bootstrap tools
chmod +x setup.sh && ./setup.sh

# 2. Import cEOS (download from arista.com first)
docker import cEOS64-lab-4.32.2F.tar.xz ceos:4.32.2F

# 3. Start the lab
netlab up

# 4. Connect to nodes
netlab connect fw1
netlab connect spine1
netlab connect leaf1

# 5. Tear down
netlab down
```

## Verify BGP

```
# On spine1 (cEOS):
show bgp summary

# On fw1 (VyOS):
show bgp summary
show firewall
show nat source translations
```

## Why VyOS instead of ASAv?

ASAv requires KVM/libvirt and a Cisco CCO license. VyOS is Docker-native,
open-source, and provides equivalent lab capabilities: stateful zone firewall,
eBGP, NAT masquerade, and static routing. For production policy testing
against actual ASA behavior, swap fw1 back to `device: asav` + `provider: libvirt`.

## File structure

```
netlab-lab-docker/
├── topology.yml         ← main lab (100% Docker/clab)
├── setup.sh             ← bootstrap for Ubuntu + macOS
├── config/
│   ├── eos-base.j2      ← EOS hardening template
│   └── vyos-fw.j2       ← VyOS zone policy + NAT + BGP
└── README.md
```