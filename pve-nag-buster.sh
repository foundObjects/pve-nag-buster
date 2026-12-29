#!/bin/bash
#
# pve-nag-buster.sh (v07) https://github.com/enginefeeder101/pve-nag-buster
# Copyright (C) 2019 /u/seaQueue (reddit.com/u/seaQueue)
#
# Removes the Proxmox VE 6.x - 9.x license nag automatically after updates
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

# Usage: pve-nag-buster.sh [--repos]
#
# Patches the "No valid subscription" popup out of the web UI. Idempotent.
# No network access, no service restarts, no files outside the patched UI file
# and its backup.
#
#   --repos   additionally disable the enterprise APT repositories
#             (pve-enterprise and ceph enterprise, *.list and *.sources) by
#             renaming them to *.disabled. Off by default and never used by
#             the dpkg hook; run it by hand if you want it.

set -euo pipefail
PATH=/usr/sbin:/usr/bin:/sbin:/bin
export PATH

SCRIPT="$(basename "$0")"
NAGFILE="/usr/share/javascript/proxmox-widget-toolkit/proxmoxlib.js"
BACKUP="$NAGFILE.pve-nag-buster.orig"
APT_DIR="/etc/apt/sources.list.d"

# The nag lives in Proxmox.Utils.checked_command() in proxmoxlib.js:
#   if (res === null || ... || res.data.status.toLowerCase() !== 'active') { Ext.Msg.show({title: 'No valid subscription' ...
# The condition may be wrapped over several lines depending on the version, so
# match with \s* and replace just the "status is not active" comparison by
# false. The "OK" callback is kept, so the wrapped command still runs.
# The mobile UI (pve-manager www/mobile) has no subscription check.
# The regex needs to stay in sync with the PVE source; if it stops matching the
# script reports it and leaves the file alone.
# The patch writes this marker next to its "false": it tells a patched file from one whose code changed.
MARK="/* pve-nag-buster */"
NAG_RE="(?:\\bres\\s*\\.\\s*)?\\bdata\\s*\\.\\s*status\\s*\\.\\s*toLowerCase\\s*\\(\\s*\\)\\s*!==\\s*'active'"

patch_nag() {
  if [ ! -f "$NAGFILE" ]; then
    echo "$SCRIPT: $NAGFILE not found, not a PVE/PBS host? Nothing to do." >&2
    return 0
  fi
  if grep -qF "$MARK" "$NAGFILE"; then
    return 0 # already patched: the nag text stays in the file, behind "false $MARK"
  fi
  if ! perl -0777 -ne "exit(!/$NAG_RE/)" "$NAGFILE"; then
    if grep -q "No valid subscription" "$NAGFILE"; then
      echo "$SCRIPT: nag text present but pattern did not match (new upstream code?)" >&2
      return 1
    fi
    return 0 # already patched or no nag
  fi

  echo "$SCRIPT: Removing Nag ..."
  # backup of the pristine file; refreshed on every upgrade because only an
  # unpatched file gets here
  cp -p "$NAGFILE" "$BACKUP"
  local tmp
  tmp="$(mktemp "$NAGFILE.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -f '$tmp'" EXIT
  cp -p "$NAGFILE" "$tmp"
  perl -0777 -pe "s{$NAG_RE}{false $MARK}g" "$NAGFILE" > "$tmp"
  # not empty (a failed rewrite), the pattern is gone and the marker is there
  if [ -s "$tmp" ] && perl -0777 -ne "exit(/$NAG_RE/ || index(\$_, '$MARK') < 0)" "$tmp"; then
    mv -f "$tmp" "$NAGFILE"
    trap - EXIT
    echo "$SCRIPT: Done. Hard-refresh the browser (Ctrl+F5) to load the patched file."
  else
    echo "$SCRIPT: patched copy failed verification, original left in place" >&2
    return 1
  fi
}

disable_enterprise_repos() {
  local f
  # only files that really point at the enterprise server; the ceph
  # no-subscription list has the same name
  for f in "$APT_DIR"/pve-enterprise.list "$APT_DIR"/pve-enterprise.sources \
    "$APT_DIR"/ceph.list "$APT_DIR"/ceph.sources; do
    [ -f "$f" ] || continue
    if grep -qs "enterprise.proxmox.com" "$f"; then
      echo "$SCRIPT: Disabling $f"
      mv -f "$f" "$f.disabled"
    fi
  done
}

main() {
  local repos=0 arg
  for arg in "$@"; do
    case "$arg" in
      --repos) repos=1 ;;
      *)
        echo "Usage: $SCRIPT [--repos]" >&2
        exit 2
        ;;
    esac
  done
  patch_nag
  if [ "$repos" -eq 1 ]; then
    disable_enterprise_repos
  fi
}

main "$@"
