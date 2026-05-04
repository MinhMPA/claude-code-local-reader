#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EXPECTED_BIN_DIR="${HOME}/.local/bin"
BASE_URL="${LMSTUDIO_BASE_URL:-http://127.0.0.1:1234/v1}"
BASE_URL="${BASE_URL%/}"
TMP_ROOT="$(mktemp -d)"
FAILURES=0
WARNINGS=0

cleanup() {
  rm -rf "$TMP_ROOT"
}

trap cleanup EXIT

say() {
  printf '%s\n' "$*"
}

pass() {
  printf '[PASS] %s\n' "$*"
}

warn_check() {
  printf '[WARN] %s\n' "$*" >&2
  WARNINGS=$((WARNINGS + 1))
}

fail_check() {
  printf '[FAIL] %s\n' "$*" >&2
  FAILURES=$((FAILURES + 1))
}

require_command() {
  local cmd="$1"
  local resolved_path
  local expected_path="${EXPECTED_BIN_DIR}/${cmd}"

  if ! command -v "$cmd" >/dev/null 2>&1; then
    fail_check "Missing command on PATH: ${cmd}. Add ${EXPECTED_BIN_DIR} to PATH and rerun."
    return 1
  fi

  resolved_path="$(command -v "$cmd")"
  pass "Found ${cmd} on PATH at ${resolved_path}"

  if [[ "$cmd" =~ ^(ask-local|qdoc|qlog|qdiff|qgrep|qapi)$ ]] && [[ "$resolved_path" != "$expected_path" ]]; then
    warn_check "${cmd} resolves to ${resolved_path} instead of ${expected_path}. The suite will test the resolved command on PATH."
  fi

  return 0
}

expect_file_exists() {
  local path="$1"

  if [[ -x "$path" ]]; then
    pass "Installed file exists: ${path}"
  else
    fail_check "Installed file missing or not executable: ${path}"
  fi
}

run_and_capture() {
  local stdout_file="$1"
  local stderr_file="$2"
  shift 2

  if "$@" >"$stdout_file" 2>"$stderr_file"; then
    return 0
  fi

  return $?
}

check_python_dependency() {
  if ! command -v python >/dev/null 2>&1; then
    fail_check "python is not on PATH."
    return
  fi

  if python -c "from openai import OpenAI" >/dev/null 2>&1; then
    pass "Python can import openai.OpenAI"
  else
    fail_check "Python cannot import openai.OpenAI. Run: python -m pip install -r ${REPO_DIR}/requirements.txt"
  fi
}

check_lmstudio() {
  if [[ -z "${LMSTUDIO_MODEL:-}" ]]; then
    fail_check 'LMSTUDIO_MODEL is not set. Export LMSTUDIO_MODEL="<your-model-id>" and rerun.'
    return
  fi

  if [[ "${LMSTUDIO_MODEL}" == "<your-model-id>" ]]; then
    fail_check 'LMSTUDIO_MODEL is still set to the placeholder <your-model-id>. Replace it with a real LM Studio model id and rerun.'
    return
  fi

  if ! command -v curl >/dev/null 2>&1; then
    fail_check "curl is not installed."
    return
  fi

  if curl --silent --show-error --fail "${BASE_URL}/models" >/dev/null 2>&1; then
    pass "LM Studio is reachable at ${BASE_URL}"
  else
    fail_check "LM Studio is not reachable at ${BASE_URL}"
  fi
}

run_connectivity_test() {
  local stdout_file="${TMP_ROOT}/ask-local.out"
  local stderr_file="${TMP_ROOT}/ask-local.err"
  local output

  if ! run_and_capture "$stdout_file" "$stderr_file" \
    ask-local --question "Reply with exactly: local reader online" --max-tokens 512; then
    fail_check "ask-local connectivity smoke test failed: $(cat "$stderr_file")"
    return
  fi

  output="$(tr -d '\r' <"$stdout_file")"
  if [[ "$output" == "local reader online" ]]; then
    pass "ask-local connectivity smoke test returned the expected exact reply"
  elif grep -Fqi "local reader online" "$stdout_file"; then
    warn_check "ask-local responded, but not exactly. Output was: ${output}"
  else
    fail_check "ask-local responded unexpectedly. Output was: ${output}"
  fi
}

run_nonempty_check() {
  local label="$1"
  shift
  local stdout_file="${TMP_ROOT}/${label}.out"
  local stderr_file="${TMP_ROOT}/${label}.err"

  if ! run_and_capture "$stdout_file" "$stderr_file" "$@"; then
    fail_check "${label} failed: $(cat "$stderr_file")"
    return
  fi

  if [[ -n "$(tr -d '[:space:]' <"$stdout_file")" ]]; then
    pass "${label} returned output"
  else
    fail_check "${label} returned empty output"
  fi
}

run_pipeline_nonempty_check() {
  local label="$1"
  local script="$2"
  local stdout_file="${TMP_ROOT}/${label}.out"
  local stderr_file="${TMP_ROOT}/${label}.err"

  if ! bash -c "$script" >"$stdout_file" 2>"$stderr_file"; then
    fail_check "${label} failed: $(cat "$stderr_file")"
    return
  fi

  if [[ -n "$(tr -d '[:space:]' <"$stdout_file")" ]]; then
    pass "${label} returned output"
  else
    fail_check "${label} returned empty output"
  fi
}

run_qdiff_checks() {
  local repo_dir="${TMP_ROOT}/qdiff-repo"
  local stdout_file="${TMP_ROOT}/qdiff.out"
  local stderr_file="${TMP_ROOT}/qdiff.err"
  local output

  mkdir -p "$repo_dir"
  (
    cd "$repo_dir"
    git init >/dev/null 2>&1
    git checkout -b main >/dev/null 2>&1 || git checkout main >/dev/null 2>&1
    git config user.name tester
    git config user.email tester@example.com
    printf 'base\n' > tracked.txt
    git add tracked.txt
    git commit -m init >/dev/null 2>&1
  )

  if ! (
    cd "$repo_dir"
    qdiff main
  ) >"$stdout_file" 2>"$stderr_file"; then
    fail_check "qdiff no-change check failed: $(cat "$stderr_file")"
    return
  fi

  output="$(tr -d '\r' <"$stdout_file")"
  if [[ "$output" == "No changes to summarize relative to main." ]]; then
    pass "qdiff reports a clean no-change message"
  else
    fail_check "qdiff no-change output was unexpected: ${output}"
  fi

  (
    cd "$repo_dir"
    printf 'worktree\n' >> tracked.txt
    printf 'staged\n' > staged.txt
    git add staged.txt
    printf 'untracked\n' > untracked.txt
  )

  if ! (
    cd "$repo_dir"
    qdiff main
  ) >"$stdout_file" 2>"$stderr_file"; then
    fail_check "qdiff changed-state check failed: $(cat "$stderr_file")"
    return
  fi

  if [[ -n "$(tr -d '[:space:]' <"$stdout_file")" ]] && ! grep -Fq "No changes to summarize relative to main." "$stdout_file"; then
    pass "qdiff summarizes staged, unstaged, or untracked changes"
  else
    fail_check "qdiff changed-state output was empty or still reported no changes"
  fi
}

check_optional_claude_files() {
  local global_claude="${HOME}/.claude/CLAUDE.md"
  local slash_command="${HOME}/.claude/commands/local/read.md"

  if [[ -f "$global_claude" ]] && grep -Fq "claude-code-local-reader" "$global_claude"; then
    pass "Global Claude instructions include the local-reader block"
  else
    warn_check "Global Claude instructions were not detected. This is fine if you skipped that install option."
  fi

  if [[ -f "$slash_command" ]] && grep -Fq "/local:read" "$slash_command"; then
    pass "Global /local:read slash command is installed"
  else
    warn_check "Global /local:read slash command was not detected. This is fine if you skipped that install option."
  fi
}

main() {
  say "Claude Code Local Reader post-install test suite"
  say "Repo: ${REPO_DIR}"
  say "LM Studio base URL: ${BASE_URL}"
  say

  expect_file_exists "${EXPECTED_BIN_DIR}/ask-local"
  expect_file_exists "${EXPECTED_BIN_DIR}/qdoc"
  expect_file_exists "${EXPECTED_BIN_DIR}/qlog"
  expect_file_exists "${EXPECTED_BIN_DIR}/qdiff"
  expect_file_exists "${EXPECTED_BIN_DIR}/qgrep"
  expect_file_exists "${EXPECTED_BIN_DIR}/qapi"

  require_command ask-local || true
  require_command qdoc || true
  require_command qlog || true
  require_command qdiff || true
  require_command qgrep || true
  require_command qapi || true
  require_command git || true
  require_command grep || true

  check_python_dependency
  check_lmstudio

  if [[ "$FAILURES" -eq 0 ]]; then
    run_connectivity_test
    run_nonempty_check "qdoc" qdoc "${REPO_DIR}/README.md" "${REPO_DIR}/docs/design.md"
    run_nonempty_check "qapi" qapi "${REPO_DIR}/scripts/ask-local"
    run_pipeline_nonempty_check "qlog" "printf 'INFO start\nERROR failure\n' | qlog"
    run_pipeline_nonempty_check "qgrep" "grep -RInE --exclude-dir=__pycache__ 'LMSTUDIO_|ask-local' '${REPO_DIR}/README.md' '${REPO_DIR}/docs' '${REPO_DIR}/install.sh' '${REPO_DIR}/scripts' | qgrep"
    run_qdiff_checks
  else
    warn_check "Skipping live command tests because prerequisite checks already failed."
  fi

  check_optional_claude_files
  say

  if [[ "$FAILURES" -eq 0 ]]; then
    say "Test suite passed with ${WARNINGS} warning(s)."
    exit 0
  fi

  say "Test suite failed with ${FAILURES} failure(s) and ${WARNINGS} warning(s)." >&2
  exit 1
}

main "$@"
