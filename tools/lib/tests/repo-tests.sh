#!/usr/bin/env bats
#
# Tests for tools/lib/repo.sh
#

# Resolve the repo library path for this file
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

	SCRIPT="${ZANGARMARSH_ROOT}/tools/lib/repo.sh"
	export SCRIPT

	return 0
}

# Source the repo library before each test
#
# Side Effects:
# - Sources SCRIPT
#
# Returns:
# - 0 on success
setup() {
	source "${SCRIPT}"
	return 0
}

@test "absolute_dir_of:: resolves a file to its parent directory" {
	run absolute_dir_of "${SCRIPT}"
	[[ "$status" -eq 0 ]]
	[[ "$output" == "${ZANGARMARSH_ROOT}/tools/lib" ]]
}

@test "absolute_dir_of:: resolves a directory to itself" {
	run absolute_dir_of "${ZANGARMARSH_ROOT}/tools/lib"
	[[ "$status" -eq 0 ]]
	[[ "$output" == "${ZANGARMARSH_ROOT}/tools/lib" ]]
}

@test "resolve_zangarmarsh_repo:: ignores an inherited ZANGARMARSH_ROOT" {
	run env ZANGARMARSH_ROOT="/nonexistent/zangarmarsh-root" bash -c "source '${SCRIPT}' && resolve_zangarmarsh_repo '${SCRIPT}'"
	[[ "$status" -eq 0 ]]
	[[ "$output" == "${ZANGARMARSH_ROOT}" ]]
}

@test "resolve_zangarmarsh_repo:: walks up from a tool script" {
	unset ZANGARMARSH_ROOT

	run resolve_zangarmarsh_repo "${SCRIPT}"
	[[ "$status" -eq 0 ]]
	[[ -f "${output}/zangarmarsh.sh" ]]
}

@test "resolve_zangarmarsh_repo:: fails when start path is missing and env is unset" {
	unset ZANGARMARSH_ROOT

	run resolve_zangarmarsh_repo
	[[ "$status" -eq 1 ]]
	echo "$output" | grep -q "start path is required"
}

@test "ensure_zangarmarsh_repo:: exports ZANGARMARSH_ROOT" {
	unset ZANGARMARSH_ROOT
	ensure_zangarmarsh_repo "${SCRIPT}" || return 1
	[[ -n "${ZANGARMARSH_ROOT}" ]]
	[[ -f "${ZANGARMARSH_ROOT}/zangarmarsh.sh" ]]
}
