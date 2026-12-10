#!/usr/bin/env bash
# Turns a checkout of Proton's ios-drive (plus protoncore_ios next to it) into the vaultdrive
# build: server host from the build setting VAULTDRIVE_HOST (overridable at run time), vaultdrive
# name, proton.me links pointed at $VAULTDRIVE_LINK_DOMAIN, Sentry off, simulator-friendly
# entitlements.
#
#   patch.sh <ios-drive dir> <protoncore_ios dir>
#
# ProtonCore is used as a local package override: the folder is added to the workspace, and Xcode
# then uses it everywhere in place of the remote protoncore_ios package of the same name.
set -euo pipefail
IOS="$(cd "$1" && pwd)"
CORE="$(cd "$2" && pwd)"
LINK_DOMAIN="${VAULTDRIVE_LINK_DOMAIN:-ranlab.dev}"
APP_NAME="${VAULTDRIVE_APP_NAME:-vaultdrive}"
HERE="$(cd "$(dirname "$0")" && pwd)"

python3 "$HERE/patch.py" "$IOS" "$CORE" "$LINK_DOMAIN" "$APP_NAME"

# Make ProtonCore a local override inside the workspace.
case "$CORE" in
  "$IOS"/*) ;;
  *) echo "protoncore_ios must be inside the ios-drive checkout (it is added to its workspace)"; exit 1 ;;
esac
REL="${CORE#"$IOS"/}"
WS="$IOS/ProtonDrive.xcworkspace/contents.xcworkspacedata"
if ! grep -q "group:$REL\"" "$WS"; then
  python3 - "$WS" "$REL" <<'PY'
import sys
p, rel = sys.argv[1], sys.argv[2]
s = open(p).read()
ref = '   <FileRef\n      location = "group:%s">\n   </FileRef>\n' % rel
s = s.replace('</Workspace>', ref + '</Workspace>')
open(p, 'w').write(s)
PY
fi
echo "patched $IOS (links -> $LINK_DOMAIN, name $APP_NAME, ProtonCore override $REL)"
