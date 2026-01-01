#!/usr/bin/env bash
#
# Install Claude Code Voice Hook
#
# This script installs the speak-response.sh hook and configures
# Claude Code to automatically speak responses using Vois TTS.
#
# Usage: ./install.sh
#

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOKS_DIR="$HOME/.claude/hooks"
SETTINGS_FILE="$HOME/.claude/settings.json"

echo "Installing Claude Code Voice Hook..."
echo ""

# Check for jq
if ! command -v jq &> /dev/null; then
    echo "Error: jq is required but not installed."
    echo ""
    echo "Install jq:"
    echo "  macOS:  brew install jq"
    echo "  Ubuntu: sudo apt install jq"
    echo "  Fedora: sudo dnf install jq"
    exit 1
fi

# Create hooks directory
mkdir -p "$HOOKS_DIR"

# Copy hook script
cp "$SCRIPT_DIR/speak-response.sh" "$HOOKS_DIR/"
chmod +x "$HOOKS_DIR/speak-response.sh"
echo "✓ Installed hook script to $HOOKS_DIR/speak-response.sh"

# Update settings.json
if [[ ! -f "$SETTINGS_FILE" ]]; then
    # Create minimal settings file
    echo '{}' > "$SETTINGS_FILE"
fi

# Check if hooks.Stop already exists
if jq -e '.hooks.Stop' "$SETTINGS_FILE" > /dev/null 2>&1; then
    echo ""
    echo "Warning: hooks.Stop already exists in settings.json"
    echo "You may need to manually merge the configuration."
    echo ""
    echo "Add this to your existing Stop hooks array:"
    echo '  {'
    echo '    "type": "command",'
    echo '    "command": "bash ~/.claude/hooks/speak-response.sh",'
    echo '    "timeout": 180'
    echo '  }'
else
    # Add the Stop hook
    HOOK_CONFIG='{
        "hooks": {
            "Stop": [
                {
                    "hooks": [
                        {
                            "type": "command",
                            "command": "bash ~/.claude/hooks/speak-response.sh",
                            "timeout": 180
                        }
                    ]
                }
            ]
        }
    }'

    # Merge with existing settings
    MERGED=$(jq -s '.[0] * .[1]' "$SETTINGS_FILE" <(echo "$HOOK_CONFIG"))
    echo "$MERGED" > "$SETTINGS_FILE"
    echo "✓ Updated $SETTINGS_FILE with Stop hook"
fi

echo ""
echo "Installation complete!"
echo ""
echo "Next steps:"
echo "  1. Make sure Vois is running with API server enabled"
echo "  2. Start a new Claude Code session"
echo "  3. Claude will now speak its responses!"
echo ""
echo "Configuration (optional environment variables):"
echo "  VOIS_API_URL   - TTS endpoint (default: http://localhost:8080/v1/audio/speech)"
echo "  VOIS_VOICE     - Voice ID (default: af_heart)"
echo "  VOIS_ENABLED   - Set to '0' to disable"
echo "  VOIS_MAX_CHARS - Max characters to speak (default: 1500)"
