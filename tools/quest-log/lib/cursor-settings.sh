#!/usr/bin/env bash
#
# Cursor user settings path and overwrite helpers for quest-log
#

source "${ZANGARMARSH_ROOT}/tools/lib/platform.sh" || return 1
source "${ZANGARMARSH_ROOT}/tools/lib/fs.sh" || return 1

# Resolve the host Cursor user settings path
#
# Reads environment:
# - HOME
#
# Outputs:
# - Absolute settings.json path on stdout
#
# Returns:
# - 0 on success
# - 1 when HOME is empty or platform detection fails
cursor_user_settings_path() {
	if [[ -z "${HOME:-}" ]]; then
		echo "cursor_user_settings_path:: HOME is required" >&2
		return 1
	fi

	# Detect for this call only. Do not reuse sticky PLATFORM from the profile;
	# settings path must follow the host OS seen now.
	local platform_os
	platform_os="$(detect_platform_os)" || return 1

	if [[ "${platform_os}" == "macos" ]]; then
		printf '%s\n' "${HOME}/Library/Application Support/Cursor/User/settings.json"
	else
		printf '%s\n' "${HOME}/.config/Cursor/User/settings.json"
	fi

	return 0
}

# Write the tracked Cursor settings template over the host Cursor user settings
#
# Reads environment:
# - ZANGARMARSH_ROOT, template at tools/vscode/settings.json
# - HOME, used to resolve the settings path
# - DRY_RUN, when true report without writing
#
# Side Effects:
# - Replaces the host Cursor User/settings.json when its content differs
#
# Returns:
# - 0 on success, including dry-run and unchanged content
# - 1 when the template cannot be read or the write fails
sync_cursor_user_settings() {
	local settings_file
	settings_file="$(cursor_user_settings_path)" || return 1

	local template="${ZANGARMARSH_ROOT}/tools/vscode/settings.json"
	if [[ ! -f "${template}" ]]; then
		echo "sync_cursor_user_settings:: template not found: ${template}" >&2
		return 1
	fi

	if [[ "${DRY_RUN:-false}" != "true" && -f "${settings_file}" ]]; then
		local diff_args=(-u)
		if diff -u --color=always /dev/null /dev/null >/dev/null 2>&1; then
			diff_args+=(--color=always)
		fi

		diff "${diff_args[@]}" "${settings_file}" "${template}" >/dev/null 2>&1 || true
	fi

	write_atomic "${settings_file}" "${template}" "sync_cursor_user_settings" || return 1

	return 0
}
