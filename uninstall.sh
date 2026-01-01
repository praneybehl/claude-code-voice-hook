#!/usr/bin/env bash
#
# Uninstall Claude Code Voice Hook
#

set -euo pipefail

HOOKS_DIR="$HOME/.claude/hooks"
SETTINGS_FILE="$HOME/.claude/settings.json"

echo "Uninstalling Claude Code Voice Hook..."
echo ""

# Remove hook script
if [[ -f "$HOOKS_DIR/speak-response.sh" ]]; then
    rm "$HOOKS_DIR/speak-response.sh"
    echo "✓ Removed $HOOKS_DIR/speak-response.sh"
else
    echo "✓ Hook script not found (already removed)"
fi

# Note about settings.json
echo ""
echo "Note: The Stop hook configuration in ~/.claude/settings.json"
echo "was not modified. To fully remove, manually delete the Stop hook"
echo "section from your settings.json file."
echo ""
echo "Uninstall complete!"
