# mc-setup

Configures Midnight Commander to use parallel/multi-threaded compression tools and disables two settings that make operations on large directories very slow.

## What it does

**Installs:**
- `pigz` — parallel gzip (uses all CPU cores)
- `pbzip2` — parallel bzip2 (uses all CPU cores)

**Replaces single-threaded tools in MC menus and handlers:**

| Format | Before | After |
|--------|--------|-------|
| `.tar.gz` / `.gz` | `gzip` | `pigz` |
| `.tar.bz2` / `.bz2` | `bzip2` / `bunzip2` | `pbzip2` |
| `.tar.xz` | `xz` | `xz -T0` |
| `.tar.zst` | `zstd` | `zstd -T0` |

**Also fixes** an upstream bug in `/usr/lib/mc/ext.d/archive.sh` where the gz open action calls `gz -dc` (non-existent command) instead of `gzip -dc`.

**Disables two slow MC settings in `~/.config/mc/ini`:**
- `file_op_compute_totals` — MC recursively scans the entire directory tree before starting any file operation just to show accurate totals in the progress bar. Causes a long freeze before compress/extract begins on large directories.
- `use_file_to_guess_type` — MC runs the `file` command on every entry in the panel to match content-based rules in `mc.ext`. Slows down panel rendering in large directories. File extension matching still works.

All changes are written to user-local paths (`~/.config/mc`, `~/.local/share/mc`) so system package upgrades won't revert them.

## Usage

```bash
git clone https://github.com/Z6543/mc-setup
cd mc-setup
bash mc-setup.sh
```

Restart mc after running the script.

If mc has never been launched on the machine, the ini file won't exist yet. The script will warn you — run mc once to generate it, then run the script again.

## Requirements

- Debian/Ubuntu (uses `apt`)
- mc installed (`sudo apt install mc`)
- `gh` or `git` not required on target machines
