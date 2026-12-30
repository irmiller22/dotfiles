#!/usr/bin/env bats

load test_helper

setup() {
  export HOME="$BATS_TEST_TMPDIR/home"
  export GIT_CONFIG_NOSYSTEM=1
  unset XDG_CONFIG_HOME
  mkdir -p "$HOME/.config" "$HOME/work" "$HOME/Development/personal"
  cp -R "$DOTFILES_DIR/config/git" "$HOME/.config/git"
  git init -q "$HOME/work/repo"
  git init -q "$HOME/Development/personal/repo"
}

email_in() {
  git -C "$1" config user.email
}

@test "link-git-identity: global writes land in ~/.gitconfig, not the tracked config" {
  run link-git-identity link
  [ "$status" -eq 0 ]

  git config --global user.email work@example.com
  git config --global commit.gpgsign true
  diff "$DOTFILES_DIR/config/git/config" "$HOME/.config/git/config"
  [ "$(git config --file "$HOME/.gitconfig" user.email)" = work@example.com ]
}

@test "link-git-identity: personal repos keep the personal email when ax doctor runs later" {
  personal="$(git config --file "$DOTFILES_DIR/config/git/personal" user.email)"

  link-git-identity link
  git config --global user.email work@example.com

  [ "$(email_in "$HOME/Development/personal/repo")" = "$personal" ]
  [ "$(email_in "$HOME/work/repo")" = work@example.com ]
}

@test "link-git-identity: personal repos keep the personal email when ax doctor ran first" {
  personal="$(git config --file "$DOTFILES_DIR/config/git/personal" user.email)"
  touch "$HOME/.gitconfig"
  git config --global user.email work@example.com

  link-git-identity link

  [ "$(email_in "$HOME/Development/personal/repo")" = "$personal" ]
  [ "$(email_in "$HOME/work/repo")" = work@example.com ]
}

@test "link-git-identity: is idempotent" {
  link-git-identity link
  cp "$HOME/.gitconfig" "$BATS_TEST_TMPDIR/first"
  link-git-identity link
  diff "$BATS_TEST_TMPDIR/first" "$HOME/.gitconfig"
}

@test "link-git-identity: moves a dangling link aside" {
  ln -s "$BATS_TEST_TMPDIR/missing" "$HOME/.gitconfig"
  run link-git-identity link
  [ "$status" -eq 0 ]
  [ -f "$HOME/.gitconfig" ]
  [ ! -L "$HOME/.gitconfig" ]
  [ -L "$HOME/.gitconfig.pre-dotfiles" ]
}

@test "link-git-identity: refuses to edit a link to a real file" {
  echo "# elsewhere" > "$BATS_TEST_TMPDIR/elsewhere"
  ln -s "$BATS_TEST_TMPDIR/elsewhere" "$HOME/.gitconfig"
  run link-git-identity link
  [ "$status" -eq 1 ]
  [ "$(cat "$BATS_TEST_TMPDIR/elsewhere")" = "# elsewhere" ]
}

@test "link-git-identity: unlink removes the includes and keeps other settings" {
  link-git-identity link
  git config --global user.email work@example.com
  run link-git-identity unlink
  [ "$status" -eq 0 ]
  [ "$(email_in "$HOME/Development/personal/repo")" = work@example.com ]
}

@test "link-git-identity: rejects unknown commands" {
  run link-git-identity bogus
  [ "$status" -eq 2 ]
}

@test "git unstage: keeps working-tree changes" {
  cd "$HOME/work/repo"
  git -c user.email=a@example.com commit -q --allow-empty -m init
  echo content > file
  git add file
  run git unstage
  [ "$status" -eq 0 ]
  [ "$(cat file)" = content ]
  [ -z "$(git diff --cached --name-only)" ]
}
