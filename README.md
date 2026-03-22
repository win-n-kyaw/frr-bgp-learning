# netlab basic-0 Checkpoint

> **Date:** 2026-03-22
> **Lab:** netlab basic-0 — FRR + eBGP fundamentals

---

## 1. The Mental Model

**netlab** reads a `topology.yml` file and spins up virtual routers as Docker containers. **FRR (Free Range Routing)** runs inside those containers and makes them behave like real routers. **vtysh** is the CLI to talk to FRR.

```
netlab  →  creates containers  →  FRR runs inside  →  makes them act like routers
```

---

## 2. Lab Topology

Two routers connected by a single wire:

```
[ rtr ]  ——eth1/eth1——  [ x1 ]
10.1.0.1                10.1.0.2
```

| Node | AS Number | Loopback     | Notes                          |
|------|-----------|--------------|--------------------------------|
| rtr  | 65000     | 10.0.0.1/32  | Configured manually during lab |
| x1   | 65100     | 10.0.0.2/32  | Pre-configured via netlab      |

Different AS numbers → this is **eBGP**.

---

## 3. vtysh Command Pattern

vtysh commands are hierarchical: `verb → topic → detail`. Unlike flat Linux commands, they build left to right. Tab completion works at every level.

| Command | What It Shows |
|---------|---------------|
| `show interface brief` | All interfaces, IPs, UP/DOWN status |
| `show ip route` | Full routing table (RIB) with source codes |
| `show ip route summary` | Count of routes per source |
| `show bgp summary` | BGP peer states and prefix counts |
| `show debug` | Active debug flags |
| `show ip fib` | What is installed in the kernel (FIB) |
| `show zebra router table summary` | Per-VRF route table counts |
| `terminal monitor` | Stream live debug events to terminal |

---

## 4. Reading the Route Table

```
B>* 10.0.0.1/32 [20/0] via 10.1.0.1, eth1, weight 1, 00:00:24
```

| Piece | Meaning |
|-------|---------|
| `B` | Learned via BGP (`C`=connected, `L`=local, `S`=static, `O`=OSPF) |
| `>` | Best path — selected for forwarding |
| `*` | Installed in FIB (kernel is actually using it) |
| `[20/0]` | Administrative distance / metric |
| `via 10.1.0.1` | Next hop — send packets here |
| `eth1` | Exit interface |
| `00:00:24` | How long this route has been present |

### Administrative Distance Reference

| Source | AD | Trust Level |
|--------|----|-------------|
| Connected | 0 | Highest — directly attached |
| Static | 1 | Manually configured |
| eBGP | 20 | External BGP |
| OSPF | 110 | Interior routing protocol |
| iBGP | 200 | Lowest — internal BGP |

---

## 5. BGP State Machine

The state machine governs session establishment. Routes only flow **after Established**.

```
Idle → Connect → Active → OpenSent → OpenConfirm → Established
```

| State | Meaning |
|-------|---------|
| Idle | Not attempting connection |
| Connect | Attempting TCP connection to peer |
| Active | TCP failed, retrying — peer not responding |
| OpenSent | TCP connected, BGP OPEN message sent |
| OpenConfirm | Waiting for reply to OPEN |
| **Established** | **Session UP — routes being exchanged** |

> The `State/PfxRcd` column in `show bgp summary` shows a word when not Established, and a **number** (prefixes received) once Established.

---

## 6. iBGP vs eBGP

```
Same AS number   →  iBGP  (internal, one organization)
Different AS     →  eBGP  (external, between organizations)  ← this lab
```

The analogy: iBGP is two routers inside the same company. eBGP is two routers from different companies exchanging routes across the internet.

---

## 7. Key Concepts

### Loopback Address
A virtual interface (`lo`) that never goes down. Used as a stable router identity. `rtr=10.0.0.1`, `x1=10.0.0.2`. Physical interfaces can flap; loopbacks only go down if the router dies.

### RIB vs FIB
- **RIB** (`show ip route`) — what FRR knows about
- **FIB** (`show ip fib`) — what is installed in the kernel and actively used
- Cross-check with `ip route show` from bash. Mismatch = zebra-to-kernel programming issue.

### BGP Does Not Auto-Advertise
BGP does not share your networks automatically. You must explicitly tell it what to advertise:
```
address-family ipv4 unicast
  network 10.0.0.1/32
```

### Up/Down Timer
In `show bgp summary`, this is how long the current state has been held. `never` means the session never came up at all.

---

## 8. BGP Configuration Applied

Commands used to configure rtr and advertise its loopback to x1:

```
rtr# conf t
rtr(config)# router bgp 65000
rtr(config-router)# bgp router-id 10.0.0.1
rtr(config-router)# neighbor 10.1.0.2 remote-as 65100
rtr(config-router)# address-family ipv4 unicast
rtr(config-router-af)# network 10.0.0.1/32
rtr(config-router-af)# end
```

**Verify it worked:**
```
rtr# show bgp summary        ← State/PfxRcd should show a number
rtr# show ip route           ← B>* entries from x1 should appear
x1# show ip route            ← B>* 10.0.0.1/32 from rtr should appear
```

---

## 9. Learning Path

- [x] netlab + FRR mental model
- [x] vtysh CLI basics and command pattern
- [x] Interface and route table output format
- [x] BGP state machine
- [x] eBGP session between two routers
- [x] Loopback addresses and their role
- [x] Advertising networks via `address-family`
- [x] RIB vs FIB vs kernel routing table
- [ ] Next: multiple routers, route filtering, BGP attributes

---

*netlab basic-0 · Win Naing Kyaw · 2026-03-22*