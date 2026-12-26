#!/usr/bin/env bash
# files that live in two of the shell's programs must be the same (they cannot import from each other)
cd "$(dirname "$0")/.." || exit 1
bad=0
for f in HudPerf.qml HudKeys.qml KeyFind.js wallfx.frag.qsb BattIcon.qml; do
  cmp -s "quickshell/rice-desktop/$f" "quickshell/rice-settings/$f" || { echo "not the same in rice-desktop and rice-settings: $f"; bad=1; }
done
[ "$bad" = 0 ] && echo "ok - the shared files are the same"
exit $bad
