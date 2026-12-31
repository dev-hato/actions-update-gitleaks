#!/usr/bin/env bash
set -eo pipefail

version=""

while IFS= read -r -d '' f; do
	version="$(yq '.jobs.*.steps[].uses | select(. == "super-linter/super-linter*") | line_comment' "${f}")"
	if [[ ! "${version}" =~ ^v.+ ]]; then
		version="$(yq '.jobs.*.steps[].uses | select(. == "super-linter/super-linter*")' "${f}" | sed -e 's/.*@//g')"
	fi
	if [[ "${version}" =~ ^v.+ ]]; then
		break
	fi
done < <(find .github/workflows -type f -print0)

echo "super-linter version = ${version}"

if [ -z "${version}" ]; then
	exit 1
fi

gitleaks_version="$(docker run --entrypoint gitleaks "ghcr.io/super-linter/super-linter:slim-${version}" version)"
export GITLEAKS_VERSION="${gitleaks_version//$'\r'/}"
if [[ ! "${GITLEAKS_VERSION}" =~ [^[:space:]] ]]; then
	echo "No Gitleaks version found in Super-Linter" >&2
	exit 1
fi

config_yq() {
	yq --yaml-fix-merge-anchor-to-spec "$@" .pre-commit-config.yaml
}

# URLのエイリアスは比較用のコピーで展開し、元のアンカーを残す。
targets='.repos[] | select([.repo] | explode(.) | .[] | test("^https://github[.]com/(gitleaks|zricethezav)/gitleaks([.]git)?/?$"))'
# yq -i は更新対象がなくてもファイル全体を再整形する。
updates="$(config_yq "[${targets} | .rev | explode(.) | select(. != strenv(GITLEAKS_VERSION))] | length")"
if [[ "$updates" == 0 ]]; then
	exit 0
fi

# 継承元のrevを変更すると他のフックにも影響する。
shared='(has("rev") | not) or (anchor != "") or (.rev | ((anchor != "") or (kind == "alias")))'
shared_count="$(config_yq "[${targets} | select(${shared})] | length")"
if [[ "$shared_count" != 0 ]]; then
	echo "Set a separate rev for Gitleaks before updating" >&2
	exit 1
fi
config_yq -i "(${targets} | .rev) = strenv(GITLEAKS_VERSION)"
