# Gateway Azure Edge Relay

CCNY's border firewall does not admit inbound TCP 443 to the gateway, so the
gateway's HTTPS sites are campus-only when reached directly. The Azure edge
relay is a small Azure VM that accepts public HTTPS and relays it, still
encrypted, back to the gateway over a tunnel that the gateway dials out.

Last checked live: 2026-11-29 18:40 EST. Re-check before describing this as current.

## What it serves

| Hostname | DNS | Through the relay |
| --- | --- | --- |
| `robojan.glasslab.org` | A `20.55.75.236` (edge VM) | Yes. The ROBOJAN portal, gated by its own Google sign-in ([ROBOJAN](../kubeadm/robojan/README.md)). |
| `glasslab.org`, `www.glasslab.org` | A `134.74.146.39` (gateway) | Relay is ready but DNS still points at the gateway, so visitors go direct. Switching the A record to `20.55.75.236` makes the landing page public. |
| `exam.glasslab.org` | none yet | **Never.** HAProxy rejects the SNI, and the relay's `glasslab.org/exam` only redirects to `https://exam.glasslab.org/exam/`. The exam hub stays campus-only. |

Any other SNI is rejected at the VM.

## How it works

```text
browser --443--> edge VM 20.55.75.236 (Azure NSG: 22, 443 open)
                 HAProxy, TCP mode: checks SNI, does NOT decrypt,
                 prepends a PROXY v2 header with the client address
                 -> 127.0.0.1:10443
                        ^
                        | reverse SSH tunnel on port 22, dialed OUT by the
                        | gateway as user edgetunnel (forwarding only)
                        |
gateway glasslab-edge-tunnel.service: VM 127.0.0.1:10443 -> 100.64.77.1:443
                                      VM 127.0.0.1:10080 -> 100.64.77.1:80
gateway Apache, glasslab-edge.conf vhosts bound to 100.64.77.1:
  TLS ends here (Let's Encrypt glasslab.org + *.glasslab.org),
  mod_remoteip reads the PROXY header so logs and Require ip see the visitor
  -> landing page / robojan portal NodePort 192.168.1.51:30090
```

- The certificate and key never leave the gateway. A compromised VM sees only
  ciphertext.
- `100.64.77.1/30` is the address of the gateway's `wg-glasslab` interface,
  left from a WireGuard design that Azure's NSG blocked (UDP 51820). The peer
  never handshakes, but the interface must stay up because the edge vhosts bind
  that address and the tunnel targets it. Direct `*:80`/`*:443` sites are
  unaffected.
- The edge vhosts require the PROXY header (`RemoteIPProxyProtocol On`), so
  they only work through HAProxy.
- `/dsei102/` on the relay is limited to `134.74.0.0/16`.

## Tracked files

| Host | Path | Tracked copy |
| --- | --- | --- |
| gateway | `/etc/apache2/sites-available/glasslab-edge.conf` (enabled, `mod_remoteip`) | [`live-config/gateway/etc/apache2/sites-available/glasslab-edge.conf`](../live-config/gateway/etc/apache2/sites-available/glasslab-edge.conf) |
| gateway | `/etc/systemd/system/glasslab-edge-tunnel.service` | [`live-config/gateway/etc/systemd/system/glasslab-edge-tunnel.service`](../live-config/gateway/etc/systemd/system/glasslab-edge-tunnel.service) |
| gateway | `/root/.ssh/glasslab_edge_tunnel` (ed25519, root-only) | not tracked (private key) |
| gateway | `/etc/wireguard/wg-glasslab.conf`, `wg-quick@wg-glasslab` | not tracked (references a key file) |
| edge VM | `/etc/haproxy/haproxy.cfg` | [`live-config/azure-edge-vm/etc/haproxy/haproxy.cfg`](../live-config/azure-edge-vm/etc/haproxy/haproxy.cfg) |
| edge VM | `/var/lib/edgetunnel/.ssh/authorized_keys` | see below |

The tunnel user's single `authorized_keys` line is:

```text
restrict,port-forwarding,permitlisten="127.0.0.1:10443",permitlisten="127.0.0.1:10080",command="/usr/sbin/nologin" <gateway /root/.ssh/glasslab_edge_tunnel.pub>
```

`edgetunnel` is a system user with shell `/usr/sbin/nologin`. The VM's sshd is
stock (`AllowTcpForwarding yes`, `GatewayPorts no`), so the forwards bind
loopback only.

The certificate is issued with
`certbot certonly --manual --preferred-challenges dns --manual-auth-hook /etc/letsencrypt/acme-dns-auth.py --cert-name glasslab.org -d glasslab.org -d "*.glasslab.org"`
through the existing `_acme-challenge` CNAME to acme-dns. Do not add
`www.glasslab.org` separately: acme-dns keeps only two TXT values.

## Ownership and access

- The VM is `tylervm` (Standard_B2s, eastus) in Azure subscription and
  resource group `GLASSLAB_PP`, owned by Curtis Rias. Only he can change its
  NSG today. Ask for Network Contributor on the resource group for a second
  lab admin.
- SSH to the VM is key-only as `tylerk`. Add a second admin's key before
  relying on this long term.
- DNS for `glasslab.org` is Google Cloud DNS.

## Check it

```bash
curl -fsS -o /dev/null -w '%{http_code} %{ssl_verify_result}\n' https://robojan.glasslab.org/robojan/healthz
curl -fsS -o /dev/null -w '%{http_code}\n' --resolve glasslab.org:443:20.55.75.236 https://glasslab.org/
curl -sk -m 8 -o /dev/null -w '%{http_code}\n' --resolve exam.glasslab.org:443:20.55.75.236 https://exam.glasslab.org/   # 000
ssh glasslab-gateway 'systemctl is-active glasslab-edge-tunnel wg-quick@wg-glasslab apache2; sudo tail -3 /var/log/apache2/robojan-edge-access.log'
ssh tylervm 'systemctl is-active haproxy'
```

The access logs must show real client addresses, not `127.0.0.1`.

## Roll back

- Stop public access to a hostname: point its DNS back at `134.74.146.39`, or
  remove it from HAProxy's `req_ssl_sni` list and reload.
- Remove the relay: on the gateway `systemctl disable --now glasslab-edge-tunnel`,
  `a2dissite glasslab-edge`, reload Apache; optionally
  `systemctl disable --now wg-quick@wg-glasslab`. Backups of the pre-relay
  Apache tree are in `/root/apache2-bak-*-edge.tgz`.
