#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
GLOBAL_CLAUDE_FILE="${HOME}/.claude/CLAUDE.md"
LOCAL_CLAUDE_FILE="${PWD}/CLAUDE.md"
GLOBAL_COMMAND_FILE="${HOME}/.claude/commands/local/read.md"
REQUIREMENTS_FILE="${REPO_DIR}/requirements.txt"

INSTRUCTIONS_SOURCE="${REPO_DIR}/claude/CLAUDE.md"
COMMAND_SOURCE="${REPO_DIR}/claude/commands/local/read.md"

BLOCK_NAME="claude-code-local-reader"
START_MARKER="<!-- BEGIN ${BLOCK_NAME} -->"
END_MARKER="<!-- END ${BLOCK_NAME} -->"

SCRIPTS=(
  "ask-local"
  "qdoc"
  "qlog"
  "qdiff"
  "qgrep"
  "qapi"
)

say() {
  printf '%s\n' "$*"
}

warn() {
  printf 'warning: %s\n' "$*" >&2
}

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

confirm() {
  local prompt="$1"
  local reply
  read -r -p "$prompt [y/N] " reply
  [[ "$reply" =~ ^[Yy]$ ]]
}

require_sources() {
  [[ -f "$INSTRUCTIONS_SOURCE" ]] || die "missing ${INSTRUCTIONS_SOURCE}"
  [[ -f "$COMMAND_SOURCE" ]] || die "missing ${COMMAND_SOURCE}"

  for script in "${SCRIPTS[@]}"; do
    [[ -f "${REPO_DIR}/scripts/${script}" ]] || die "missing ${REPO_DIR}/scripts/${script}"
  done
}

install_scripts() {
  mkdir -p "$BIN_DIR"

  say "Installing scripts to ${BIN_DIR}"
  for script in "${SCRIPTS[@]}"; do
    cp "${REPO_DIR}/scripts/${script}" "${BIN_DIR}/${script}"
    chmod +x "${BIN_DIR}/${script}"
    say "  installed ${script}"
  done
}

check_python_openai() {
  say
  say "Checking Python OpenAI package"

  if ! command -v python >/dev/null 2>&1; then
    warn "'python' is not on PATH; scripts/ask-local will not run until Python is available"
    return
  fi

  if python -c "from openai import OpenAI" >/dev/null 2>&1; then
    say "  ok: Python OpenAI client is installed"
  else
    warn "Python OpenAI client is not installed"
    say "  install it with:"
    if [[ -f "$REQUIREMENTS_FILE" ]]; then
      say "    python -m pip install -r ${REQUIREMENTS_FILE}"
    else
      say "    python -m pip install openai"
    fi
  fi
}

check_path() {
  say
  say "Checking PATH"

  case ":${PATH}:" in
    *":${BIN_DIR}:"*)
      say "  ok: ${BIN_DIR} is on PATH"
      ;;
    *)
      warn "${BIN_DIR} is not on PATH"
      say "  add this to your shell profile:"
      say '    export PATH="$HOME/.local/bin:$PATH"'
      ;;
  esac
}

check_lmstudio() {
  local base_url="${LMSTUDIO_BASE_URL:-http://127.0.0.1:1234/v1}"
  base_url="${base_url%/}"

  say
  say "Checking LM Studio configuration"
  say "  base URL: ${base_url}"

  if [[ -n "${LMSTUDIO_MODEL:-}" ]]; then
    say "  model: ${LMSTUDIO_MODEL}"
  else
    warn "LMSTUDIO_MODEL is not set"
    say '  set it with: export LMSTUDIO_MODEL="<your-model-id>"'
  fi

  if ! command -v curl >/dev/null 2>&1; then
    warn "curl is not installed; skipping LM Studio reachability check"
    return
  fi

  if curl --silent --show-error --fail "${base_url}/models" >/dev/null 2>&1; then
    say "  ok: LM Studio server is reachable"
  else
    warn "LM Studio server is not reachable at ${base_url}"
    say "  start LM Studio, load a model, and enable the local server"
  fi
}

strip_existing_block() {
  local target="$1"
  local tmp
  tmp="$(mktemp)"

  awk -v start="$START_MARKER" -v end="$END_MARKER" '
    $0 == start { skip=1; next }
    $0 == end { skip=0; next }
    skip != 1 { print }
  ' "$target" > "$tmp"

  mv "$tmp" "$target"
}

append_reader_block() {
  local target="$1"

  mkdir -p "$(dirname "$target")"
  touch "$target"

  if grep -Fq "$START_MARKER" "$target" || grep -Fq "$END_MARKER" "$target"; then
    if grep -Fq "$START_MARKER" "$target" && grep -Fq "$END_MARKER" "$target"; then
      strip_existing_block "$target"
      say "  replaced existing ${BLOCK_NAME} block in ${target}"
    else
      warn "incomplete ${BLOCK_NAME} markers found in ${target}; skipping automatic update"
      return
    fi
  fi

  if [[ -s "$target" ]]; then
    printf '\n' >> "$target"
  fi

  {
    printf '%s\n' "$START_MARKER"
    cat "$INSTRUCTIONS_SOURCE"
    printf '%s\n' "$END_MARKER"
  } >> "$target"

  say "  appended instructions to ${target}"
}

install_command_file() {
  mkdir -p "$(dirname "$GLOBAL_COMMAND_FILE")"

  if [[ -f "$GLOBAL_COMMAND_FILE" ]] && ! cmp -s "$COMMAND_SOURCE" "$GLOBAL_COMMAND_FILE"; then
    if ! confirm "Overwrite existing ${GLOBAL_COMMAND_FILE}?"; then
      say "  skipped slash command install"
      return
    fi
  fi

  cp "$COMMAND_SOURCE" "$GLOBAL_COMMAND_FILE"
  say "  installed ${GLOBAL_COMMAND_FILE}"
}

choose_instruction_targets() {
  local choice

  say
  say "Claude Code instruction install"
  say "  1) Global: append to ${GLOBAL_CLAUDE_FILE}"
  say "  2) Local: append to ${LOCAL_CLAUDE_FILE}"
  say "  3) Both global and local"
  say "  4) Neither"
  read -r -p "Selection [1/2/3/4, default 4]: " choice
  choice="${choice:-4}"

  case "$choice" in
    1)
      append_reader_block "$GLOBAL_CLAUDE_FILE"
      ;;
    2)
      append_reader_block "$LOCAL_CLAUDE_FILE"
      ;;
    3)
      append_reader_block "$GLOBAL_CLAUDE_FILE"
      append_reader_block "$LOCAL_CLAUDE_FILE"
      ;;
    4)
      say "  skipped Claude Code instruction install"
      ;;
    *)
      warn "invalid selection; skipped Claude Code instruction install"
      ;;
  esac
}

offer_slash_command_install() {
  say
  if confirm "Install /local:read globally at ${GLOBAL_COMMAND_FILE}?"; then
    install_command_file
  else
    say "  skipped slash command install"
  fi
}

print_next_steps() {
  say
  say "Installation complete"
  say
  say "Next steps:"
  say '  export PATH="$HOME/.local/bin:$PATH"'
  say '  export LMSTUDIO_BASE_URL="http://127.0.0.1:1234/v1"'
  say '  export LMSTUDIO_MODEL="<your-model-id>"'
  say '  ./tests/post-install.sh'
  say '  ask-local --question "Reply with exactly: local reader online" --max-tokens 512'
  say '  qdoc README.md docs/design.md'
}

main() {
  require_sources
  say "Installing Claude Code Local Reader"
  install_scripts
  check_python_openai
  check_path
  check_lmstudio
  choose_instruction_targets
  offer_slash_command_install
  print_next_steps
}

main "$@"
