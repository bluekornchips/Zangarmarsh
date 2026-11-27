#!/usr/bin/env bash
#
# Shared quest-log fixtures for plugin and CLI tests.
# Source from setup so helpers exist in each Bats test shell.
# Requires GIT_ROOT from the calling setup_file.
#

source "${GIT_ROOT}/tests/fixtures.sh" || return 1

# Create a minimal tracked-style plugin tree for tests
#
# Inputs:
# - $1 plugin_dir, destination directory for the fake plugin
#
# Side Effects:
# - Writes plugin.json, one rule, the default skills, blue-penmanship, and blue-diagnose
#
# Returns:
# - 0 on success
create_test_plugin_source() {
	local plugin_dir="$1"

	mkdir -p "${plugin_dir}/.cursor-plugin" "${plugin_dir}/rules"

	local skill
	for skill in blue-author blue-optical blue-review blueberry blue-penmanship blue-diagnose; do
		mkdir -p "${plugin_dir}/skills/${skill}"
		echo "skill body" >"${plugin_dir}/skills/${skill}/SKILL.md"
	done

	cat >"${plugin_dir}/skills/blueberry/SKILL.md" <<'EOF'
# Blueberry

1. [blue-review](../blue-review/SKILL.md)
2. [blue-penmanship](../blue-penmanship/SKILL.md)
EOF

	echo '{"name":"quest-log"}' >"${plugin_dir}/.cursor-plugin/plugin.json"
	echo "rule body" >"${plugin_dir}/rules/always.mdc"

	return 0
}

# Create an isolated HOME, plugin source, and plugin install path for one test
#
# Inputs:
# - $1 label, short name used in the temporary directory template
#
# Side Effects:
# - Sets and exports TEST_TEMP_DIR, HOME, PLUGIN_SOURCE_DIR, TEST_PLUGIN_DIR,
#   and TEST_RULES_DIR
# - Unsets QUEST_LOG_SKILLS so each test starts from the default skill set
#
# Returns:
# - 0 on success
quest_log_test_home() {
	local label="${1:-quest-log-test}"
	local base="${BATS_TEST_TMPDIR:-${TMPDIR:-/tmp}}"

	TEST_TEMP_DIR="$(mktemp -d "${base}/${label}.XXXXXX")"
	export TEST_TEMP_DIR

	HOME="${TEST_TEMP_DIR}/home"
	mkdir -p "${HOME}"
	export HOME

	unset QUEST_LOG_SKILLS

	PLUGIN_SOURCE_DIR="${TEST_TEMP_DIR}/plugin"
	create_test_plugin_source "${PLUGIN_SOURCE_DIR}"
	export PLUGIN_SOURCE_DIR

	TEST_PLUGIN_DIR="${HOME}/.cursor/plugins/local/quest-log"
	export TEST_PLUGIN_DIR

	TEST_RULES_DIR="${HOME}/.cursor/rules"
	export TEST_RULES_DIR

	return 0
}

# Remove the temporary directory created by quest_log_test_home
#
# Side Effects:
# - Deletes TEST_TEMP_DIR when set
#
# Returns:
# - 0 always
quest_log_test_teardown() {
	if [[ -n "${TEST_TEMP_DIR}" ]] && [[ -d "${TEST_TEMP_DIR}" ]]; then
		if ! rm -rf "${TEST_TEMP_DIR}"; then
			echo "quest_log_test_teardown:: Failed to cleanup test directory: ${TEST_TEMP_DIR}" >&2
		fi
	fi

	return 0
}

# Isolate HOME and source plugin and rules libraries for one plugin test
#
# Side Effects:
# - Sets and exports DRY_RUN=false and creates a temporary HOME
# - Sources plugin.sh and rules.sh
#
# Returns:
# - 0 on success
# - 1 when sourcing or directory change fails
plugin_lib_test_setup() {
	local return_dir="${PWD}"

	DRY_RUN=false
	export DRY_RUN
	quest_log_test_home "quest-log-plugin-test"

	cd "${ZANGARMARSH_ROOT}" || return 1
	source "${QUEST_LOG_ROOT}/lib/plugin.sh" || return 1
	source "${QUEST_LOG_ROOT}/lib/rules.sh" || return 1

	cd "${TEST_TEMP_DIR}" || {
		cd "${return_dir}" || true
		return 1
	}

	return 0
}

# Isolate HOME and source quest-log CLI and apply libraries for one test
#
# Side Effects:
# - Creates a temporary HOME via quest_log_test_home
# - Sources quest-log.sh and apply.sh
#
# Returns:
# - 0 on success
# - 1 when sourcing or directory change fails
quest_log_cli_test_setup() {
	local return_dir="${PWD}"

	quest_log_test_home "quest-log-test"

	cd "${ZANGARMARSH_ROOT}" || return 1
	source "${SCRIPT}" || return 1
	source "${QUEST_LOG_ROOT}/lib/apply.sh" || return 1

	cd "${TEST_TEMP_DIR}" || {
		cd "${return_dir}" || true
		return 1
	}

	return 0
}
