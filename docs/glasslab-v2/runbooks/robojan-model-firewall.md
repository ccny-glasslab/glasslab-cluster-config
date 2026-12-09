# ROBOJAN model-host firewall

Bob and the ROBOJAN corpus Jobs call two unauthenticated Mac services on the
lab LAN:

| Host | Port | Service |
| --- | --- | --- |
| `192.168.1.8` | `11434` | Ollama `qwen3-embedding:8b` |
| `192.168.1.14` | `11434` | Ollama `qwen3:30b-a3b` for relations |
| `192.168.1.14` | `11435` | llama.cpp `bge-reranker-v2-m3` |

Ollama and llama.cpp do not implement authentication. The cluster-side
`robojan-bob-ingress` NetworkPolicy now allowlists only those endpoints on
Bob's egress; the Mac side must reject every other lab client.

## Apply

On **each** Mac, as the `glasslab` account with an administrator password:

```bash
sudo ./scripts/macos/install-robojan-model-firewall.sh
```

The script:

- writes `/etc/pf.anchors/com.glasslab.robojan`;
- adds the anchor to `/etc/pf.conf` once, with a backup;
- validates the rules with `pfctl -n -f`;
- installs and starts
  `/Library/LaunchDaemons/com.glasslab.robojan-firewall.plist` so the rules
  survive reboot;
- loads and enables pf.

Allowed clients are the provisioner and the Kubernetes node IPs:
`192.168.1.44`, `.47`, `.48`, `.11`, `.50`, `.51`, `.49`. Ports `11434` and
`11435` are otherwise dropped.

## Verify

```bash
sudo pfctl -a com.glasslab.robojan -sr
sudo pfctl -s info | grep -i enabled
```

From a Kubernetes node the model endpoints should answer; from any other lab
workstation the same ports should time out.

## Rollback

```bash
sudo launchctl bootout system /Library/LaunchDaemons/com.glasslab.robojan-firewall.plist
sudo rm -f /Library/LaunchDaemons/com.glasslab.robojan-firewall.plist
sudo pfctl -a com.glasslab.robojan -F rules
sudo pfctl -f /etc/pf.conf
```

Remove the `BEGIN/END com.glasslab.robojan` block from `/etc/pf.conf` if the
anchor should no longer be loaded at boot.
