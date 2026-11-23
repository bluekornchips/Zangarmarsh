#!/usr/bin/env bats
#
# Tests for buff.sh install path functions and buff CLI mode
#

# Resolve the auras script path for this file
#
# Side Effects:
# - Sets GIT_ROOT and exports SCRIPT
#
# Returns:
# - 0 on success
# - 1 when git or the repo fixtures cannot be loaded
setup_file() {
	GIT_ROOT="$(git rev-parse --show-toplevel)" || return 1
	source "${GIT_ROOT}/tests/fixtures.sh" || return 1

	SCRIPT="${ZANGARMARSH_ROOT}/tools/auras/auras.sh"
	export SCRIPT

	return 0
}

# Load auras fixtures and isolate HOME for one buff test
#
# Side Effects:
# - Sources tools/auras/tests/fixtures.sh and runs auras_test_setup
#
# Returns:
# - 0 on success
setup() {
	source "$(dirname "${BATS_TEST_FILENAME}")/fixtures.sh"
	auras_test_setup

	return 0
}

# Restore HOME after one buff test
#
# Side Effects:
# - Runs auras_home_teardown
#
# Returns:
# - 0 always
teardown() {
	auras_home_teardown
	return 0
}

# Create an executable AppImage fixture under AURAS_TEST_HOME
#
# Inputs:
# - $1 stem, optional AppImage basename without extension, default demoapp
#
# Side Effects:
# - Sets and exports APPIMAGE_APPDIR and APPIMAGE_PATH
#
# Returns:
# - 0 on success
setup_appimage_fixture() {
	local stem="${1:-demoapp}"

	APPIMAGE_APPDIR="${AURAS_TEST_HOME}/apps"
	make_appimage "${APPIMAGE_APPDIR}" "${stem}.AppImage"
	APPIMAGE_PATH="${APPIMAGE_APPDIR}/${stem}.AppImage"
	export APPIMAGE_APPDIR APPIMAGE_PATH

	return 0
}

@test "ensure_desktop_entry_writable:: refuses unmanaged existing desktop file" {
	mkdir -p "${HOME}/.local/share/applications"
	: >"${HOME}/.local/share/applications/demoapp.desktop"

	run ensure_desktop_entry_writable "${HOME}/.local/share/applications/demoapp.desktop"
	[[ "$status" -eq 1 ]]

	grep -q "ensure_desktop_entry_writable:: refusing to overwrite unmanaged desktop file" <<<"$output"
}

@test "write_application_desktop:: writes managed desktop entry with expected fields" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"

	run write_application_desktop "demoapp" "${appimage}"
	[[ "$status" -eq 0 ]]

	[[ -f "${HOME}/.local/share/applications/demoapp.desktop" ]]
	grep -q '^Name=demoapp$' "${HOME}/.local/share/applications/demoapp.desktop"
	grep -q "Exec=\"${appimage}\" %u" "${HOME}/.local/share/applications/demoapp.desktop"
	grep -q '^Terminal=false$' "${HOME}/.local/share/applications/demoapp.desktop"
	grep -q '^X-Auras-Managed=true$' "${HOME}/.local/share/applications/demoapp.desktop"
	grep -q '^X-Auras-Version=1$' "${HOME}/.local/share/applications/demoapp.desktop"
}

@test "write_application_desktop:: rejects relative AppImage path" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="apps/demoapp.AppImage"

	cd "${AURAS_TEST_HOME}"

	run write_application_desktop "demoapp" "${appimage}"
	[[ "$status" -eq 1 ]]

	grep -q "write_application_desktop:: AppImage path must be absolute" <<<"$output"
}

@test "write_application_desktop:: overwrites existing Auras-managed desktop file" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"
	make_managed_desktop "demoapp" || return 1

	run write_application_desktop "demoapp" "${appimage}"
	[[ "$status" -eq 0 ]]

	grep -q "Exec=\"${appimage}\" %u" "${HOME}/.local/share/applications/demoapp.desktop"
}

@test "write_application_desktop:: refuses to overwrite unmanaged desktop file" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"
	mkdir -p "${HOME}/.local/share/applications"
	: >"${HOME}/.local/share/applications/demoapp.desktop"

	run write_application_desktop "demoapp" "${appimage}"
	[[ "$status" -eq 1 ]]

	grep -q "ensure_desktop_entry_writable:: refusing to overwrite unmanaged desktop file" <<<"$output"
}

@test "write_application_desktop:: rejects stem containing slash" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"

	run write_application_desktop "evil/name" "${appimage}"
	[[ "$status" -eq 1 ]]

	grep -q "desktop_path_for_stem:: name must be one segment without slashes" <<<"$output"
}

@test "bin_link_dir:: echoes bin path under HOME" {

	run bin_link_dir
	[[ "$status" -eq 0 ]]
	[[ "$output" == "${HOME}/.local/bin" ]]
}

@test "ensure_bin_link_writable:: accepts an unmanaged symlink that targets the AppImage" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"
	mkdir -p "${HOME}/.local/bin"
	ln -s "${appimage}" "${HOME}/.local/bin/demoapp"
	local link_path
	link_path="$(bin_link_path "demoapp")"

	run ensure_bin_link_writable "${link_path}" "${appimage}" "demoapp"
	[[ "$status" -eq 0 ]]
}

@test "ensure_bin_link_writable:: refuses unmanaged existing regular file" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"
	mkdir -p "${HOME}/.local/bin"
	: >"${HOME}/.local/bin/demoapp"
	local link_path
	link_path="$(bin_link_path "demoapp")"

	run ensure_bin_link_writable "${link_path}" "${appimage}" "demoapp"
	[[ "$status" -eq 1 ]]

	grep -q "ensure_bin_link_writable:: refusing to overwrite unmanaged bin path" <<<"$output"
}

@test "buff_launcher:: writes desktop entry and bin symlink" {
	setup_appimage_fixture "demoapp" || return 1

	run buff_launcher "demoapp" "${APPIMAGE_PATH}"
	[[ "$status" -eq 0 ]]

	grep -q "Exec=\"${APPIMAGE_PATH}\" %u" "${HOME}/.local/share/applications/demoapp.desktop"
	[[ "$(readlink "${HOME}/.local/bin/demoapp")" == "${APPIMAGE_PATH}" ]]
}

@test "buff_main:: resolves a relative AppImage path" {
	setup_appimage_fixture "demoapp" || return 1

	cd "${AURAS_TEST_HOME}"

	run buff_main "demoapp" "apps/demoapp.AppImage"
	[[ "$status" -eq 0 ]]

	grep -q "Exec=\"${APPIMAGE_PATH}\" %u" "${HOME}/.local/share/applications/demoapp.desktop"
	[[ "$(readlink "${HOME}/.local/bin/demoapp")" == "${APPIMAGE_PATH}" ]]
}

@test "buff_launcher:: a rerun repairs the bin link after a failed link" {
	setup_appimage_fixture "demoapp" || return 1
	mkdir -p "${HOME}/.local/bin"
	chmod 555 "${HOME}/.local/bin"

	run buff_launcher "demoapp" "${APPIMAGE_PATH}"
	chmod 755 "${HOME}/.local/bin"
	[[ "$status" -eq 1 ]]
	grep -q "buff_launcher:: failed to write bin link" <<<"$output"

	run buff_launcher "demoapp" "${APPIMAGE_PATH}"
	[[ "$status" -eq 0 ]]
	[[ "$(readlink "${HOME}/.local/bin/demoapp")" == "${APPIMAGE_PATH}" ]]
}

@test "buff_launcher:: does not overwrite unmanaged bin file or write desktop" {
	setup_appimage_fixture "demoapp" || return 1
	mkdir -p "${HOME}/.local/bin"
	printf 'keep-me\n' >"${HOME}/.local/bin/demoapp"

	run buff_launcher "demoapp" "${APPIMAGE_PATH}"
	[[ "$status" -eq 1 ]]

	[[ "$(cat "${HOME}/.local/bin/demoapp")" == "keep-me" ]]
	[[ ! -f "${HOME}/.local/share/applications/demoapp.desktop" ]]
	grep -q "ensure_bin_link_writable:: refusing to overwrite unmanaged bin path" <<<"$output"
}

@test "buff_main:: does not overwrite unmanaged bin file or write desktop" {
	setup_appimage_fixture "demoapp" || return 1
	mkdir -p "${HOME}/.local/bin"
	printf 'keep-me\n' >"${HOME}/.local/bin/demoapp"

	run buff_main "demoapp" "${APPIMAGE_PATH}"
	[[ "$status" -eq 1 ]]

	[[ "$(cat "${HOME}/.local/bin/demoapp")" == "keep-me" ]]
	[[ ! -f "${HOME}/.local/share/applications/demoapp.desktop" ]]
	grep -q "ensure_bin_link_writable:: refusing to overwrite unmanaged bin path" <<<"$output"
}

@test "buff_main:: AppImage path with a space can be buffed and debuffed" {
	local appdir="${AURAS_TEST_HOME}/my apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"

	run buff_main "demoapp" "${appimage}"
	[[ "$status" -eq 0 ]]

	grep -q "Exec=\"${appimage}\" %u" "${HOME}/.local/share/applications/demoapp.desktop"
	[[ "$(readlink "${HOME}/.local/bin/demoapp")" == "${appimage}" ]]

	run debuff_appimage "demoapp"
	[[ "$status" -eq 0 ]]

	[[ ! -f "${HOME}/.local/share/applications/demoapp.desktop" ]]
	[[ ! -e "${HOME}/.local/bin/demoapp" ]]
}

@test "main:: buff mode requires name" {
	run bash "$SCRIPT" --buff
	[[ "$status" -eq 1 ]]

	grep -q "main:: --buff requires NAME" <<<"$output"
}

@test "main:: buff mode requires --appimage" {
	run bash "$SCRIPT" --buff demoapp
	[[ "$status" -eq 1 ]]

	grep -q "main:: --buff requires --appimage PATH" <<<"$output"
}

@test "main:: rejects legacy positional buff form" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"

	run bash "$SCRIPT" --buff "${appimage}" demoapp
	[[ "$status" -eq 1 ]]

	grep -q "main:: Unknown option" <<<"$output"
}

@test "main:: buff accepts flags in any order" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"

	run bash "$SCRIPT" --appimage "${appimage}" --buff demoapp
	[[ "$status" -eq 0 ]]

	[[ -f "${HOME}/.local/share/applications/demoapp.desktop" ]]
	[[ "$(readlink "${HOME}/.local/bin/demoapp")" == "${appimage}" ]]
}
