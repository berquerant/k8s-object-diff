#!/usr/bin/env bash
set -euo pipefail

readonly K8S_OBJECT_DIFF_GO_VERSION="0.23.0"

os="$(uname -s)"
arch="$(uname -m)"

case "${os}:${arch}" in
  Linux:x86_64 | Linux:amd64)
    target="linux_amd64"
    expected_sha256="6fb8189a1bd8f30791138981a7715a72685150ed11f1219f663cb782d38fde29"
    ;;
  Linux:aarch64 | Linux:arm64)
    target="linux_arm64"
    expected_sha256="76f050a80ff6fb32c56025ad381d20dcdc69bd126eb24ba2c6f8775cd595ad63"
    ;;
  Darwin:x86_64)
    target="darwin_amd64"
    expected_sha256="d09d66dade608ef7b76e5a3796bbbc3f2436761998cec6cb32a41c8797dc9bb0"
    ;;
  Darwin:arm64 | Darwin:aarch64)
    target="darwin_arm64"
    expected_sha256="7a3605f1b1ac29ab06b9207af387b17df984b39eb2d6ee59bf0a7adfba0b25f1"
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
