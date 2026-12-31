#!/usr/bin/env bash
# Dotfiles repo that pre-rices a fresh machine: clone, run ./setup.sh, done.
# Linux gets the full Wayland rice, macOS the shell environment.
# Safe to re-run: existing configs and checkouts are left alone.
set -euo pipefail

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export REPO_ROOT

# shellcheck source=lib/common.sh
. "$REPO_ROOT/lib/common.sh"
# shellcheck source=lib/packages.sh
. "$REPO_ROOT/lib/packages.sh"
# shellcheck source=lib/suckless.sh
. "$REPO_ROOT/lib/suckless.sh"
# shellcheck source=lib/session.sh
. "$REPO_ROOT/lib/session.sh"
# shellcheck source=lib/dotfiles.sh
. "$REPO_ROOT/lib/dotfiles.sh"
# shellcheck source=lib/github.sh
. "$REPO_ROOT/lib/github.sh"

MODE=full

usage() {
	cat <<'EOF'
usage: ./setup.sh [--full | --shell-only]
  --full        install the whole rice (default)
  --shell-only  servers: only shell tools + starship/omz/zsh configs
EOF
}

# Ask which mode to run, unless --full or --shell-only was given.
# Non-interactive runs (no tty on stdin) take the full setup.
ask_mode() {
	case "${1:-}" in
	--full) MODE=full; return 0 ;;
	--shell-only | --shell) MODE=shell; return 0 ;;
	-h | --help) usage; exit 0 ;;
	'') ;;
	*) usage >&2; die "unknown option: $1" ;;
	esac
	if [ ! -t 0 ]; then
		MODE=full
		return 0
	fi
	printf '\n%sWhich setup?%s\n' "$B" "$Z"
	printf '  1) full        packages, rice (dwl/Ly/etc.), dotfiles, gh\n'
	printf '  2) shell-only  servers: shell tools + starship/omz/zsh configs only\n'
	printf 'Choice [1]: '
	local answer=
	read -r answer || true
	case $answer in
	2 | s | S | shell | shell-only) MODE=shell ;;
	*) MODE=full ;;
	esac
}

summary() {
	info "done"
}

main() {
	ask_mode "${1:-}"
	banner
	detect_platform
	require_sudo

	if [ "$MODE" = shell ]; then
		info "mode: shell-only (server)"
		pkg_sync
		ensure_homebrew # macOS: brew is the package manager
		install_shell_pkgs
		install_shell_dotfiles
		summary
		return 0
	fi

	ensure_homebrew # macOS: brew is the package manager
	pkg_sync

	# dev tools first: a browser that has to come from the AUR is built with
	# git + makepkg (base-devel). Still long before `gh auth login --web` below,
	# which is what actually needs the browser.
	install_dev_tools
	ensure_browser
	install_rice_tools
	install_nerd_font
	install_vscodium

	if [ "$PLATFORM" = linux ] && [ "$RICE_SUPPORTED" = 1 ]; then
		install_wayland_pkgs
		# before dwl: its session file must never point at a wrapper that is not
		# on disk yet
		install_session_scripts
		build_suckless
		install_wayland_session
	elif [ "$PLATFORM" = linux ]; then
		warn "skipping the Wayland rice: $DISTRO ($PM_FAMILY) has no writable /usr/local and no init unit layout to hook Ly into"
	else
		info "macOS: skipping dwl/dwlb/st-wl and Ly (Wayland-only stack)"
	fi

	install_dotfiles
	github_setup
	summary
}

main "$@"
