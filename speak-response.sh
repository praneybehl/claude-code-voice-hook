#!/usr/bin/env bash
#
# Speak Claude's response using Vois TTS API.
#
# This hook runs after Claude Code finishes responding, extracts the
# last assistant message, and speaks it using a local TTS server.
#
# Requirements:
#   - jq (JSON processor) - brew install jq / apt install jq
#   - curl (standard on macOS/Linux)
#   - afplay (macOS) or aplay/paplay (Linux)
#
# Environment Variables:
#   VOIS_API_KEY    - API key for Vois server (default: empty)
#   VOIS_API_URL    - API endpoint (default: http://localhost:8080/v1/audio/speech)
#   VOIS_VOICE      - Voice ID to use (default: af_heart)
#   VOIS_ENABLED    - Set to "0" to disable (default: 1)
#   VOIS_MAX_CHARS  - Max characters to speak (default: 1500)
#

set -euo pipefail

# Check if disabled
if [[ "${VOIS_ENABLED:-1}" == "0" ]]; then
    exit 0
fi

# Check for jq
if ! command -v jq &> /dev/null; then
    exit 0
fi

# Read hook input from stdin
INPUT=$(cat)

# Extract transcript path
TRANSCRIPT_PATH=$(echo "$INPUT" | jq -r '.transcript_path // empty')

if [[ -z "$TRANSCRIPT_PATH" ]] || [[ ! -f "$TRANSCRIPT_PATH" ]]; then
    exit 0
fi

# Extract last assistant message text
# The content can be a string or array of objects with type="text"
LAST_MESSAGE=$(jq -r '
    .messages
    | reverse
    | map(select(.role == "assistant"))
    | first
    | .content
    | if type == "string" then .
      elif type == "array" then
        [.[] | select(.type == "text") | .text] | join(" ")
      else ""
      end
' "$TRANSCRIPT_PATH" 2>/dev/null || echo "")

if [[ -z "$LAST_MESSAGE" ]] || [[ ${#LAST_MESSAGE} -lt 20 ]]; then
    exit 0
fi

# Strip markdown formatting for cleaner TTS
strip_markdown() {
    local text="$1"

    # Remove code blocks (```...```)
    text=$(echo "$text" | sed -E ':a;N;$!ba;s/```[^`]*```/ [code block] /g')

    # Remove inline code (`...`)
    text=$(echo "$text" | sed -E 's/`[^`]+`//g')

    # Remove bold (**text** or __text__)
    text=$(echo "$text" | sed -E 's/\*\*([^*]+)\*\*/\1/g')
    text=$(echo "$text" | sed -E 's/__([^_]+)__/\1/g')

    # Remove italic (*text* or _text_)
    text=$(echo "$text" | sed -E 's/\*([^*]+)\*/\1/g')
    text=$(echo "$text" | sed -E 's/_([^_]+)_/\1/g')

    # Remove links [text](url) -> text
    text=$(echo "$text" | sed -E 's/\[([^]]+)\]\([^)]+\)/\1/g')

    # Remove headers
    text=$(echo "$text" | sed -E 's/^#{1,6} //gm')

    # Remove bullet points
    text=$(echo "$text" | sed -E 's/^[[:space:]]*[-*+] //gm')

    # Remove numbered lists
    text=$(echo "$text" | sed -E 's/^[[:space:]]*[0-9]+\. //gm')

    # Collapse multiple newlines
    text=$(echo "$text" | sed -E ':a;N;$!ba;s/\n{3,}/\n\n/g')

    # Collapse multiple spaces
    text=$(echo "$text" | sed -E 's/  +/ /g')

    # Trim whitespace
    text=$(echo "$text" | sed -E 's/^[[:space:]]+//;s/[[:space:]]+$//')

    echo "$text"
}

CLEAN_TEXT=$(strip_markdown "$LAST_MESSAGE")

if [[ -z "$CLEAN_TEXT" ]] || [[ ${#CLEAN_TEXT} -lt 20 ]]; then
    exit 0
fi

# Truncate if too long
MAX_CHARS="${VOIS_MAX_CHARS:-1500}"
if [[ ${#CLEAN_TEXT} -gt $MAX_CHARS ]]; then
    CLEAN_TEXT="${CLEAN_TEXT:0:$MAX_CHARS}..."
fi

# Configuration
API_URL="${VOIS_API_URL:-http://localhost:8080/v1/audio/speech}"
API_KEY="${VOIS_API_KEY:-}"
VOICE="${VOIS_VOICE:-af_heart}"

# Create temp file for audio
TEMP_FILE=$(mktemp /tmp/vois-speech-XXXXXX.wav)

# Cleanup on exit
cleanup() {
    rm -f "$TEMP_FILE"
}
trap cleanup EXIT

# Build JSON payload (escape special characters)
PAYLOAD=$(jq -n --arg input "$CLEAN_TEXT" --arg voice "$VOICE" \
    '{input: $input, voice: $voice, response_format: "wav"}')

# Build curl headers
HEADERS=(-H "Content-Type: application/json")
if [[ -n "$API_KEY" ]]; then
    HEADERS+=(-H "Authorization: Bearer $API_KEY")
fi

# Call TTS API
if ! curl -s -X POST "$API_URL" \
    "${HEADERS[@]}" \
    -d "$PAYLOAD" \
    -o "$TEMP_FILE" \
    --max-time 120 2>/dev/null; then
    exit 0
fi

# Check if we got valid audio
if [[ ! -f "$TEMP_FILE" ]] || [[ $(stat -f%z "$TEMP_FILE" 2>/dev/null || stat -c%s "$TEMP_FILE" 2>/dev/null) -lt 100 ]]; then
    exit 0
fi

# Play audio based on platform
play_audio() {
    local file="$1"

    case "$(uname -s)" in
        Darwin)
            afplay "$file" 2>/dev/null || true
            ;;
        Linux)
            if command -v aplay &> /dev/null; then
                aplay "$file" 2>/dev/null || true
            elif command -v paplay &> /dev/null; then
                paplay "$file" 2>/dev/null || true
            fi
            ;;
        MINGW*|MSYS*|CYGWIN*)
            powershell -Command "(New-Object Media.SoundPlayer '$file').PlaySync()" 2>/dev/null || true
            ;;
    esac
}

play_audio "$TEMP_FILE"
