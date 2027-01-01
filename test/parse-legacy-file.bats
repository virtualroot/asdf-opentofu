#!/usr/bin/env bats

# SPDX-License-Identifier: MIT
# SPDX-FileCopyrightText: Copyright (c) 2017 Jack Henry & Associates

bats_require_minimum_version 1.5.0

AVAILABLE_VERSIONS="1.6.0 1.6.2 1.7.0 1.7.3 1.8.0-rc1 1.8.0 1.8.5 1.9.0-beta1 2.0.0-alpha1"

setup() {
  ASDF_OPENTOFU="$(dirname "$BATS_TEST_DIRNAME")"
  PARSE_LEGACY_FILE="${ASDF_OPENTOFU}/bin/parse-legacy-file"
  TEST_DIR="$(mktemp -d)"
}

teardown() {
  rm -rf "${TEST_DIR}"
}

# Writes a main.tofu (or the given file name) with the given required_version.
write_version_file() {
  local -r constraint="$1"
  local -r file_name="${2:-main.tofu}"
  VERSION_FILE="${TEST_DIR}/${file_name}"
  cat <<EOF >"${VERSION_FILE}"
terraform {
  required_version = "${constraint}"
}
EOF
}

parse() {
  run --separate-stderr env \
    ASDF_OPENTOFU_THIS_PLUGIN=opentofu \
    ASDF_OPENTOFU_AVAILABLE_VERSIONS="${AVAILABLE_VERSIONS}" \
    "$@" \
    "${PARSE_LEGACY_FILE}" "${VERSION_FILE}"
}

@test "supports legacy opentofu version 'required_version' with strict equality" {
  write_version_file "= 0.13.7"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "0.13.7" ]]
}

@test "supports alternate file for opentofu version constraints" {
  write_version_file "= 0.13.7" versions.tofu
  parse ASDF_OPENTOFU_VERSION_FILE=versions.tofu
  [[ ${status} -eq 0 ]]
  [[ ${output} == "0.13.7" ]]
}

@test "supports legacy opentofu version 'required_version' with strict equality, no equals literal" {
  write_version_file "0.13.7"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "0.13.7" ]]
}

@test "supports legacy file .opentofu-version" {
  VERSION_FILE="${TEST_DIR}/.opentofu-version"
  echo "0.13.7" >"${VERSION_FILE}"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "0.13.7" ]]
}

@test "returns an exact prerelease version as-is" {
  write_version_file "= 1.8.0-rc1"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "1.8.0-rc1" ]]
}

@test "resolves '!=' to the newest other stable release" {
  write_version_file "!= 1.8.5"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "1.8.0" ]]
}

@test "resolves '>=' to the newest stable release" {
  write_version_file ">= 1.7.0"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "1.8.5" ]]
}

@test "resolves '<=' constraint" {
  write_version_file "<= 1.7.3"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "1.7.3" ]]
}

@test "resolves '<' and '>' constraints" {
  write_version_file "> 1.6.0, < 1.7.3"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "1.7.0" ]]
}

@test "resolves '~> X.Y' allowing minor bumps" {
  write_version_file "~> 1.7"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "1.8.5" ]]
}

@test "resolves '~> X.Y.Z' allowing patch bumps only" {
  write_version_file "~> 1.7.0"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "1.7.3" ]]
}

@test "resolves comma-separated constraint ranges" {
  write_version_file ">= 1.6.0, < 1.8.0"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "1.7.3" ]]
}

@test "skips prerelease versions when resolving constraints" {
  AVAILABLE_VERSIONS="1.8.5 1.9.0-beta1 2.0.0-alpha1"
  write_version_file ">= 1.9.0"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "" ]]
}

@test "warns and exits 0 when no release matches" {
  write_version_file "> 9.0.0"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "" ]]
  [[ ${stderr} == *"no matching release found"* ]]
}

@test "warns and exits 0 on unsupported constraint expressions" {
  write_version_file "latest"
  parse
  [[ ${status} -eq 0 ]]
  [[ ${output} == "" ]]
  [[ ${stderr} == *"unsupported constraint 'latest'"* ]]
}
