# 開発環境・worktree・静的解析

## 正本と初期化

- Flutter と同梱 Dart は `mise.toml` / `mise.lock`、依存解決は `pubspec.lock` を正本とする。
  過去の stable SDK や文書中の revision に切り替えて検証しない。
- `mise.lock` が参照する `.mise/locks/` の依存ロックも Git 管理に含める。
  `dependency sidecar ... No such file or directory` が出る場合は、
  `mise lock pipx:codemagic-cli-tools` で固定バージョンの依存ロックを再生成し、
  `mise.lock` と対応するディレクトリを一緒に更新する。
- Codemagic CLI の更新は `mise.toml` の本体・`with` の依存 pin を更新し、
  `mise lock --bump pipx:codemagic-cli-tools` で再生成する。参照されなくなった旧 sidecar は削除する。
  `with` の exact pin は依存の Python 要件を生成範囲へ反映するため、旧 Python 向けの脆弱な分岐を残さない。
  現在の依存構成は Python 3.10 以上が必要。実行環境の Python 更新だけでは sidecar の範囲は変わらない。
  生成ファイルを直接編集せず、`mise install --locked pipx:codemagic-cli-tools` で再現性を確認する。
  詳細は [mise の依存ロック仕様](https://mise.jdx.dev/dev-tools/backends/pypi.html#dependency-locking) を参照する。
- Codemagic CLI 0.70.0 の XcResult 変換は Xcode 16 以上が必要。
  `xcode-project run-tests` / `test-summary` / `junit-test-results` と旧 Python API の変更は
  [上流の変更履歴](https://github.com/codemagic-ci-cd/cli-tools/blob/v0.70.0/CHANGELOG.md) を参照する。
- Dart workspace は root `pubspec.yaml` の `app`、`packages/*`、`tools/*`。
  root `package.json` は Markdown tooling 用で、private `backend` は別 submodule。

リポジトリルートで次を実行する。

```sh
mise install
mise exec -- dart pub get --enforce-lockfile
mise exec -- dart run melos bootstrap
mise exec -- flutter --version --machine
```

## M3E の SDK 制約と main の固定

- `m3e_core 1.1.5` は Flutter `>=3.47.0` を要求する。
  `material_ui 1.8.0` 以降は `RoundedPolygon` を公開するため、`m3e_core 1.1.4` 以前とは同時に使えない。
  `3.47.0-1.0.pre-*` は正式版より小さいため、この制約を満たさない。
  pub cache の制約書き換えや一時的な path override を共有設定に使わない。
- Flutter main を利用する場合も、ブランチ名ではなく取得したコミットを
  `mise.toml` / `mise.lock` に固定する。
- 新しい SDK は初回起動後にアーティファクトの取得が必要。
  対象 platform の `flutter precache` を実行する。
- SDK が固定する `test` / `test_api` / `test_core` が変わった場合は、
  lockfile を更新したうえで `--enforce-lockfile` による再解決を確認する。

```sh
mise install flutter
mise exec -- flutter precache --linux
mise exec -- dart pub get
mise exec -- dart pub get --enforce-lockfile
mise exec -- dart run melos bootstrap
```

## Linux・CI・Apple プラグインの準備

- Linux で mise 未導入なら公式インストーラで導入し、`$HOME/.local/bin` を PATH に追加する。
  リポジトリルートで `mise trust ./mise.toml`、`mise install flutter` を実行する。
  Flutter plugin は `mise.toml` の `YumNumm/mise-flutter` を使う。
- `mise exec` が不要なツールの解決で止まる場合は、対象を `MISE_DISABLE_TOOLS` で除外する。
  現行 `mise.toml` に Swift の pin はない。過去の Swift 導入失敗を現行の必須手順にしない。
  Flutter/Dart コマンドは引き続き `mise exec --` 経由で実行する。
- Flutter 不要の CI は使用ツールだけを指定する（例: `mise exec python -- python3 script.py`）。
  slim runner では不足ライブラリによるツール導入失敗とコマンド本体の失敗を分ける。
- Native Assets を含む Flutter test にはホストの C コンパイラも必要。
  Linux の `No compiler configured on host 'linux_x64'` は Clang の有無を確認する。
  Ubuntu/Debian では `sudo apt-get install -y clang` で導入できる。
- 未取得の platform artifact は `mise exec -- flutter precache --linux` など対象だけ取得する。
- iOS は `mise exec -- flutter config --enable-swift-package-manager` を有効にする。
  worktree の `rsync ... SourcePackages ... No such file or directory` は、実行する package 内で
  `mkdir -p build/ios/SourcePackages build/macos/SourcePackages` を実行して再試行する。

checkout の `submodules: true` も `recursive` も private backend を取得するため、
通常の Flutter 解析・テストには指定しない。backend が必要な作業はその指示を別途読む。
再帰取得が本当に必要なら、GitHub App のインストール先とトークンの `repositories` に
全 private repository を含める。`Repository not found` はトークン範囲も確認する。

## 解析の実行単位と CI 注釈

```sh
# root から package 全体を解析する
mise exec -- dart analyze app --fatal-infos --format machine --plugins
mise exec -- dart run melos run analyze
# 自作ルールを変更した場合は tools/eqmonitor_lints_plugin 内で実行
mise exec -- dart test
```

- `dart analyze` は、信頼済みでない analyzer plugin を実行しない（Dart 3.15.0-154.0.dev で確認）。
  `CI` 環境変数がある場合だけ既定で実行するため、ローカルでは `--plugins` を付ける。
  付けないと「not trusted」の通知だけが出て、自作ルールと Hooks の診断なしで成功する。
- ファイル・サブディレクトリ指定では自作 plugin の診断が抜けることがある。
  package 全体の結果を保存してから必要箇所を絞り込み、終了コードも確認する。
- `plugins:` は workspace ルートの `analysis_options.yaml` に宣言する。
  `app/analysis_options.yaml` はそれを include する。内側の `plugins:` は無視される。
- 公開版の analyzer plugin は `version:` を完全一致で固定する。`flutter_hooks_lint_plugin` を `^0.8.0` にしていたところ、2026-11-28 公開の 0.8.1 で `exhaustive_keys` の判定が変わり、`--fatal-infos` の CI が全 PR で落ちた。更新は lint 修正と同じ PR で行う。
  `exclude` は宣言元からの相対パスなので、app の native 除外は app 側に置く。
- 現行の自作 plugin は `tools/eqmonitor_lints_plugin` で、workspace に含まれる。
  analysis server は全 plugin を合成 package で解決するため、workspace の analyzer override
  だけでなく `flutter_hooks_lint_plugin` と両立する plugin 側の依存制約も必要。
- `packages/eqmonitor_lints/lib/analysis_options.yaml` は空の共通 baseline、
  `lib/recommended.yaml` は明示採用する strict 設定。include 先を統合すると適用範囲が変わる。
  他 package の plugin 適用範囲はその `analysis_options.yaml` も確認する。
- CI は固定 SDK の `dart analyze` と `.github/problem-matchers/dart-analyzer.json` を使う。
  machine 出力は `SEVERITY|TYPE|CODE|FILE|LINE|COLUMN|LENGTH|MESSAGE`、FILE は絶対パス。
  SDK 更新時は実出力を確認し、`--fatal-infos` を維持する。注釈用の別 SDK や `checks: write` は不要。
- analysis server の送信失敗が原因なら `DASH__SUPPRESS_ANALYTICS=true` を指定する。
  plugin の setup error / `RangeError` は解析完了ではない。部分解析の成功だけで全体を合格にしない。

## 自作ルールの解消・移行

- テストの `test` / `integration_test` / `test_driver` 除外は `LintTargetScope` が担当する。
  標準 lint まで止まる `analysis_options.yaml` の全体除外で代用しない。
- トップレベル関数の自動許可は `main`、`@riverpod` / `@Riverpod`、
  第1引数が文字列リテラル `'vm:entry-point'` の `@pragma` のみ。
- カスタム Hook は理由付き `// ignore: eqmonitor_lints_plugin/avoid_top_level_functions`、
  または static メソッドにできる。Hook の動作条件は build 中の呼び出し順序・回数の維持であり、
  トップレベルであることではない。`use` 接頭辞だけの一律免除は追加しない。
- `@freezed` モデルと helper class / Provider は専用ファイルへ分離する。
  Provider は `@riverpod` から生成する。新しい Provider 型の検出は `ManualProviderDetection` も確認する。
- `!` は null 伝播、フロー解析、非 null 型への構造変更の順で除去する。
  地震の震度・規模・深さ・座標・種別・時刻・波形を架空の既定値で埋めない。
  `orFailBecause('理由')` は不変条件が保証される場合の最終手段で、機械的に置換しない。
- lint 移行は `mise exec -- dart fix --dry-run app` で確認し、
  `mise exec -- dart fix --apply --code=<diagnostic> app` で対象を限定する。
  変更ファイルだけ `mise exec -- dart format <paths>` で整形し、SDK 差による周辺差分も確認する。
- Primary Constructor の `final` はフィールド宣言になる。通常引数には付けず、
  private な名前付き引数を作らない。型・パターン・コメントを保ち、正規表現で一括移行しない。
  自作ルールの自動提案の条件は `PrimaryConstructorConvertibility` が正本（親クラスなし、唯一の const 無名
  コンストラクタ、初期化子・本体なし、引数は初期化子や late のない final field の `this.x`）。
- 親クラスを持つ class・非 const・enum の明示的なコンストラクタは、標準 lint の
  `use_primary_constructors` を一時的に有効にして `dart fix --apply --code=use_primary_constructors` で移行する。
  この lint はコンストラクタを書いていない class・enum にも `()` を要求するため、常時は有効にしない。
  続けて `initialize_in_field_declaration`、`use_declaring_parameters` の順に適用する。
  逆順では `: _x = x` が private な名前付き引数 `{required final T _x}` へ畳まれる。
  doc comment 付きのコンストラクタは本体のない `this;` が残り、フィールドに付けた `// ignore:` は
  引数へ移動しないため、適用後に差分を確認する。Pigeon の入力ファイルは移行しない。
  `eqmonitor_lints/recommended.yaml` を使う package は、最後に `omit_obvious_property_types` も適用する。
  構文移行では解析に加え、app 内の `mise exec -- flutter build bundle --debug --no-pub`
  で CFE も通し、関連テストを実行する。

生成手順は [code_generation.md](code_generation.md)、テスト環境は [testing.md](testing.md) を参照。
