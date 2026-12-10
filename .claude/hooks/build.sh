#!/bin/sh
# Hook Claude Code (Stop): když jsou v repozitáři změny, po každé odpovědi znovu sestaví generované soubory,
# aby se na ně nezapomnělo (workflow by jinak skončil chybou). Selhání se vrátí Claudovi k opravě.
input=$(cat)
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
[ -n "$(git status --porcelain 2>/dev/null)" ] || exit 0
if out=$( { python3 scripts/build_sw.py ; } 2>&1 ); then exit 0; fi
# second failure in a row: do not loop, just show it
echo "$input" | grep -q '"stop_hook_active": *true' && { echo "$out" | tail -20 >&2; exit 0; }
{ echo "Sestavení selhalo, oprav to:"; echo "$out" | tail -20; } >&2
exit 2
