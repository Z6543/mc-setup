#!/usr/bin/env bash
# Midnight Commander: parallel compression setup
#
# Changes made:
#   - Installs pigz (parallel gzip) and pbzip2 (parallel bzip2)
#   - Replaces gzip/bzip2 with pigz/pbzip2 in mc menus and handlers
#   - Enables multi-threaded flags for xz (-T0) and zstd (-T0)
#   - Fixes upstream bug: gz -dc in archive.sh open action (should be gzip -dc)
#   - Disables file_op_compute_totals (pre-scan before operations, very slow on large dirs)
#   - Disables use_file_to_guess_type (runs `file` on every panel entry, slow in large dirs)
#
# All overrides are user-local (~/.config/mc, ~/.local/share/mc) so system
# package updates won't revert them.

set -euo pipefail

info() { printf '\e[1;34m→\e[0m %s\n' "$*"; }
ok()   { printf '\e[1;32m✓\e[0m %s\n' "$*"; }
warn() { printf '\e[1;33m!\e[0m %s\n' "$*"; }
die()  { printf '\e[1;31m✗\e[0m %s\n' "$*" >&2; exit 1; }

# ── preflight ─────────────────────────────────────────────────────────────────

command -v mc >/dev/null 2>&1 || die "mc is not installed. Run: sudo apt install mc"

for f in /etc/mc/mc.menu /etc/mc/mc.ext /usr/lib/mc/ext.d/archive.sh; do
    [[ -f "$f" ]] || die "Expected system file not found: $f (wrong mc version?)"
done

# ── install parallel tools ────────────────────────────────────────────────────

info "Installing pigz and pbzip2..."
sudo apt-get install -y pigz pbzip2
ok "pigz and pbzip2 installed"

# ── directories ───────────────────────────────────────────────────────────────

mkdir -p ~/.config/mc ~/.local/share/mc/ext.d

# ── ini: disable slow pre-scanning ───────────────────────────────────────────

INI=~/.config/mc/ini

patch_ini() {
    local key=$1 val=$2
    if grep -q "^${key}=" "$INI" 2>/dev/null; then
        sed -i "s|^${key}=.*|${key}=${val}|" "$INI"
    elif [[ -f "$INI" ]]; then
        echo "${key}=${val}" >> "$INI"
    fi
}

if [[ -f "$INI" ]]; then
    info "Patching mc ini..."
    patch_ini file_op_compute_totals false
    patch_ini use_file_to_guess_type false
    ok "ini: file_op_compute_totals=false, use_file_to_guess_type=false"
else
    warn "~/.config/mc/ini not found — launch mc once, then re-run this script"
fi

# ── mc.menu: parallel compress + extract ─────────────────────────────────────

info "Installing mc.menu..."
cp /etc/mc/mc.menu ~/.config/mc/mc.menu

sed -i \
    -e 's@tar cf - "$Pwd" | gzip -f9@tar cf - "$Pwd" | pigz -f9@' \
    -e 's@tar cf - "$Pwd" | bzip2 -f@tar cf - "$Pwd" | pbzip2 -f@' \
    -e 's@tar cf - "$Pwd" | xz -f@tar cf - "$Pwd" | xz -T0 -f@' \
    -e 's@tar cf - "$Pwd" | zstd -f@tar cf - "$Pwd" | zstd -T0 -f@' \
    -e 's@PRG="gzip -dc"@PRG="pigz -dc"@' \
    -e 's@PRG="bunzip2 -c"@PRG="pbzip2 -dc"@' \
    -e 's@PRG="xz -dc"@PRG="xz -T0 -dc"@' \
    -e 's@PRG="zstd -dc"@PRG="zstd -T0 -dc"@' \
    -e 's@gzip $DECOMP -v %f@pigz $DECOMP -v %f@' \
    -e 's@gzip $DECOMP -v "$i"@pigz $DECOMP -v "$i"@' \
    -e 's@bzip2 $DECOMP -v %f@pbzip2 $DECOMP -v %f@' \
    -e 's@bzip2 $DECOMP -v "$i"@pbzip2 $DECOMP -v "$i"@' \
    -e 's@set gzip -cd@set pigz -cd@' \
    -e 's@set gzip -dc@set pigz -dc@' \
    -e 's@set bunzip2 -c@set pbzip2 -dc@' \
    ~/.config/mc/mc.menu

ok "mc.menu installed"

# ── archive.sh: fix gz bug + parallel decompress ─────────────────────────────

info "Installing archive.sh..."
cp /usr/lib/mc/ext.d/archive.sh ~/.local/share/mc/ext.d/archive.sh

sed -i \
    -e 's@gzip -dc "${MC_EXT_FILENAME}" 2>/dev/null@pigz -dc "${MC_EXT_FILENAME}" 2>/dev/null@g' \
    -e 's@gz -dc "${MC_EXT_FILENAME}" | ${pager}@pigz -dc "${MC_EXT_FILENAME}" | ${pager}@' \
    -e 's@bzip2 -dc "${MC_EXT_FILENAME}" 2>/dev/null@pbzip2 -dc "${MC_EXT_FILENAME}" 2>/dev/null@g' \
    -e 's@bzip2 -dc "${MC_EXT_FILENAME}" | ${pager}@pbzip2 -dc "${MC_EXT_FILENAME}" | ${pager}@' \
    ~/.local/share/mc/ext.d/archive.sh

ok "archive.sh installed"

# ── mc.ext: point to local archive.sh ────────────────────────────────────────

info "Installing mc.ext..."
sed "s|/usr/lib/mc/ext\.d/archive\.sh|${HOME}/.local/share/mc/ext.d/archive.sh|g" \
    /etc/mc/mc.ext > ~/.config/mc/mc.ext

ok "mc.ext installed"

# ── verify ────────────────────────────────────────────────────────────────────

check() {
    local file=$1 pattern=$2 label=$3
    grep -q "$pattern" "$file" \
        && ok "  $label" \
        || warn "  $label — not found, pattern may differ in this mc version"
}

echo
info "Verifying changes..."
check ~/.config/mc/mc.menu 'pigz'     'mc.menu: pigz'
check ~/.config/mc/mc.menu 'pbzip2'   'mc.menu: pbzip2'
check ~/.config/mc/mc.menu 'xz -T0'   'mc.menu: xz -T0'
check ~/.config/mc/mc.menu 'zstd -T0' 'mc.menu: zstd -T0'
check ~/.local/share/mc/ext.d/archive.sh 'pigz'   'archive.sh: pigz'
check ~/.local/share/mc/ext.d/archive.sh 'pbzip2' 'archive.sh: pbzip2'
! grep -q ' gz -dc ' ~/.local/share/mc/ext.d/archive.sh \
    && ok "  archive.sh: gz -dc bug fixed" \
    || warn "  archive.sh: gz -dc bug may still be present"
check ~/.config/mc/mc.ext "${HOME}/.local/share/mc/ext.d/archive.sh" \
    'mc.ext: local archive.sh path'

echo
ok "Done. Restart mc to apply all changes."
