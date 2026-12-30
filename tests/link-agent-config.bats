#!/usr/bin/env bats

load test_helper

AX_BLOCK="<!-- BEGIN ALEPHIC CONTEXT - managed by ax doctor -->
Alephic context & \$literals
<!-- END ALEPHIC CONTEXT - managed by ax doctor -->"

setup() {
  TEST_HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$TEST_HOME"
  CLAUDE_FILE="$TEST_HOME/.claude/CLAUDE.md"
  CODEX_FILE="$TEST_HOME/.codex/AGENTS.md"
}

agent_config() {
  env HOME="$TEST_HOME" "$DOTFILES_DIR/bin/link-agent-config" "$1"
}

@test "link-agent-config: installs guidance for Claude and Codex idempotently" {
  run agent_config link
  [ "$status" -eq 0 ]

  [ ! -L "$CLAUDE_FILE" ]
  [ ! -L "$CODEX_FILE" ]
  [ "$(sed '1d;$d' "$CLAUDE_FILE")" = "$(cat "$DOTFILES_DIR/agents/claude/CLAUDE.md")" ]
  [ "$(sed '1d;$d' "$CODEX_FILE")" = "$(cat "$DOTFILES_DIR/agents/codex/AGENTS.md")" ]
  [ "$(readlink "$TEST_HOME/.claude/guidelines")" = "$DOTFILES_DIR/agents/shared/guidelines" ]
  [ "$(readlink "$TEST_HOME/.codex/guidelines")" = "$DOTFILES_DIR/agents/shared/guidelines" ]

  cp "$CLAUDE_FILE" "$BATS_TEST_TMPDIR/first"
  run agent_config link
  [ "$status" -eq 0 ]
  diff "$BATS_TEST_TMPDIR/first" "$CLAUDE_FILE"
}

@test "link-agent-config: keeps content written by other tools" {
  mkdir -p "$TEST_HOME/.claude"
  echo "$AX_BLOCK" > "$CLAUDE_FILE"

  run agent_config link
  [ "$status" -eq 0 ]
  [[ "$(cat "$CLAUDE_FILE")" == *"$AX_BLOCK" ]]
  [ "$(grep -c 'BEGIN DOTFILES' "$CLAUDE_FILE")" -eq 1 ]
}

@test "link-agent-config: refreshes a stale block in place" {
  agent_config link
  printf '%s\n' "before" "$(sed 's/^# User-level instructions$/# Stale/' "$CLAUDE_FILE")" "$AX_BLOCK" > "$BATS_TEST_TMPDIR/stale"
  cp "$BATS_TEST_TMPDIR/stale" "$CLAUDE_FILE"

  run agent_config link
  [ "$status" -eq 0 ]
  [ "$(head -1 "$CLAUDE_FILE")" = before ]
  [[ "$(cat "$CLAUDE_FILE")" == *"$AX_BLOCK" ]]
  run grep -c '^# Stale$' "$CLAUDE_FILE"
  [ "$output" -eq 0 ]
}

@test "link-agent-config: adopts an unmarked copy of the loader" {
  mkdir -p "$TEST_HOME/.claude"
  { cat "$DOTFILES_DIR/agents/claude/CLAUDE.md"; echo; echo "$AX_BLOCK"; } > "$CLAUDE_FILE"

  run agent_config link
  [ "$status" -eq 0 ]
  [ "$(grep -c '^# User-level instructions$' "$CLAUDE_FILE")" -eq 1 ]
  [[ "$(cat "$CLAUDE_FILE")" == *"$AX_BLOCK" ]]
}

@test "link-agent-config: migrates the symlinks earlier versions created" {
  mkdir -p "$TEST_HOME/.claude"
  ln -s "$DOTFILES_DIR/agents/claude/CLAUDE.md" "$CLAUDE_FILE"
  before="$(cksum < "$DOTFILES_DIR/agents/claude/CLAUDE.md")"

  run agent_config link
  [ "$status" -eq 0 ]
  [ ! -L "$CLAUDE_FILE" ]
  [ "$(grep -c 'BEGIN DOTFILES' "$CLAUDE_FILE")" -eq 1 ]
  [ "$(cksum < "$DOTFILES_DIR/agents/claude/CLAUDE.md")" = "$before" ]
}

@test "link-agent-config: refuses unmanaged guidelines without partially installing" {
  mkdir -p "$TEST_HOME/.claude/guidelines"

  run agent_config link
  [ "$status" -eq 1 ]
  [[ "$output" == *"Refusing to replace unmanaged path"* ]]
  [ ! -e "$CLAUDE_FILE" ]
  [ ! -e "$CODEX_FILE" ]
}

@test "link-agent-config: refuses a damaged block" {
  mkdir -p "$TEST_HOME/.claude"
  echo "<!-- END DOTFILES -->" > "$CLAUDE_FILE"

  run agent_config link
  [ "$status" -eq 1 ]
  [[ "$output" == *"damaged dotfiles block"* ]]
  [ "$(cat "$CLAUDE_FILE")" = "<!-- END DOTFILES -->" ]
}

@test "link-agent-config: unlinks only what this repository owns" {
  mkdir -p "$TEST_HOME/.claude"
  echo "$AX_BLOCK" > "$CLAUDE_FILE"
  agent_config link

  run agent_config unlink
  [ "$status" -eq 0 ]
  run grep -c 'DOTFILES' "$CLAUDE_FILE"
  [ "$output" -eq 0 ]
  [[ "$(cat "$CLAUDE_FILE")" == *"$AX_BLOCK" ]]
  [ ! -L "$TEST_HOME/.claude/guidelines" ]
  [ ! -L "$TEST_HOME/.codex/guidelines" ]

  mkdir -p "$BATS_TEST_TMPDIR/elsewhere"
  ln -s "$BATS_TEST_TMPDIR/elsewhere" "$TEST_HOME/.claude/guidelines"
  run agent_config unlink
  [ "$status" -eq 0 ]
  [ -L "$TEST_HOME/.claude/guidelines" ]
}
