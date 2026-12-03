# EQMonitor agent guide

`AGENTS.md` is a symlink to `.agents/index.md`; edit this target and preserve the link.

## Repository boundaries

- Root `pubspec.yaml` defines the Dart workspace and Melos tasks: `app`, `packages/*`, and `tools/*`. Root `package.json` is Markdown tooling, not the backend workspace.
- Startup is `app/lib/main.dart` → `AppBootstrap.run()` → `app/lib/app.dart`. Features live in `app/lib/feature/` (singular); shared startup, realtime wiring, and preferences live in `app/lib/core/`.
- `backend/` is a private Git submodule; read its instructions before backend work. App/API unit tests do not require it; avoid blanket recursive submodule initialization for app work.

## Setup and commands

- Use `mise exec --` for every Flutter/Dart command. Toolchain pins are in `mise.toml` / `mise.lock`; resolved Dart dependencies are in `pubspec.lock`.
- Bootstrap from the repository root in order:
  ```sh
  mise install
  mise exec -- dart pub get --enforce-lockfile
  mise exec -- dart run melos bootstrap
  ```
- For iOS, enable SPM: `mise exec -- flutter config --enable-swift-package-manager`.
- Run Flutter from `app/`. With the separately supplied root `environment/.env.dev` available: `mise exec -- flutter run --dart-define-from-file=../environment/.env.dev`. Paths are relative to the working directory; `.vscode/launch.json` currently omits the `../`.
- 同梱 Asset Pack は root で `mise exec -- tool/asset_pack/stage_from_r2.sh --target bundled` を実行して配置する。iOS native 用は `--target ios-native`、両方は `--target all`。公開 R2 配信を使い、旧 GitHub Release 用スクリプトや `GH_TOKEN` は不要。iOS の slim JMA parameter はコミット済み。
- Use workspace-pinned Melos via `mise exec -- dart run melos ...`; do not globally activate Melos. Add dependencies from the owning package with `mise exec -- flutter pub add <package>`.
- Codegen in the affected package: `mise exec -- dart run build_runner build --delete-conflicting-outputs`. Workspace codegen: `mise exec -- dart run melos run rebuild`. The current `generate` task references undefined `generate:dart` / `generate:flutter` tasks.
- API contract regeneration is separate: from `packages/eqmonitor_api`, run `mise exec -- dart run bin/generate.dart`. It requires `backend/api/api/openapi.json`, replaces `lib/src`, and applies compatibility patches before build_runner; direct `swagger_parser` skips these patches.
- Generated Dart files are committed. Do not hand-edit `*.g.dart`, `*.freezed.dart`, or special `.*.dart` files. Do not revert unrelated generator output without user confirmation; see `.cursor/rules/generated-file-editing-rules.mdc`.

## Focused verification

- 修正依頼では、回帰テストを含む自動テストの新規作成や TDD（テスト駆動開発）は不要。ユーザーが明示的に依頼した場合のみ行い、テスト先行や RED → GREEN の証跡を修正の前提にしない。詳細は `docs/knowledge/test_strategy.md` を参照する。
- CI app analysis, from root: `mise exec -- dart analyze app --fatal-infos --format machine --plugins`. Analyzer plugins run by default only when `CI` is set, so keep `--plugins` locally. Workspace analysis: `mise exec -- dart run melos run analyze`.
- From `app/` or a Flutter package: `mise exec -- flutter test test/path_test.dart --dart-define=CI=true`. From a pure Dart package: `mise exec -- dart test test/path_test.dart`.
- Workspace tests: use the CI-equivalent command below. `melos run test` has a known Flutter/Dart package-filter issue; see `docs/knowledge/testing.md` for separate execution.
  ```sh
  mise exec -- dart run melos exec --dir-exists=test --concurrency=4 -- 'mise exec -- flutter test --dart-define=CI=true --file-reporter="json:test_report.log"'
  ```
  Keep the command after Melos `--` as one quoted string; otherwise nested `mise exec` can misparse Flutter flags.
- Pure Dart suites: run `mise exec -- dart test` in `packages/eqmonitor_api` or `tools/eqmonitor_lints_plugin`. The latter is in the workspace despite a stale CI comment; root `analysis_options.yaml` enables it alongside Flutter Hooks linting.
- Native shared logic: from root, `xcodebuild -project app/ios/Runner.xcodeproj -scheme WidgetModelsTests -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test`. Fresh worktrees need generated Flutter/Xcode configuration; see `docs/knowledge/20260910_app_intents_snapshot_contract.md`. Flutter CI does not run this suite.
- Format touched Dart files with `mise exec -- dart format <paths>`. Markdown: `mise exec -- pnpm exec textlint <paths>`; `.agents/**` is ignored, so lint this guide through `AGENTS.md`.
- 緊急情報の判定、データ変換、状態遷移、通知条件、永続化、障害修正にも上記の方針を適用する。変更に関連する既存テストや静的解析で確認し、テストを新規作成しない理由の説明は不要。

## Code comments

- コード内のコメントは原則として書かない。doc comment も同様で、言語を問わない（Dart・Swift・Python・シェルなど）。
- 読んだだけでは分からない非自明な理由・制約がある場合のみ、簡潔に書く。処理の言い換え、変更の経緯、作業メモは書かない。
- 仕組みや経緯の説明が要るときは、コードではなく `docs/knowledge/` の該当文書へ書く。

## Rules to read before changing code

- Dart: `.cursor/rules/flutter-rules.mdc` and `.cursor/rules/data-layer-architecture-rules.mdc`. Key departures from defaults: generated Riverpod providers, Hooks instead of StatefulWidget, Riverpod 3 Mutation for notifier side effects, provider-only files, and external access through Repository/DataSource. Pass `ref`/`context` only at the designated Action/flow boundaries, never into Action constructors.
- No null assertions, `print()`, or broad `dynamic`/`Object` types except the documented `Map<String, dynamic>` allowance. Extract logic into injectable classes rather than private methods or Widget helper methods/getters; follow the detailed Flutter rule.
- Preferences: `.cursor/rules/preferences-key-management.mdc`. Keys belong in `SharedPreferencesKey` / `SecureStorageKey` under `app/lib/core/data/preferences/{shared,secure}/`; access goes through `SharedPreferencesDataSource` / `SecurePreferencesDataSource`.
- Never substitute invented fixed or random values for missing earthquake data. EEW display changes must follow `.cursor/rules/eew-depth-forecast-intensity.mdc`: depth and published intensity are independent; unavailable intensity retains a `-` badge.
- Estimated-intensity changes: `.cursor/rules/estimated-intensity-isolate.mdc` (reuse the persistent worker rather than per-frame `Isolate.run()`).
- 未完了の課題は `docs/todo/{3-digit-priority}_{title}.md` に記録する（数値が大きいほど高優先度）。関連する既存 TODO に追記し、完了が確認できた項目は削除する。実機検証待ちは未検証として残す。
- 知見は `docs/knowledge/README.md` を入口に、作業に関係する分野だけ読む。知見・TODO の全件読み込みは不要。新しい知見は既存の分野別文書へ統合し、独立した話題のみ新規作成する。経緯やログは Git 履歴・PR に残し、本文は現行の制約・対処・参照先を中心に保つ。

## Git and GitHub

- Use a separate Git worktree and topic branch from `origin/develop`; publish changes as a PR to `develop`.
- Create PRs/issues only in YumNumm or BosaiNetwork repositories, always explicitly passing `--repo YumNumm/<repo>` or `--repo BosaiNetwork/<repo>`. OpenCode has no Claude hook enforcing this.
- Use `git --no-pager diff` to review changes. Commit in roughly 30–100-line logical units, with an English one-word prefix and concise Japanese description; push after committing.
- `mise install` installs hk hooks via `postinstall`. Stage intended changes before `mise exec -- hk check`: its secret scan uses `gitleaks git --staged`; other checks cover keys, symlinks, conflict markers, workflows, and shell scripts.
