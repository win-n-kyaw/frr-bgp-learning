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

# basic/1-session — Establish a Single eBGP Session

> **Date:** 2026-03-22
> **Lab:** bgplab basic/1-session
> **Builds on:** basic/0 — FRR & eBGP fundamentals

---

## 1. Lab Goal

Configure an eBGP session between rtr and an upstream router x1. x1 is pre-configured and will advertise two prefixes once the session comes up:

- `0.0.0.0/0` — a default route ("send unknown traffic to me")
- `10.0.0.10/32` — x1's loopback address

---

## 2. Base Configuration

Same pattern as basic-0:

```
rtr# conf t
rtr(config)# router bgp 65000
rtr(config-router)# bgp router-id 10.0.0.1
rtr(config-router)# neighbor 10.1.0.2 remote-as 65100
rtr(config-router)# end
```

Validated with:
```bash
netlab validate
# [PASS] x1: Neighbor 10.1.0.1 (rtr) is in state Established
```

---

## 3. Neighbor Description

Attach a human-readable label to a BGP peer. Shows in `show bgp summary` under the `Desc` column.

```
rtr(config-router)# neighbor 10.1.0.2 description ISP-upstream-x1
```

Why it matters: at 3am when something is down, the description tells you who to call. Without it you're staring at an IP address.

---

## 4. BGP Neighbor Status Logging

Logs a message every time a BGP session changes state — comes up, goes down, resets.

```
rtr(config-router)# bgp log-neighbor-changes
```

Log output lives at `/tmp/logging` in containerlab/netlab setups. Read it:
```bash
cat /tmp/logging | grep -i bgp
tail -f /tmp/logging        # live streaming
```

---

## 5. Understanding the Log Output

### Normal session startup
```
12:52:03 BGP: %ADJCHANGE: neighbor 10.1.0.2(x1) in vrf default Up
12:52:04 BGP: bgp_update_receive_eor: rcvd End-of-RIB for IPv4 Unicast from 10.1.0.2
```

| Line | Meaning |
|------|---------|
| `%ADJCHANGE ... Up` | Session reached Established state |
| `End-of-RIB` | Peer finished sending its full routing table — sync complete |

### Full flap cycle (hard reset)
```
13:12:58  %NOTIFICATION(Hard Reset): sent to neighbor 10.1.0.2  (Cease/Administrative Reset)
13:12:58  %ADJCHANGE: neighbor 10.1.0.2(x1) Down  User reset
13:13:00  %NOTIFICATION: sent to neighbor 10.1.0.2  (Cease/Connection Collision Resolution)
13:13:00  bgp_process_packet: BGP OPEN receipt failed for peer: 10.1.0.2
13:13:00  %ADJCHANGE: neighbor 10.1.0.2(x1) Up
13:13:01  End-of-RIB for IPv4 Unicast from 10.1.0.2
```

---

## 6. Key Concepts

### Soft Reset vs Hard Reset

| Command | What Happens | Session Drops? |
|---------|-------------|----------------|
| `clear bgp 10.1.0.2 soft` | Re-sends/re-processes routes without dropping TCP session | No |
| `clear bgp 10.1.0.2` | Sends NOTIFICATION, drops session, full reconnect | Yes |

Use soft reset for policy changes. Use hard reset only when you need to force full reconnection.

### End-of-RIB Marker
A BGP signal sent after a peer has finished transmitting its full routing table. Introduced in RFC 2918. Tells the receiver "I'm done, you now have everything I know." In the log it appears ~1 second after `%ADJCHANGE Up`.

### Connection Collision Resolution
When a session drops, both sides attempt to reconnect simultaneously. Both open TCP connections to each other at the same time — BGP detects this and uses a tiebreaker rule: **the router with the higher BGP router-id keeps its connection and closes the other.** The `Connection Collision Resolution` log line is this tiebreak happening. It is not an error.

### `show logging` vs `/tmp/logging`
- `show logging` — shows **configuration** (where logs go, what level)
- `/tmp/logging` — the actual **log file content** in containerlab setups
- In production: logs typically go to syslog → `journalctl` or `/var/log/syslog`

---

## 7. Verification Commands

```
rtr# show bgp summary          ← check State/PfxRcd = 2, see description in Desc column
rtr# show ip bgp               ← full BGP table including all paths
rtr# show ip route             ← only best-path routes installed in RIB
```

`show ip bgp` vs `show ip route`: BGP table shows everything BGP knows. Route table shows only what won best-path selection and got installed. For received prefixes like `0.0.0.0/0` and `10.0.0.10/32`, both should show them.

---

## 8. Lab Validation

```bash
netlab validate
# [session] Check EBGP session on ISP router
# [PASS]    x1: Neighbor 10.1.0.1 (rtr) is in state Established
# [SUCCESS] Tests passed: 1
```

---

## Progress

- [x] basic-0 — FRR fundamentals, eBGP session, route table
- [x] basic/1-session — neighbor description, logging, soft/hard reset, End-of-RIB
- [ ] Next: basic/2-multihomed — connect to two upstream providers

---

*bgplab basic/1-session · Win Naing Kyaw · 2026-03-22*