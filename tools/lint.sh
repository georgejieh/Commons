#!/usr/bin/env bash
# Lints and format-checks project GDScript (gdlint, gdformat) and the Python tools (ruff).
# Vendored addons are skipped.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

files=()
while IFS= read -r file; do
	files+=("$file")
done < <(git ls-files --cached --others --exclude-standard '*.gd' ':!:addons/*')

# In batches, because the whole list is longer than a Windows command line allows.
over_files() {
	printf '%s\n' "${files[@]}" | xargs -n 200 "$@"
}

if command -v gdlint > /dev/null; then
	over_files gdlint
	over_files gdformat --check
else
	gdtoolkit="$(grep -m1 "^gdtoolkit" requirements-dev.txt)"
	over_files uvx --from "$gdtoolkit" gdlint
	over_files uvx --from "$gdtoolkit" gdformat --check
fi

if command -v ruff > /dev/null; then
	ruff check tools
	ruff format --check tools
else
	uvx --from "$(grep -m1 "^ruff" requirements-dev.txt)" ruff check tools
	uvx --from "$(grep -m1 "^ruff" requirements-dev.txt)" ruff format --check tools
fi
