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