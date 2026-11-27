#!/usr/bin/env bats
#
# Tests for tools/lib/platform.sh
#

# Resolve the platform library path for this file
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

	SCRIPT="${ZANGARMARSH_ROOT}/tools/lib/platform.sh"
	export SCRIPT

	return 0
}

# Clear PLATFORM exports and source the platform library
#
# Side Effects:
# - Unsets PLATFORM and PLATFORM_OS, then sources SCRIPT
#
# Returns:
# - 0 on success
setup() {
	unset PLATFORM
	unset PLATFORM_OS
	source "${SCRIPT}"

	return 0
}

@test "_detect_platform:: returns a canonical id" {

	run _detect_platform
	((status == 0))
	[[ "$output" == *-amd64 || "$output" == *-arm64 ]]
}

@test "platform_os_from_id:: maps darwin ids to macos" {

	run platform_os_from_id "darwin-arm64"
	((status == 0))
	[[ "$output" == "macos" ]]
}

@test "platform_os_from_id:: maps linux ids to linux" {

	run platform_os_from_id "linux-amd64"
	((status == 0))
	[[ "$output" == "linux" ]]
}

@test "detect_platform_os:: returns macos or linux" {

	run detect_platform_os
	((status == 0))
	[[ "$output" == "macos" || "$output" == "linux" ]]
}

@test "apply_platform_env:: exports PLATFORM and PLATFORM_OS" {
	apply_platform_env || return 1

	[[ -n "${PLATFORM}" ]]
	[[ "${PLATFORM_OS}" == "macos" || "${PLATFORM_OS}" == "linux" ]]
}

@test "apply_platform_env:: redetects over an inherited PLATFORM" {
	PLATFORM="bogus-id"
	PLATFORM_OS="bogus"
	export PLATFORM
	export PLATFORM_OS

	apply_platform_env || return 1

	local expected_os
	case "$(uname -s)" in
	Darwin) expected_os="macos" ;;
	Linux) expected_os="linux" ;;
	*) return 1 ;;
	esac

	[[ "${PLATFORM}" == *-amd64 || "${PLATFORM}" == *-arm64 ]]
	[[ "${PLATFORM_OS}" == "${expected_os}" ]]
}
