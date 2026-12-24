#!/bin/bash
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: scripts/bump-plugin-version.sh [--dry-run]

Reads a JSON object from stdin, validates the target plugin and SemVer version,
updates plugins/<plugin>/plugin.json, and creates a single git commit (no tag).

Input (stdin, single JSON object):
  {"plugin": "<plugin-name>", "version": "<major.minor.patch>"}

  Extra fields are ignored. Version must strictly follow major.minor.patch
  without leading zeros, 'v' prefix, pre-release, or build metadata, and must
  be strictly greater than the current version in plugin.json.

Options:
  --dry-run    Validate inputs and print planned actions without modifying files or committing.
  -h, --help   Show this help message and exit.

Output:
  - stdout: Human-readable summary of planned or completed actions.
  - stderr: Error and diagnostic messages.

Exit codes:
  0: Success
  1: Invalid arguments, validation failure, or git error
  127: Missing required dependency (jq)
EOF
}

die() {
    echo "ERROR: $1" >&2
    exit "${2:-1}"
}

is_valid_semver() {
    local semver_regex='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
    [[ "$1" =~ $semver_regex ]]
}

is_strictly_greater_semver() {
    local n1 n2 n3 c1 c2 c3
    IFS='.' read -r n1 n2 n3 <<< "$1"
    IFS='.' read -r c1 c2 c3 <<< "$2"
    (( n1 > c1 || (n1 == c1 && n2 > c2) || (n1 == c1 && n2 == c2 && n3 > c3) ))
}

has_plugin_dir() {
    local entry
    for entry in plugins/*; do
        [ -d "$entry" ] && [ "${entry##*/}" = "$1" ] && return 0
    done
    return 1
}

DRY_RUN=0

for arg in "$@"; do
    case "$arg" in
        --dry-run)
            DRY_RUN=1
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "ERROR: Unexpected argument: $arg" >&2
            echo "Usage: scripts/bump-plugin-version.sh [--dry-run]" >&2
            exit 1
            ;;
    esac
done

command -v jq >/dev/null 2>&1 || die "jq is not installed. Please install jq and ensure it is available in your PATH." 127

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT" || die "Failed to change directory to '$REPO_ROOT'."

[ ! -t 0 ] || die "Expected JSON input on stdin."

if ! PARSED="$(jq -s -r '
    if length == 1 and (.[0] | type == "object")
       and (.[0].plugin | type == "string" and length > 0 and ((contains("\n") or contains("\u0000")) | not))
       and (.[0].version | type == "string" and length > 0 and ((contains("\n") or contains("\u0000")) | not))
    then
        .[0].plugin, .[0].version
    else
        empty
    end
' 2>/dev/null)" || [ -z "$PARSED" ]; then
    die "Invalid JSON input. Expected a single object with non-empty string 'plugin' and 'version' fields."
fi
{
    IFS= read -r PLUGIN_NAME
    IFS= read -r TARGET_VERSION
} <<< "$PARSED"

has_plugin_dir "$PLUGIN_NAME" || die "Plugin '$PLUGIN_NAME' not found under plugins/."

MANIFEST="plugins/$PLUGIN_NAME/plugin.json"
[ -f "$MANIFEST" ] || die "Manifest not found at '$MANIFEST'."

is_valid_semver "$TARGET_VERSION" || die "Invalid SemVer '$TARGET_VERSION'. Expected x.x.x without leading zeros or modifiers."

CURRENT_VERSION="$(jq -er 'objects | .version | strings | select((contains("\n") or contains("\u0000")) | not)' "$MANIFEST" 2>/dev/null)" \
    || die "Unable to read string 'version' field from '$MANIFEST'."

is_valid_semver "$CURRENT_VERSION" || die "Current version '$CURRENT_VERSION' in '$MANIFEST' is not valid x.x.x SemVer."

is_strictly_greater_semver "$TARGET_VERSION" "$CURRENT_VERSION" \
    || die "Target version '$TARGET_VERSION' must be strictly greater than current version '$CURRENT_VERSION' for plugin '$PLUGIN_NAME'."

[ -z "$(git status --porcelain -- "$MANIFEST")" ] \
    || die "Manifest '$MANIFEST' has uncommitted changes or is untracked. Please clean it before bumping."

COMMIT_MESSAGE="chore(${PLUGIN_NAME}): bump plugin version to ${TARGET_VERSION}"

if [ "$DRY_RUN" -eq 1 ]; then
    HEADER="[dry-run] Validation passed."
    COMMIT_SUMMARY="$COMMIT_MESSAGE"
else
    UPDATED_MANIFEST="$(jq --arg version "$TARGET_VERSION" '.version = $version' "$MANIFEST")"
    printf '%s\n' "$UPDATED_MANIFEST" > "$MANIFEST"

    if ! git commit -q -m "$COMMIT_MESSAGE" -- "$MANIFEST"; then
        echo "ERROR: Failed to create git commit. Reverting changes to '$MANIFEST'." >&2
        git checkout HEAD -- "$MANIFEST" || true
        exit 1
    fi

    COMMIT_SHA="$(git rev-parse --short HEAD)"
    HEADER="Bumped plugin version successfully."
    COMMIT_SUMMARY="$COMMIT_SHA $COMMIT_MESSAGE"
fi

cat <<EOF
$HEADER
  Plugin:   $PLUGIN_NAME
  Version:  $CURRENT_VERSION -> $TARGET_VERSION
  Manifest: $MANIFEST
  Commit:   $COMMIT_SUMMARY
EOF
