#!/usr/bin/env bash
set -euo pipefail

REPO_URL="https://github.com/SzymCode/hyprland-config.git"
TMP_DIR="${HOME}/temp-hyprland-config"
CHANNEL="${1:-}"
VERSION="${2:-}"

RED="\033[0;31m"
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
CYAN="\033[0;36m"
RESET="\033[0m"

usage() {
    echo "Usage: $0 <lua|conf> [version]"
    echo
    echo "  $0 lua          # latest lua release  (Hyprland >= 0.55)"
    echo "  $0 conf         # latest conf release (Hyprland < 0.55)"
    echo "  $0 lua 1.0.0    # pin lua/v1.0.0"
    echo "  $0 conf 1.0.0   # pin conf/v1.0.0"
    exit 1
}

if [ "$CHANNEL" != "lua" ] && [ "$CHANNEL" != "conf" ]; then
    usage
fi

resolve_tag() {
    if [ -n "$VERSION" ]; then
        VERSION="${VERSION#v}"
        echo "${CHANNEL}/v${VERSION}"
        return
    fi

    git ls-remote --tags --refs "$REPO_URL" \
        | awk '{print $2}' \
        | sed 's|refs/tags/||' \
        | grep "^${CHANNEL}/v" \
        | sort -V \
        | tail -n 1
}

TAG="$(resolve_tag)"

if [ -z "$TAG" ]; then
    echo -e "${RED}No release found for channel '${CHANNEL}'.${RESET}"
    echo -e "${YELLOW}Check https://github.com/SzymCode/hyprland-config/releases${RESET}"
    exit 1
fi

echo
echo -e "${CYAN}Channel:${RESET}  ${CHANNEL}"
echo -e "${CYAN}Release:${RESET}  ${TAG}"
echo -e "${CYAN}Target:${RESET}   ${HOME}"
echo
echo -e "${CYAN}This will download the release and copy files into your home directory (~).${RESET}"
printf "%b" "${YELLOW}Continue? [y/N]: ${RESET}"
read -r CONFIRM
CONFIRM=${CONFIRM:-N}
echo

if [ "$CONFIRM" != "y" ] && [ "$CONFIRM" != "Y" ]; then
    echo -e "${RED}Aborted.${RESET}"
    exit 1
fi

echo -e "${CYAN}Cloning ${TAG}...${RESET}"
rm -rf "$TMP_DIR"
git clone --depth 1 --branch "$TAG" "$REPO_URL" "$TMP_DIR"

# Prefer repo colors if present
if [ -f "$TMP_DIR/scripts/variables/colors.sh" ]; then
    # shellcheck disable=SC1091
    . "$TMP_DIR/scripts/variables/colors.sh"
fi

echo -e "${CYAN}Copying files to home directory...${RESET}"
rm -rf "$TMP_DIR/.git"
cp -a "$TMP_DIR"/. "$HOME"/
rm -rf "$TMP_DIR"

echo
echo -e "${GREEN}Installed ${TAG} successfully!${RESET}"
