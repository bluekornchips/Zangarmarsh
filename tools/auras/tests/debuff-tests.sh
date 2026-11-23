#!/usr/bin/env bats
#
# Tests for debuff.sh removal functions and debuff CLI mode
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

# Load auras fixtures and isolate HOME for one debuff test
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

# Restore HOME after one debuff test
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

@test "debuff_appimage:: removes an Auras-managed desktop file" {
	make_managed_desktop "demoapp" || return 1

	run debuff_appimage "demoapp"
	[[ "$status" -eq 0 ]]

	[[ ! -f "${HOME}/.local/share/applications/demoapp.desktop" ]]
}

@test "debuff_appimage:: removes matching managed bin symlink" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"
	make_managed_desktop "demoapp" "${appimage}" || return 1
	make_managed_bin_link "demoapp" "${appimage}" || return 1

	run debuff_appimage "demoapp"
	[[ "$status" -eq 0 ]]

	[[ ! -f "${HOME}/.local/share/applications/demoapp.desktop" ]]
	[[ ! -e "${HOME}/.local/bin/demoapp" ]]
}

@test "debuff_appimage:: fails when bin symlink target does not match desktop Exec" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"
	make_managed_desktop "demoapp" "${appimage}" || return 1
	make_managed_bin_link "demoapp" "/tmp/other.AppImage" || return 1

	run debuff_appimage "demoapp"
	[[ "$status" -eq 1 ]]

	[[ -f "${HOME}/.local/share/applications/demoapp.desktop" ]]
	[[ -L "${HOME}/.local/bin/demoapp" ]]
	grep -q "ensure_bin_link_removable:: refusing to remove bin symlink" <<<"$output"
}

@test "debuff_appimage:: refuses to remove unmanaged desktop file" {
	mkdir -p "${HOME}/.local/share/applications"
	: >"${HOME}/.local/share/applications/demoapp.desktop"

	run debuff_appimage "demoapp"
	[[ "$status" -eq 1 ]]

	grep -q "debuff_appimage:: refusing to remove unmanaged desktop file" <<<"$output"
}

@test "debuff_appimage:: fails when desktop file is missing" {
	mkdir -p "${HOME}/.local/share/applications"

	run debuff_appimage "missing"
	[[ "$status" -eq 1 ]]

	grep -q "debuff_appimage:: no desktop file" <<<"$output"
}

@test "main:: debuff rejects --appimage" {
	run bash "$SCRIPT" --debuff demoapp --appimage /tmp/x.AppImage
	[[ "$status" -eq 1 ]]

	grep -q "debuff_main:: --appimage is only valid with --buff" <<<"$output"
}

@test "main:: debuff mode removes managed desktop entry and bin symlink" {
	local appdir="${AURAS_TEST_HOME}/apps"
	make_appimage "${appdir}" "demoapp.AppImage" || return 1
	local appimage="${appdir}/demoapp.AppImage"
	make_managed_desktop "demoapp" "${appimage}" || return 1
	make_managed_bin_link "demoapp" "${appimage}" || return 1

	run bash "$SCRIPT" --debuff demoapp
	[[ "$status" -eq 0 ]]

	[[ ! -f "${HOME}/.local/share/applications/demoapp.desktop" ]]
	[[ ! -e "${HOME}/.local/bin/demoapp" ]]
}
