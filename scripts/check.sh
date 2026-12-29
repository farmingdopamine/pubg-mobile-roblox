#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

if [[ -d "$HOME/.rokit/bin" ]]; then
	export PATH="$HOME/.rokit/bin:$PATH"
fi

stylua --check src tests
selene src tests

shopt -s nullglob
test_suites=(tests/*.luau)
if ((${#test_suites[@]} == 0)); then
	printf 'No Lune test suites found in tests/*.luau\n' >&2
	exit 1
fi

for test_suite in "${test_suites[@]}"; do
	lune run "$test_suite"
done

mkdir -p build
rojo build default.project.json --output build/pubg.rbxlx
