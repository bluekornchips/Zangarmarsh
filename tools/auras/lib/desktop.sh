#!/usr/bin/env bash
#
# Desktop entry inspection helpers for Auras
#

# Check whether a desktop entry is managed by this version of Auras
#
# Inputs:
# - $1 desktop_path, desktop file to inspect
#
# Returns:
# - 0 when the file has current Auras management markers
# - 1 otherwise
desktop_entry_is_auras_managed() {
	local desktop_path="$1"

	[[ -z "${desktop_path}" || ! -f "${desktop_path}" ]] && return 1

	grep -Fxq "${AURAS_MANAGED_KEY}" "${desktop_path}" || return 1

	grep -Fxq "${AURAS_VERSION_KEY}" "${desktop_path}" || return 1

	return 0
}

# Read Exec= target from a desktop file
#
# Inputs:
# - $1 desktop_path, desktop file to read
#
# Outputs:
# - AppImage path from Exec= on stdout
#
# Returns:
# - 0 on success
# - 1 when Exec= is missing, empty, or not a quoted path with %u
desktop_entry_exec_path() {
	local desktop_path="$1"

	if [[ -z "${desktop_path}" || ! -f "${desktop_path}" ]]; then
		echo "desktop_entry_exec_path:: desktop_path is required" >&2
		return 1
	fi

	local exec_line
	exec_line="$(grep -m 1 -E '^Exec=' "${desktop_path}")"

	if [[ -z "${exec_line}" ]]; then
		echo "desktop_entry_exec_path:: Exec= is missing in ${desktop_path}" >&2
		return 1
	fi

	local exec_path="${exec_line#Exec=}"
	if [[ ! "${exec_path}" =~ ^\"[^\"]+\"\ %u$ ]]; then
		echo "desktop_entry_exec_path:: could not parse Exec= in ${desktop_path}" >&2
		return 1
	fi

	exec_path="${exec_path#\"}"
	exec_path="${exec_path%\" %u}"

	if [[ -z "${exec_path}" ]]; then
		echo "desktop_entry_exec_path:: Exec= path is empty in ${desktop_path}" >&2
		return 1
	fi

	if [[ "${exec_path}" == *$'\t'* ]]; then
		echo "desktop_entry_exec_path:: could not parse Exec= in ${desktop_path}" >&2
		return 1
	fi

	echo "${exec_path}"

	return 0
}
