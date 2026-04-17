#!/bin/bash
#============================================================================
#  build_installer.sh — package src/bifi/* into a self-extracting installer
#
#  Usage:  bash build_installer.sh
#  Output: slurm_voz  (the installer script)
#============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC_DIR="$SCRIPT_DIR/src/bifi"
OUTPUT="$SCRIPT_DIR/slurm_bifi"

if [[ ! -d "$SRC_DIR" ]]; then
    echo "ERROR: src/bifi/ not found (run from project root)"
    exit 1
fi

echo "Packaging scripts from $SRC_DIR ..."

# create tar.gz payload and encode as base64
PAYLOAD_B64=$(tar -czf - -C "$SRC_DIR" . | base64 -w0)

# count scripts
N_SCRIPTS=$(find "$SRC_DIR" -maxdepth 1 -type f | wc -l)
echo "  $N_SCRIPTS scripts bundled."

# write the installer
cat > "$OUTPUT" << 'INSTALLER_HEAD'
#!/bin/bash
#============================================================================
#  slurm_voz — interactive installer for vvtk_slurm BIFI tools
#
#  Install:  curl -fsSL <URL>/slurm_voz | bash
#         or: bash slurm_voz
#============================================================================
{
set -e

BLD='\e[1m'
GREEN='\e[1;32m'
YELLOW='\e[1;33m'
CYAN='\e[1;36m'
RESET='\e[0m'

echo -e "${BLD}======================================${RESET}"
echo -e "${GREEN}  slurm_voz installer${RESET}"
echo -e "${BLD}======================================${RESET}"
echo ""

# ---------------------------------------------------------------
# 1. Installation directory
# ---------------------------------------------------------------
DEFAULT_INSTALL_DIR="$HOME/.local/bin"
echo -e "${CYAN}Where should the scripts be installed?${RESET}"
read -rp "  Install directory [$DEFAULT_INSTALL_DIR]: " INSTALL_DIR < /dev/tty
INSTALL_DIR="${INSTALL_DIR:-$DEFAULT_INSTALL_DIR}"

# Expand ~ if the user typed it
INSTALL_DIR="${INSTALL_DIR/#\~/$HOME}"

mkdir -p "$INSTALL_DIR"
echo -e "  -> ${GREEN}$INSTALL_DIR${RESET}"
echo ""

# ---------------------------------------------------------------
# 2. Extract payload (base64-encoded tar.gz)
# ---------------------------------------------------------------
echo "Extracting scripts..."
INSTALLER_HEAD

# inject the payload
echo "PAYLOAD_B64='${PAYLOAD_B64}'" >> "$OUTPUT"

cat >> "$OUTPUT" << 'INSTALLER_TAIL'
echo "$PAYLOAD_B64" | base64 -d | tar -xzf - -C "$INSTALL_DIR"
# strip any leading ./ from tar and ensure executable
chmod +x "$INSTALL_DIR"/slurm*
echo -e "  -> ${GREEN}Done${RESET}"
echo ""

# ---------------------------------------------------------------
# 3. Offer to add INSTALL_DIR to PATH in .bashrc
# ---------------------------------------------------------------
BASHRC="$HOME/.bashrc"
PATH_LINE="export PATH=\"\$PATH:$INSTALL_DIR\""

if echo "$PATH" | tr ':' '\n' | grep -qx "$INSTALL_DIR"; then
    echo -e "${GREEN}$INSTALL_DIR is already in your PATH.${RESET}"
elif [[ -f "$BASHRC" ]] && grep -qF "$INSTALL_DIR" "$BASHRC"; then
    echo -e "${GREEN}$INSTALL_DIR is already referenced in $BASHRC.${RESET}"
else
    echo -e "${CYAN}Add $INSTALL_DIR to PATH in $BASHRC?${RESET}"
    read -rp "  [Y/n]: " ADD_PATH < /dev/tty
    ADD_PATH="${ADD_PATH:-Y}"
    if [[ "$ADD_PATH" =~ ^[Yy] ]]; then
        echo "" >> "$BASHRC"
        echo "# slurm_voz tools (vvtk_slurm)" >> "$BASHRC"
        echo "$PATH_LINE" >> "$BASHRC"
        echo -e "  -> ${GREEN}Added to $BASHRC${RESET}"
    else
        echo -e "  -> ${YELLOW}Skipped. Add manually:${RESET}  $PATH_LINE"
    fi
fi
echo ""

# ---------------------------------------------------------------
# 4. Summary
# ---------------------------------------------------------------
echo -e "${BLD}======================================${RESET}"
echo -e "${GREEN}  Installation complete!${RESET}"
echo -e "${BLD}======================================${RESET}"
echo ""
echo "  Installed scripts:"
ls -1 "$INSTALL_DIR"/slurm* 2>/dev/null | while read -r f; do
    echo "    $(basename "$f")"
done
echo ""
echo -e "  Run ${CYAN}slurm --help${RESET} to get started."
echo -e "  You may need to ${YELLOW}source ~/.bashrc${RESET} or open a new terminal."
echo ""

exit 0
}
INSTALLER_TAIL

chmod +x "$OUTPUT"
echo "Installer written to: $OUTPUT"
echo "  Size: $(du -h "$OUTPUT" | cut -f1)"
echo ""
echo "Test locally:  bash $OUTPUT"
