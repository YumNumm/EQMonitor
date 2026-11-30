# ビルド・配布の残課題

数値は元の優先度。設定の修正と署名済み成果物の検証は分けて完了判定する。

## 900: v3.1.1 のリリースと v2 の端末への v3 更新の強制

- v2 の更新誘導の仕組みと制約は [v2 アプリの更新誘導](../knowledge/legacy_app_update.md) を参照する。
- 未決: iOS 15.0〜17.5 と Android 8〜9 の v2.6.0 は v3 を入れられず、説明文のタグを入れると閉じられないダイアログで止まる。タグを追加する前に、この影響を受け入れるかを決める。受け入れない場合、v2.6.0 向けのタグは入れずに v3.1.1 を出す。

### 版とビルド

- `app/pubspec.yaml` は `3.1.1` に更新済み。正式版 manifest は公開済みの `3.1.0` のままにする。ビルド番号は CI の run number を使い、pubspec には書かない。
- 本番 Release PR は feat のコミットから `3.2.0` を提案するため、`Release-As: 3.1.1` を footer に持つコミットを `develop` へ入れる。
- [ ] footer 付きコミットのマージ後、本番 Release PR が `3.1.1` を提案していることを確認してからマージする。
- [ ] beta 系統も同じ footer を読む。beta Release PR が `3.1.1` など本番と同じ版を提案した場合はマージしない。
- [ ] 防災科研の特許の扱いを確認する（[強震モニタの残課題](160_realtime_monitor_followups.md)）。`realtime_seismic_intensity` は v3.1.1 のバイナリに含まれる。

### リリースノート

- [ ] App Store Connect の「このバージョンの新機能」と Play Console のリリースノートに、v3.1.1 の Release PR に載せた案を登録する。Play の本番は 3.0.4 のため、Android の案は 3.1.0 の内容を含む。Play のリリースノートは 500 文字以内。
- [ ] backend の `packages/changelog` に 3.1.1 を追加する。`src/index.ts` の `CHANGELOG` の先頭に構造化エントリ、`src/content.ts` に本文を入れる。

### ストア説明文のタグ

ストアの説明文はリポジトリで管理していない。App Store Connect と Play Console で手作業で入れる。

- [ ] iOS: v3.1.1 の申請時に、App Store Connect の v3.1.1 の説明文（全言語）の末尾に、独立した行で `[:mav: 3.0.0]` を追加する。説明文は版ごとの項目のため、v3.1.1 の公開と同時に反映される。プロモーション用テキストには入れない。
- [ ] Android: v3.1.1 の本番公開に合わせて、Play Console の「メインのストアの掲載情報」の詳細な説明（全言語）の末尾に、独立した行で `[Minimum supported app version: 3.0.0]` を追加する。Play の説明文は版と独立しており、保存して審査を通った時点で反映される。
- いずれも説明文は 4000 文字以内に収める。タグの文字列はストアページにそのまま表示される。

### 公開後の確認

- [ ] iTunes lookup（`https://itunes.apple.com/lookup?bundleId=net.yumnumm.eqmonitor&country=JP`）の `description` と Play の説明文にタグが入ったことを確認する。
- [ ] v2.6.0 の端末で「無視」「後で」のないダイアログが出ることを確認する。
- [ ] v2.3.3〜v2.5.2 の端末で更新を求めるシートが出ることを確認する。YumNumm/eqapi の `/v3/app_information` の変更は 2026-11-30 に本番（`eqmonitor-prod`）へデプロイ済み。

## 900: Crashlytics の dSYM 受信確認

- [ ] 変更後の CD で `Upload dSYMs to Firebase Crashlytics` が成功することを確認する。CD での自動送信は未検証。
- [ ] Firebase Crashlytics で対象ビルドの dSYM 受信とクラッシュのシンボリケートを確認する。

## 900: iOS 3.0.3 の提出確認

- `app/pubspec.yaml` は `3.0.3-beta.1`、iOS 提出用versionは `3.0.3` に更新済み。正式版 manifest は公開済み `3.0.2` と同期した。
- [ ] 修正を含む新しい署名済み IPA の `CFBundleShortVersionString` が `3.0.3` であることを確認する。旧 `3.0.2` の IPA を再利用しない。
- [ ] App Store Connect へのアップロードと処理完了を確認し、`ITMS-90186` / `ITMS-90062` が解消したことを確認する。再ビルド・アップロードは未実施。

## 900: iOS export の接続失敗からの復旧確認

- `scripts/ci/export_ios_archive.sh` はタイムアウト・明示的な接続断エラー（offline / network connection lost）・App Store Connect 側の一時障害（`Communication with Apple failed`）を最大3回まで再試行する。profile 不足のみ、署名設定エラー、ログ出力の失敗は再試行しない。
- [失敗したCI](https://github.com/YumNumm/EQMonitor/actions/runs/37226055514/job/111505851569)は App Store 用 export に成功し、Ad-Hoc 用で offline と AppIntentExtension の profile 不足が併発した。両 IPA の artifact 保存と iOS 配布は未実行。
- 完了条件: 修正を含むリビジョンで App Store 用・Ad-Hoc 用 IPA の export と artifact 保存が成功し、最終 bundle の entitlement を確認する。配布を伴う再実行は承認後に行い、App Store Connect と Firebase のアップロード結果も別途確認する。

## 950: Android AGP 移行と成果物確認

- 950: `app/android/app/build.gradle.kts` は `StageBundledAssetPackTask` と `variant.sources.assets.addGeneratedSourceDirectory` に移行済み。旧 Provider→SourceSet の build blocker は解消したが、実 SDK で release AAB を作り `assets/platform` の同梱と task dependency を確認する作業は残る。
- app の `gradle.properties` に `android.newDsl=false` / `android.builtInKotlin=false` が残る。app・自前 plugin を公開 DSL / Built-in Kotlin へ移行し、両フラグを削除する。`android.sourceset.disallowProvider=false` による回避は採用しない。
- app の `gradle.properties` / `gradle.ci.properties` は Cronet の namespace 重複を `android.uniquePackageNames=false` で暫定回避する。[upstream issue #1932](https://github.com/dart-lang/http/issues/1932) の解消後に両方から削除し、release Manifest 統合と AAB ビルドを確認する。AGP 10 ではこの無効化設定が使えなくなるため、更新前に解消する。
- 完了条件: app release AAB の内容検査が成功し、legacy opt-out が不要になること。

## 900: Deploy App の並列ビルドと配信順の実run確認

- `wait-for-deploy-turn` job は実リポジトリの run 一覧に対するローカル実行でのみ確認済み。workflow としては未実行。
- 完了条件: merge 後の `develop` push で、待機 job の通過後に配布ノート生成と配信が始まること。連続 merge 時にビルドが並列に走り、配信が run number 順になること。
- 待機中の job は同時実行枠を1つずつ使う。待機 run 数がアカウントの同時実行上限に達すると先頭 run の配信 job が runner を得られず、待機 job の timeout まで止まる。上限値を確認し、必要なら待機数の上限を設ける。

## 900: Google Play versionCode

- `.github/workflows/deploy-app.yaml` は Android の `BUILD_NUMBER` に `github.run_number` を渡し、未定義 `LATEST_BUILD_NUMBER` の死んだ計算も残る。以前の1050/1051重複失敗を現在も必ず失敗すると断定せず、Play の現在最大値を取得する。
- 最新値＋1、十分な offset、日時方式のいずれかを運用として決め、再実行・並列実行でも既使用値を再利用しない採番に統一する。
- 完了条件: 不要な計算/出力を削除し、生成 AAB の versionCode が既存最大値を超え、実際の Play upload が成功する。

## 900: 3.0.1 のリリース確認

- [ ] アプリ名の修正を含む変更をマージし、`Release-As: 3.0.1` をマージ後のコミットメッセージにも残す。自動生成される本番 Release PR が 3.0.1 になったことを確認してからマージする。
- [ ] 新しい配布用 IPA の表示名が `EQMonitor`、バージョンが `3.0.1` であることを確認する。Android AAB の表示名とバージョンも確認する。
- [ ] iOS / Android の実機でホーム画面のアプリ名を確認し、App Store / Google Play の公開状態が 3.0.1 になったことを確認する。

## 900: iOS ATT 利用目的キー削除後の提出確認

- [ ] 修正を含む配布用 IPA の `Payload/Runner.app/Info.plist` に `NSUserTrackingUsageDescription` が含まれないことを確認する。ソースのキー削除のみ確認済みで、配布成果物は未検証。
- [ ] 新しいビルドを App Store Connect にアップロードし、そのビルドを審査対象に選択して警告の解消を確認する。アップロードと審査画面での確認は未実施。
- 設定と申告の確認先: [ストア申告チェックリスト](../beta/privacy-store-declarations.md#22-attapp-tracking-transparencyの設定)。

## 900: 広告削除後の配布確認

- [ ] iOS simulator / Android debug の全体ビルドを空き容量のある環境で完走させる。ローカル実行は `No space left on device` で停止し、ネイティブのリンク・起動は未検証。
- [ ] 署名済み IPA / AAB に Google Mobile Ads SDK と広告設定が含まれないことを確認する。iOS は `GADApplicationIdentifier` / `SKAdNetworkItems`、Android は AdMob の `APPLICATION_ID` と広告 SDK 由来の権限を確認する。
- [ ] iOS / Android の実機で設定・地震詳細・Pro の説明に広告表示と広告非表示の設定が残っていないことを確認する。
- [ ] 広告削除を含む版の公開に合わせ、App Store Connect / Play Console の広告・データ収集の申告を残存 SDK の実態に合わせて見直す。Console の変更・公開は未実施。

## 860: iOS cold archive の actool

- 対象: `app/ios/Runner.xcodeproj/project.pbxproj`、`app/ios/AppIcon-dev.icon` / `AppIcon.icon`、`.github/workflows/deploy-app.yaml`。
- clean DerivedData での `CompileAssetCatalogVariant thinned` / actool クラッシュを再確認する。
- `ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS = YES` が残るため、未使用の代替アイコンを同時コンパイルする必要性を確認し、不要なら設定を整理する。
- 完了条件: 新しい専用 DerivedData で archive が成功する。warm cache の成功だけで閉じず、失敗時の生 xcodebuild log を保存する。

## 860: Xcode 27.0 正式版でのストア提出確認

- 配布 workflow は Xcode 27.0 / `27A266a` と iOS SDK 27.0 に固定済み。変更後の署名済みビルドとストア提出は未確認。
- 完了条件: 新しいビルド番号で再ビルドし、CI の Xcode・SDK 検査と App Store Connect の処理が成功する。ベータ版 Xcode を理由に提出を拒否されないことを確認する。

## 300: iOS extension の版番号

- `app/ios/Runner.xcodeproj/project.pbxproj` の Runner は1287、extension は1という固定値が残る。各 target の `CURRENT_PROJECT_VERSION` / `MARKETING_VERSION` を Flutter の build number/name と同期する。
- 完了条件: archive 内の Runner・Widget・AppIntent・FcmService 各 Info.plist が一致し、`ValidateEmbeddedBinary` の不一致 warning が消える。

## 300: production アイコン

- `IS_PRODUCTION=true` 時に `APP_ICON=AppIcon` を強制する設定は実装済み。production archive と実機での表示は未検証。
- SOPS `.env.json` の `DART_DEFINE_PRODUCTION` は `APP_NAME=EQMonitor` に修正済み。CI が復号する設定で、iOS の表示名に使う。配布成果物と実機での表示は未検証。
- 完了条件: production archive の選択アイコン/表示名と実機でのアイコン表示を確認する。

実機での pack 検証は [Asset Pack](850_asset_pack.md)、Widget の OS 別検証は [Apple 拡張](930_apple_extensions.md) を参照。

## 800: ネイティブ HTTP の端末検証

- `NativeDioFactory` の URLSession / Cronet 通信について、HTTP/2・HTTP/3 対応の接続先で端末が実際に選択した通信規格を確認する。HTTP/3 非対応の回線・接続先でも通信が完了することを確認する。
- Android の Cronet provider がすべて無効な環境で `IOHttpClientAdapter` に切り替わることと、通常の通信・TLS エラーで fallback しないことを確認する。
- Better Auth のログイン・ログアウト・Cookie 更新、強震モニタの連続取得、headless 位置同期を実機で確認する。再取得・画面の再表示・provider 無効化後にネイティブ接続が残らないことも確認する。
- Dio と `NativeAdapter` の標準処理で、応答停止・本文受信停止・キャンセル時の完了と、認証・オンボーディングの待機表示が解除されることを実機で確認する。
- 未検証: Android / iOS の配布用ビルドと実機通信。

## 800: 起動時の通信削減の端末確認

- 起動時の通信を減らす変更（デバイスのロール・通知スロット・揺れ検知設定・端末トークン・強震モニタ・Asset Pack）は、Dart の自動テストと解析だけを確認した。実測ではなくコードの読解に基づく変更で、端末での通信本数は未計測。制約は [API とデータ](../knowledge/api_and_data.md)、[通知と位置情報](../knowledge/notification_location.md)、[Push と認証](../knowledge/push_and_auth.md) を参照する。
- 未検証: 2 回目以降の起動で `GET /v2/device/me`・`GET /v2/device/me/settings/shake-detection` が出ないこと、`GET /v2/device/me/settings/slots` が起動を待たせず裏で 1 回だけ出ること、Asset Pack の要求に `x-eqmonitor-device-id` が付かないこと。
- 未検証: 現在地の通知スロット・揺れ検知の現在地条件がある端末で、端末の再起動後・OS 終了後にも位置情報の監視と headless 位置同期が続くこと。現在地スロットの削除で監視が止まること。
- 未検証: Admin 端末で設定画面のアプリアイコンをダブルタップするとデバッグメニューが表示され、Admin を外した端末は次回の起動で非表示になること。取得できたときの触覚の強さ・体感。
- 未検証: iOS の Pro ユーザーで、起動時に Widget の Pro 表示・任意地域が一時的に消えず、タイムライン再読み込みの回数が減ること。機内モードの起動でも前回の表示が残ること。
- 未検証: 端末のロック中に起動した場合（位置情報による再起動など）に、ロック解除後の通信へ端末 ID・認証ヘッダーが付くこと。

## 800: API再生成後の配布ビルドと既存テスト

- Backend mainの正規OpenAPIからDart APIを再生成後、Android arm64 releaseのDart kernel生成は確認済み。Android SDK・Apple SDKがない環境のため、GradleによるAABとiOS archiveはCIで再確認する。
- `app/test/feature/notification/data/logic/notification_delivery_log_detail_builder_test.dart` の3件は、既存の表示変更（ミリ秒表示・成功時の結果行非表示・失敗文言とエラー詳細非表示）に期待値が追従していない。`1dea1519d` の変更意図を確認して整理する。API生成・テスト通知の変更とは独立した不一致。

## 800: beta タグのベータ配布専用ビルドの実機確認

- `v*-beta.*` タグの iOS・Android ビルドを dev アイコン・常時無料版にする変更は、ポリシースクリプトの回帰テスト、`extract_dart_defines.sh` の単体実行、Android debug APK のアイコン解決、Dart の解析と既存テストだけを確認した。制約は [配布・Release Please・CI 運用](../knowledge/delivery_ci.md) を参照する。
- 未検証: beta タグの TestFlight ビルドでホーム画面のアイコンが `AppIcon-dev` になること。`develop` push・手動実行のビルドが本番アイコンのままであること。
- 未検証: beta タグのビルドで、Pro 購入済みの Apple ID でも無料版として表示され、Paywall の購入・復元が無効になること。
- 未検証: beta タグの Play `external` ビルドで、ランチャーのアイコンが `ic_launcher_dev` になり、購入済みの Google アカウントでも無料版になること。テーマアイコン（monochrome）の表示。
- Android の `ic_launcher_dev` は iOS の `AppIcon-dev.icon` の SVG 素材から adaptive icon として組み直している。ランチャーごとのマスク形状での見え方は未検証。
