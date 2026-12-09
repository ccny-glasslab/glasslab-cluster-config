#!/bin/bash
set -euo pipefail

if [[ "$(id -u)" -ne 0 ]]; then
  echo "run this script with sudo" >&2
  exit 1
fi

anchor="com.glasslab.robojan"
anchor_file="/etc/pf.anchors/${anchor}"
pf_conf="/etc/pf.conf"
launch_daemon="/Library/LaunchDaemons/${anchor}-firewall.plist"
allowed_clients="192.168.1.44 192.168.1.47 192.168.1.48 192.168.1.11 192.168.1.50 192.168.1.51 192.168.1.49"

install -d -m 0755 /etc/pf.anchors
cat >"${anchor_file}" <<EOF
pass in quick on lo0 all
pass in quick proto tcp from { ${allowed_clients} } to any port { 11434 11435 }
block drop quick in proto tcp from any to any port { 11434 11435 }
EOF
chmod 0644 "${anchor_file}"

if ! grep -q "BEGIN ${anchor}" "${pf_conf}"; then
  cp "${pf_conf}" "${pf_conf}.glasslab-robojan.bak"
  cat >>"${pf_conf}" <<EOF

# BEGIN ${anchor}
anchor "${anchor}"
load anchor "${anchor}" from "${anchor_file}"
# END ${anchor}
EOF
fi

if ! /sbin/pfctl -n -f "${pf_conf}"; then
  echo "pf.conf validation failed; restoring ${pf_conf}.glasslab-robojan.bak" >&2
  cp "${pf_conf}.glasslab-robojan.bak" "${pf_conf}"
  exit 1
fi

cat >"${launch_daemon}" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${anchor}-firewall</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/sh</string>
    <string>-c</string>
    <string>/sbin/pfctl -f ${pf_conf} &amp;&amp; /sbin/pfctl -E</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>StandardOutPath</key>
  <string>/var/log/${anchor}-firewall.log</string>
  <key>StandardErrorPath</key>
  <string>/var/log/${anchor}-firewall.log</string>
</dict>
</plist>
EOF
chown root:wheel "${launch_daemon}"
chmod 0644 "${launch_daemon}"

launchctl bootout system "${launch_daemon}" 2>/dev/null || true
launchctl bootstrap system "${launch_daemon}"
launchctl kickstart -k "system/${anchor}-firewall"

/sbin/pfctl -f "${pf_conf}"
/sbin/pfctl -E
/sbin/pfctl -a "${anchor}" -sr
