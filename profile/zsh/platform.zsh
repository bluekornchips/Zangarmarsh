#!/usr/bin/env zsh
#
# Zsh-only PATH and display aliases. Detection lives in tools/lib/platform.sh.
#

if [[ -z "${PLATFORM_OS:-}" ]]; then
	source "${ZANGARMARSH_ROOT}/tools/lib/platform.sh" || return 1
	apply_platform_env || return 1
fi

# Prepend each existing bin directory. typeset -U path drops duplicates, and
# Homebrew ends up first because it is listed last among the prepended dirs.
typeset -gU path
path=(/opt/homebrew/bin(N-/) /usr/local/bin(N-/) /usr/local/sbin(N-/) "${path[@]}")

case "${PLATFORM_OS}" in
macos)
	if command -v gls >/dev/null 2>&1; then
		alias ls='gls --color=auto'
	fi
	;;
linux)
	if [[ -x /usr/bin/dircolors ]]; then
		alias ls='ls --color=auto'
		alias grep='grep --color=auto'
	fi
	;;
esac

return 0
