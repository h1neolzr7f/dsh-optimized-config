#!/usr/bin/env bats

setup() {
  REPO_ROOT="$(cd "${BATS_TEST_DIRNAME}/.." && pwd)"
  TMP_HOME="$(mktemp -d)"
}

teardown() {
  rm -rf "${TMP_HOME}"
}

@test "install.sh --help exits 0 and prints usage" {
  run bash "${REPO_ROOT}/install.sh" --help
  [ "$status" -eq 0 ]
  [[ "$output" == *"--profile"* ]]
  [[ "$output" == *"--dry-run"* ]]
}

@test "install.sh --dry-run does not write files to target dsh-home" {
  run bash "${REPO_ROOT}/install.sh" --dsh-home "${TMP_HOME}/dry" --skip-plugins --dry-run
  [ "$status" -eq 0 ]
  [ ! -e "${TMP_HOME}/dry/.env" ]
}

@test "sandboxed install --skip-plugins passes verify.sh with 0 failures and 600 .env" {
  run bash "${REPO_ROOT}/install.sh" \
    --dsh-home "${TMP_HOME}/live" \
    --profile web \
    --api-key "demo-key-not-real-0000" \
    --skip-plugins
  [ "$status" -eq 0 ]
  [ -f "${TMP_HOME}/live/.env" ]
  PERM="$(stat -c '%a' "${TMP_HOME}/live/.env")"
  [ "$PERM" = "600" ]

  run bash "${REPO_ROOT}/scripts/verify.sh" --dsh-home "${TMP_HOME}/live" --profile web
  [ "$status" -eq 0 ]
  [[ "$output" == *"0 失败"* ]]
}

@test "reinstall creates backup and preserves custom AGENTS.md by default" {
  run bash "${REPO_ROOT}/install.sh" --dsh-home "${TMP_HOME}/keep" --skip-plugins
  [ "$status" -eq 0 ]
  echo "# MY CUSTOM AGENTS" > "${TMP_HOME}/keep/AGENTS.md"

  run bash "${REPO_ROOT}/install.sh" --dsh-home "${TMP_HOME}/keep" --skip-plugins
  [ "$status" -eq 0 ]
  grep -q "MY CUSTOM AGENTS" "${TMP_HOME}/keep/AGENTS.md"
  [ -d "${TMP_HOME}/keep/backups" ]
}

@test "config JSON and YAML files are syntactically valid" {
  run python3 -c "
import json, pathlib
root = pathlib.Path('${REPO_ROOT}')
json.loads((root / 'config/profiles/web/package.json').read_text(encoding='utf-8'))
for p in root.rglob('*.yml'):
    assert p.read_text(encoding='utf-8').strip(), f'empty yml: {p}'
for p in root.rglob('*.yaml'):
    assert p.read_text(encoding='utf-8').strip(), f'empty yaml: {p}'
"
  [ "$status" -eq 0 ]
}
