# actions-update-gitleaks

pre-commitで使うGitleaksのバージョンを、CIのSuper-Linterに合わせます。
[更新スクリプト](scripts/action/update.sh)はSuper-Linterのslimイメージで`gitleaks version`を実行し、結果を`.pre-commit-config.yaml`に書き込みます。

更新対象はGitHubの`gitleaks/gitleaks`と旧名の`zricethezav/gitleaks`をHTTPSで指定した項目です。
他のフックのバージョンまで変わるのを防ぐため、Gitleaksの項目や`rev`にYAMLアンカーを付けたり、`rev`を継承したりしている場合は更新を中止します。
更新対象がない場合や、すでに同じバージョンの場合は設定ファイルに書き込みません。
バージョンの取得に失敗すると、設定を変更せずにジョブが失敗します。

## 使い方

`.github/workflows/`内のSuper-Linterの`uses`からバージョンを読み取ります。
SHAで固定する場合は、[設定例](.github/workflows/super-linter.yml)のように同じ行のコメントに`v`で始まる完全なタグを書いてください。
コメントにバージョンがなければ、`@`以降を参照します。

`--yaml-fix-merge-anchor-to-spec`に対応した[mikefarah/yq](https://github.com/mikefarah/yq)とDockerが使えるランナーで実行します。
`FIX_PR_TOKEN`には、対象リポジトリのContentsとPull requestsに書き込めるトークンを設定します。

以下は[このリポジトリ](.pre-commit-config.yaml)のようにGitleaksだけを登録した例です。例で固定した版はすべての`rev`を更新するため、他のフックも使う設定には適用しないでください。

```yaml
on:
  push:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read

jobs:
  update-gitleaks:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - uses: dev-hato/actions-update-gitleaks@b60b6389da2fcc6ee592475c592fd62758c9ecfd # v0.0.118
        with:
          github-token: ${{ secrets.FIX_PR_TOKEN }}
```

差分があると[修正PRの管理アクション](https://github.com/dev-hato/actions-diff-pr-management)がPRを作成または更新し、ジョブは失敗します。
差分がなくなると、対応する修正PRを閉じます。
更新後は修正PRで`rev`にGitleaksのタグが入っているか確認してください。

## 開発

`bash test/update.sh`で、他のフックのバージョンが維持されることと、取得失敗時の動作を確認できます。テストはDockerの代わりに固定の出力を返すコマンドを使います。
