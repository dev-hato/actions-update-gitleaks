#!/usr/bin/env bash
set -eo pipefail

script="$(cd "$(dirname "$0")/.." && pwd)/scripts/action/update.sh"
workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT
cd "$workdir"
mkdir -p .github/workflows bin
export PATH="$workdir/bin:$PATH"

cat >.github/workflows/lint.yml <<'YAML'
jobs:
  lint:
    steps:
      - uses: super-linter/super-linter/slim@v9.0.0
YAML
cat >.pre-commit-config.yaml <<'YAML'
repos:
  - repo: &gitleaks https://github.com/gitleaks/gitleaks
    rev: v8.0.0
  - repo: *gitleaks
    rev: v7.0.0
  - repo: https://github.com/other/example
    rev: v1.2.3
  - repo: https://github.com/zricethezav/gitleaks
    rev: v8.0.0
YAML
cat >bin/docker <<'SH'
#!/usr/bin/env bash
printf 'v8.1.0\r\n'
SH
chmod +x bin/docker

bash "$script"
test "$(yq '.repos[].rev' .pre-commit-config.yaml)" = $'v8.1.0\nv8.1.0\nv1.2.3\nv8.1.0'
grep -Fq 'repo: *gitleaks' .pre-commit-config.yaml

cat >.pre-commit-config.yaml <<'YAML'
repos:
  - &common
    repo: https://github.com/other/example
    rev: &version v8.1.0
  - repo: https://github.com/gitleaks/gitleaks
    rev: *version
YAML
cp .pre-commit-config.yaml before
bash "$script"
cmp before .pre-commit-config.yaml

for revision in 'rev: *version' '<<: *common'; do
	sed -e 's/v8.1.0/v8.0.0/' -e "s/rev: \*version/$revision/" before >.pre-commit-config.yaml
	cp .pre-commit-config.yaml expected
	if bash "$script"; then
		echo "Expected the update to reject $revision" >&2
		exit 1
	fi
	cmp expected .pre-commit-config.yaml
done

# 対象がない場合と更新済みの場合は、元のインデントも維持する。
for repo in local https://github.com/gitleaks/gitleaks; do
	printf 'repos:\n    - repo: %s\n      rev: v8.1.0\n' "$repo" >.pre-commit-config.yaml
	cp .pre-commit-config.yaml before
	bash "$script"
	cmp before .pre-commit-config.yaml
done

for command in 'exit 1' 'exit 0' 'echo "   "'; do
	printf '#!/usr/bin/env bash\n%s\n' "$command" >bin/docker
	if bash "$script"; then
		echo "Expected the update to fail without a version" >&2
		exit 1
	fi
	cmp before .pre-commit-config.yaml
done
