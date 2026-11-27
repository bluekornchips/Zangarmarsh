#!/usr/bin/env bash
#
# Path and AppImage validation helpers for Auras
#

# Validate one path segment for desktop file stems
#
# Inputs:
# - $1 token, single desktop stem without slashes
# - $2 context label for error messages
#
# Returns:
# - 0 when the token is safe to use as one filesystem segment
# - 1 when empty, includes slashes or control characters, or is . or ..
validate_app_name_segment() {
	local token="$1"
	local ctx="${2:-validate_app_name_segment}"

	if [[ -z "${token}" ]]; then
		echo "${ctx}:: name must be non-empty" >&2
		return 1
	fi

	if [[ "${token}" == *"/"* ]]; then
		echo "${ctx}:: name must be one segment without slashes, got: ${token}" >&2
		return 1
	fi

	if [[ "${token}" == "." || "${token}" == ".." ]]; then
		echo "${ctx}:: name must not be . or .." >&2
		return 1
	fi

	if [[ "${token}" =~ [[:cntrl:]] ]]; then
		echo "${ctx}:: name must not contain control characters" >&2
		return 1
	fi

	return 0
}

# Resolve an AppImage path to an absolute path
#
# Inputs:
# - $1 appimage_path, path to an AppImage
# - $2 context label for error messages
#
# Outputs:
# - Absolute AppImage path on stdout
#
# Returns:
# - 0 when the directory can be resolved
# - 1 when the path is empty or its directory does not exist
resolve_appimage_path() {
	local appimage_path="$1"
	local ctx="${2:-resolve_appimage_path}"

	if [[ -z "${appimage_path}" ]]; then
		echo "${ctx}:: AppImage path is required" >&2
		return 1
	fi

	local appimage_dir="${appimage_path%/*}"
	local appimage_name="${appimage_path##*/}"

	if [[ -z "${appimage_dir}" ]]; then
		appimage_dir="/"
	elif [[ "${appimage_dir}" == "${appimage_path}" ]]; then
		appimage_dir="."
	fi

	local resolved_dir
	if ! resolved_dir="$(cd "${appimage_dir}" && pwd -P)"; then
		echo "${ctx}:: AppImage directory does not exist: ${appimage_dir}" >&2
		return 1
	fi

	echo "${resolved_dir%/}/${appimage_name}"

	return 0
}

# Validate the AppImage path supplied to --buff
#
# Inputs:
# - $1 appimage_path, expected absolute path to an AppImage
# - $2 context label for error messages
#
# Returns:
# - 0 when the path is an absolute, executable AppImage file
# - 1 when the path is invalid or not usable
validate_appimage_path() {
	local appimage_path="$1"
	local ctx="${2:-validate_appimage_path}"

	if [[ -z "${appimage_path}" ]]; then
		echo "${ctx}:: AppImage path is required" >&2
		return 1
	fi

	if [[ "${appimage_path}" != /* ]]; then
		echo "${ctx}:: AppImage path must be absolute: ${appimage_path}" >&2
		return 1
	fi

	if [[ "${appimage_path}" =~ [[:cntrl:]] ]]; then
		echo "${ctx}:: AppImage path must not contain control characters" >&2
		return 1
	fi

	if [[ "${appimage_path}" == *\"* || "${appimage_path}" == *%* ]]; then
		echo "${ctx}:: AppImage path must not contain a quote or percent sign" >&2
		return 1
	fi

	if [[ "${appimage_path}" == *\$* ]]; then
		echo "${ctx}:: AppImage path must not contain a dollar sign" >&2
		return 1
	fi

	if [[ "${appimage_path}" == *\`* ]]; then
		echo "${ctx}:: AppImage path must not contain a backtick" >&2
		return 1
	fi

	if [[ "${appimage_path}" == *\\* ]]; then
		echo "${ctx}:: AppImage path must not contain a backslash" >&2
		return 1
	fi

	if [[ "${appimage_path}" != *.AppImage && "${appimage_path}" != *.appimage ]]; then
		echo "${ctx}:: AppImage path must end with .AppImage or .appimage: ${appimage_path}" >&2
		return 1
	fi

	if [[ ! -f "${appimage_path}" ]]; then
		echo "${ctx}:: AppImage file does not exist: ${appimage_path}" >&2
		return 1
	fi

	if [[ ! -r "${appimage_path}" ]]; then
		echo "${ctx}:: AppImage file is not readable: ${appimage_path}" >&2
		return 1
	fi

	if [[ ! -x "${appimage_path}" ]]; then
		echo "${ctx}:: AppImage file is not executable: ${appimage_path}" >&2
		return 1
	fi

	return 0
}

# Build the bin symlink path for one application stem
#
# Inputs:
# - $1 app_stem, command name without path segments
#
# Outputs:
# - Absolute bin symlink path on stdout
#
# Returns:
# - 0 on success
# - 1 if HOME is unset or stem validation fails
bin_link_path() {
	local app_stem="$1"

	validate_app_name_segment "${app_stem}" "bin_link_path" || return 1

	if [[ -z "${HOME:-}" ]]; then
		echo "bin_link_path:: HOME is not set" >&2
		return 1
	fi

	echo "${HOME}/.local/bin/${app_stem}"

	return 0
}

# Resolve the desktop file path for one application stem
#
# Inputs:
# - $1 app_stem, desktop file stem without extension
#
# Outputs:
# - Absolute desktop file path on stdout
#
# Returns:
# - 0 on success
# - 1 when HOME is unset or stem validation fails
desktop_path_for_stem() {
	local app_stem="$1"

	validate_app_name_segment "${app_stem}" "desktop_path_for_stem" || return 1

	if [[ -z "${HOME:-}" ]]; then
		echo "desktop_path_for_stem:: HOME is not set" >&2
		return 1
	fi

	echo "${HOME}/.local/share/applications/${app_stem}.desktop"

	return 0
}
