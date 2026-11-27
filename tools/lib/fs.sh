#!/usr/bin/env bash
#
# Atomic file writes, symlink updates, and owned-path checks
#

# Create a directory when dry_run is not true
#
# Inputs:
# - $1 dir_path, directory to create
# - $2 label, prefix for error messages
# - $3 dry_run, optional true or false, default false
#
# Side Effects:
# - Creates dir_path via mkdir -p when dry_run is not true
#
# Returns:
# - 0 on success or dry-run
# - 1 when mkdir fails
ensure_dir() {
	local dir_path="$1"
	local label="${2:-ensure_dir}"
	local dry_run="${3:-false}"

	[[ "${dry_run}" == "true" ]] && return 0

	if [[ ! -d "${dir_path}" ]] && ! mkdir -p "${dir_path}"; then
		echo "${label}:: Failed to create directory: ${dir_path}" >&2
		return 1
	fi

	return 0
}

# Write content from a source file or stdin over dest when contents differ
#
# Inputs:
# - $1 dest, destination path
# - $2 source, optional source file; when empty, read content from stdin
# - $3 label, prefix for error messages
# - $4 dry_run, optional true or false, default false
#
# Side Effects:
# - Sets WRITE_ATOMIC_OUTCOME to unchanged, created, updated, dry-run, or error
# - Replaces dest via a same-directory temp file and mv -f when content differs
#
# Notes:
# - Callers that must preserve a symlink dest resolve it before calling
#
# Returns:
# - 0 on success, including dry-run and unchanged
# - 1 when the parent cannot be prepared or the write fails
# WRITE_ATOMIC_OUTCOME is read by callers such as install_dejavu_font.
# shellcheck disable=SC2034
write_atomic() {
	local dest="$1"
	local source="${2:-}"
	local label="${3:-write_atomic}"
	local dry_run="${4:-false}"

	WRITE_ATOMIC_OUTCOME="error"

	local parent
	parent="$(dirname "${dest}")"

	local display_path="${dest}"
	local display_dir
	if display_dir="$(cd "${parent}" 2>/dev/null && pwd -P)"; then
		display_path="${display_dir}/$(basename "${dest}")"
	fi

	if [[ "${dry_run}" == "true" ]]; then
		echo "Would write: ${display_path}"
		WRITE_ATOMIC_OUTCOME="dry-run"
		return 0
	fi

	ensure_dir "${parent}" "${label}" "${dry_run}" || return 1

	local temp
	temp="$(mktemp "${parent}/.zangarmarsh.XXXXXX")" || {
		echo "${label}:: Failed to create temporary file for ${display_path}" >&2
		return 1
	}

	if ! chmod 0600 "${temp}"; then
		rm -f -- "${temp}"
		echo "${label}:: Failed to harden temporary file for ${display_path}" >&2
		return 1
	fi

	if [[ -n "${source}" ]]; then
		if ! cp "${source}" "${temp}"; then
			rm -f -- "${temp}"
			echo "${label}:: Failed to stage ${source} for ${display_path}" >&2
			return 1
		fi
	else
		if ! cat >"${temp}"; then
			rm -f -- "${temp}"
			echo "${label}:: Failed to stage content for ${display_path}" >&2
			return 1
		fi
	fi

	if [[ -f "${dest}" ]] && cmp -s "${temp}" "${dest}"; then
		rm -f -- "${temp}"
		echo "No changes: ${display_path}"
		WRITE_ATOMIC_OUTCOME="unchanged"
		return 0
	fi

	local mode_ref=""
	if [[ -f "${dest}" ]]; then
		mode_ref="${dest}"
	elif [[ -n "${source}" && -f "${source}" ]]; then
		mode_ref="${source}"
	fi

	local mode=""
	if [[ -n "${mode_ref}" ]]; then
		mode="$(stat -c '%a' "${mode_ref}" 2>/dev/null || stat -f '%OLp' "${mode_ref}" 2>/dev/null || true)"
		[[ -n "${mode}" ]] && chmod "${mode}" "${temp}" 2>/dev/null || true
	fi

	local existed=0
	[[ -e "${dest}" || -L "${dest}" ]] && existed=1

	if ! mv -f "${temp}" "${dest}"; then
		rm -f -- "${temp}"
		echo "${label}:: Failed to write ${display_path}" >&2
		return 1
	fi

	if ((existed == 1)); then
		echo "Updated: ${display_path}"
		WRITE_ATOMIC_OUTCOME="updated"
	else
		echo "Created: ${display_path}"
		WRITE_ATOMIC_OUTCOME="created"
	fi

	return 0
}

# Create or replace a symlink with ln -sfn
#
# Inputs:
# - $1 link_path, symlink path to create
# - $2 target, symlink target
# - $3 label, prefix for error messages
#
# Side Effects:
# - Creates or replaces link_path via ln -sfn and writes status to stdout
#
# Returns:
# - 0 on success
# - 1 when the parent cannot be prepared or ln fails
link_atomic() {
	local link_path="$1"
	local target="$2"
	local label="${3:-link_atomic}"

	local parent
	parent="$(dirname "${link_path}")"

	ensure_dir "${parent}" "${label}" || return 1

	if [[ -L "${link_path}" ]]; then
		local current
		current="$(readlink "${link_path}" 2>/dev/null || true)"
		if [[ "${current}" == "${target}" ]]; then
			echo "No changes: ${link_path}"
			return 0
		fi
	fi

	if ! ln -sfn "${target}" "${link_path}"; then
		echo "${label}:: Failed to link ${link_path} -> ${target}" >&2
		return 1
	fi

	echo "Linked: ${link_path} -> ${target}"

	return 0
}

# Validate that a path is an absolute child of an allowed root
#
# Inputs:
# - $1 path, absolute path to check
# - $2 allowed_root, absolute directory the path must equal or sit under
# - $3 label, prefix for error messages
#
# Reads environment:
# - HOME, always required; path must equal HOME or sit under HOME
#
# Returns:
# - 0 when the path is absolute, has no traversal, no trailing slash, no symlink
#   component below HOME, equals or sits under allowed_root, and equals or sits
#   under HOME
# - 1 otherwise
owned_path() {
	local path="$1"
	local allowed_root="$2"
	local label="${3:-owned_path}"

	if [[ -z "${HOME:-}" ]]; then
		echo "${label}:: HOME is required" >&2
		return 1
	fi

	if [[ -z "${path}" || "${path}" != /* ]]; then
		echo "${label}:: absolute path is required" >&2
		return 1
	fi

	if [[ -z "${allowed_root}" || "${allowed_root}" != /* ]]; then
		echo "${label}:: absolute allowed root is required" >&2
		return 1
	fi

	if [[ "${path}" == */ ]]; then
		echo "${label}:: trailing slash is not allowed" >&2
		return 1
	fi

	case "${path}" in
	*"/../"* | *"/./"* | */.. | */.)
		echo "${label}:: path traversal is not allowed" >&2
		return 1
		;;
	esac

	case "${path}" in
	"${allowed_root}" | "${allowed_root}"/*) ;;
	*)
		echo "${label}:: path must be under ${allowed_root}" >&2
		return 1
		;;
	esac

	if [[ "${path}" != "${HOME}" && "${path}" != "${HOME}/"* ]]; then
		echo "${label}:: path must be below ${HOME}" >&2
		return 1
	fi

	local base="${HOME}"
	if [[ -d "${base}" || -L "${base}" ]]; then
		base="$(cd "${base}" && pwd -P)" || {
			echo "${label}:: cannot resolve HOME" >&2
			return 1
		}
	fi

	local rest="${path#"${HOME}"}"
	rest="${rest#/}"
	local cursor="${base}"
	local remaining="${rest}"
	local component
	while [[ -n "${remaining}" ]]; do
		component="${remaining%%/*}"
		if [[ "${remaining}" == */* ]]; then
			remaining="${remaining#*/}"
		else
			remaining=""
		fi

		if [[ -z "${component}" || "${component}" == "." || "${component}" == ".." ]]; then
			echo "${label}:: path traversal is not allowed" >&2
			return 1
		fi

		cursor="${cursor}/${component}"
		if [[ -L "${cursor}" ]]; then
			echo "${label}:: refusing symlink: ${cursor}" >&2
			return 1
		fi

		[[ -e "${cursor}" ]] || return 0
	done

	return 0
}
