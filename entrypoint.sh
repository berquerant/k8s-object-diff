#!/usr/bin/env bash
set -euo pipefail

readonly K8S_OBJECT_DIFF_GO_VERSION="0.13.1"

os="$(uname -s)"
arch="$(uname -m)"

case "${os}:${arch}" in
  Linux:x86_64 | Linux:amd64)
    target="linux_amd64"
    expected_sha256="918291591f1b29b6584effc0dd35ef1a3a120723346d21bee5fdcf80e0908e75"
    ;;
  Linux:aarch64 | Linux:arm64)
    target="linux_arm64"
    expected_sha256="986717db1bed8dc891f6ffb452e47c4027bef48f8472e0d90c8d4862767e5020"
    ;;
  Darwin:x86_64)
    target="darwin_amd64"
    expected_sha256="77bb972d54134cee058814eda8d212fcae068478f2770e690910504639ccd268"
    ;;
  Darwin:arm64 | Darwin:aarch64)
    target="darwin_arm64"
    expected_sha256="9439b6b6233a1abbcac6250f1876c0cdb179554e375f3b738b78ada23ae64645"
    ;;
  *)
    echo "Unsupported platform: ${os}/${arch}" >&2
    exit 1
    ;;
esac

tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

asset="objdiff_${K8S_OBJECT_DIFF_GO_VERSION}_${target}"
url="https://github.com/berquerant/k8s-object-diff-go/releases/download/v${K8S_OBJECT_DIFF_GO_VERSION}/${asset}"
bin_path="${tmpdir}/objdiff"

curl --fail --silent --show-error --location \
  --proto '=https' --tlsv1.2 \
  -o "$bin_path" \
  "$url"

if command -v sha256sum >/dev/null 2>&1; then
  actual_sha256="$(sha256sum "$bin_path" | awk '{print $1}')"
elif command -v shasum >/dev/null 2>&1; then
  actual_sha256="$(shasum -a 256 "$bin_path" | awk '{print $1}')"
else
  echo "Neither sha256sum nor shasum is available to verify objdiff checksum" >&2
  exit 1
fi

if [[ "$actual_sha256" != "$expected_sha256" ]]; then
  echo "Checksum mismatch for ${asset}: expected ${expected_sha256}, got ${actual_sha256}" >&2
  exit 1
fi

chmod +x "$bin_path"

status=0
if "$bin_path" -o markdown -- "$INPUT_LEFT" "$INPUT_RIGHT" >> "$GITHUB_STEP_SUMMARY"; then
  status=0
else
  status="$?"
fi

echo "status=${status}" >> "$GITHUB_OUTPUT"
if [[ "${INPUT_FAIL_ON_DIFF:-false}" == "true" ]]; then
  exit "$status"
fi
