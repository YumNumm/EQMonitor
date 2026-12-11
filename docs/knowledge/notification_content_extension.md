# Notification Content Extension（通知の展開表示）

2026-12-05 更新。対象は `app/ios/NotificationContentExtension/`、`app/ios/FcmServiceExtension/NotificationService.swift`、
`tool/notification_map/build.py`。iOS 27.2 シミュレーターの通知 UI 上で、ローカル通知からの起動・表示・再生を確認した。
リモート通知と署名した実機での動作は未確認。
残りの確認項目は [Apple 拡張の TODO](../todo/930_apple_extensions.md) を参照する。

## 起動条件と通知の購読

- 通知の category が `EEW`・`EARTHQUAKE` のときに起動する（`Info.plist` の `UNNotificationExtensionCategory`）。
  バックエンドが `aps.category` を付ける。付けない版のバックエンドでも起動するよう、
  Service Extension が payload の `type`（`EEW`・`EEW_WARNING`・`EARTHQUAKE`）から `categoryIdentifier` を補う。
- Apple の `UNNotificationContentExtension.didReceive(_:)` の文書は、表示中の通知と同じ `threadIdentifier` の通知が届くと
  `didReceive(_:)` が再度呼ばれるとしている。iOS 27.2 シミュレーターでは、バナーから開いた場合も通知センターから開いた場合も、
  同じ thread・category のローカル通知が配信されても再度は呼ばれなかった。続報の反映は WebSocket を本線とし、通知には頼らない。
- バックエンドは EEW の予報・警報を `EEW:<eventId>`、地震情報を `EARTHQUAKE:<eventId>` の thread に揃える（通知センターでのまとまり用）。
- EEW の通知は全報では届かない（初報・最終報・警報化・取消・震度上昇など）。
- category を `UNUserNotificationCenter.setNotificationCategories` で登録しなくても、通知の category が一致すれば拡張は起動する
  （シミュレーターで確認）。Service Extension が補った category で起動するかは未確認。
- `eventId` が 14 桁の数字でない通知とテスト通知（`isTest`）は API を呼ばず、通知の文面だけを表示する。
- 標準の文面は隠している（`UNNotificationExtensionDefaultContentHidden`）。警報の対象地域などが消えないよう、
  通知のタイトル・本文は拡張が下部に描く。`imageUrl` の添付画像は展開時には表示しない（折りたたみ時のサムネイルは残る想定で、未確認）。
- 取消報はカードだけを出し、地図は出さない。

## データの取得

- 初回と WebSocket の `ready` 受信後に REST で読む。EEW は `/v2/eew/{eventId}` の最大 `serial_no`、
  地震情報は `/v2/earthquake/{eventId}`。どちらも認証は不要。
- `/v2/eew/{eventId}` はエッジで 1 秒（最終報を含むと 3600 秒）キャッシュされる。
  続報は WebSocket の `record` を直接反映し、`serial_no` が大きい報だけを採用する。
- WebSocket は Dart の `eqmonitor_ws_provider.dart` と同じ手順で接続する。チケットの URL に `heartbeat=fixed-v1` を付け、
  `{"type":"ping","pingId":"heartbeat"}` を 15 秒ごとに固定の文字列で送り、サーバーの `ping` には `pong` を返す。
  30 秒受信がなければ張り直す。接続状態は画面に出さない。
- チケットの取得には `x-eqmonitor-device-id` が要る。`flutter_secure_storage` の `device_token`
  （service は `flutter_secure_storage_service`、access group は App Group）を Keychain から読み、JWT の `sub` から端末 ID を取り出す。
  読めなければ WebSocket を張らず、REST と通知だけで動く。App Check のヘッダーなしでチケットが返ることは 2026-12-04 に確認した。
- User-Agent は `APIUserAgent.current` を使う。URLSession の既定値は API のエッジで 403 になる。
- 拡張のプロセスが動くのは通知を展開している間だけ。閉じると接続も止める（`viewDidDisappear`）。
- Apple の文書は Content Extension での通信を推奨していない。取得に失敗しても通知の文面は必ず出す。

## 表示

- EEW のカードは Live Activity の `EewLockScreenView` を `EewContentState` 経由でそのまま使う。
- 現在地欄は、アプリが App Group に書いた `currentLocationRegionCode`（細分区域コード）と、その報の予想震度の区域を突き合わせて出す。
  値の組み立てはバックエンドの `enrichContentStateWithLocation` と同じ（PLUM 法は到達時刻なし）。
  現在地が未保存、または予想震度の区域に含まれないときは現在地欄を出さない。
  保存値はアプリの復帰時とバックグラウンド位置更新時に書かれるため、移動直後は古い区域のままになりうる。
- `EewLiveActivityView.swift` を Widget 以外で使えるよう、`EewLiveActivityWidget` に依存する Preview は
  `EewLiveActivityWidgetPreviews.swift` に分けてある。
- `ContainerRelativeShape` は Widget の外では四角になる。カードに `containerShape` を与えて角丸を揃える。
- 地震情報のカードは Flutter の `EarthquakeHypocenterInformationCard`（`EarthquakeSummaryHeader`）の構成に合わせる。
  背景は最大震度色の不透明度 0.3、最大震度アイコンは 60pt。書体は Live Activity に揃え、M・深さは `SourceMetricsView`、
  地名は GoogleSansFlex、時刻は GoogleSansCode。通知の文面も GoogleSansFlex。遠地地震・火山の種別アイコンは出さない。
- 地図は SwiftUI の `Canvas` で描く。配色はアプリのダークテーマの地図色、震度色は `IntensityValue`（Swift 側の既存パレット）。
  EEW の予想震度は不透明度 0.7、地震情報の観測震度は 0.6 で塗る（Flutter の各レイヤーの既定値）。
- 塗った区域には白の枠線（0.5pt、不透明度 0.8）を引く。Flutter の地震情報の `region-line` と同じ値で、EEW にも同じ枠線を使う。
  区域の境界線は Flutter の `areaForecastLocalELine` と同じく、ズーム 3 で 0、5 で 0.2、5.5 以上で 1 の不透明度にする。
- 表示範囲は塗った区域と震源を含む最小範囲に余白を足したもの。対象がなければ日本全体。P/S 波の円には追従しない。
  地震情報は、最大震度から 5 段階以内（`!5-`・`!6-` も 1 段階と数える）の区域と震源だけで範囲を決め、弱い揺れの区域で広がりすぎないようにする。
- 地震情報の塗り分けは細分区域（3 桁コード）単位。市区町村単位は Asset Pack の観測点データが要るため対象外。
- P/S 波の円は `tjma2001.csv` を Dart の `TravelTimeDepthMap.getTravelTime` と同じ規則で引く。
  深さが表のキーと一致するときだけ距離を線形補間する。PLUM・取消・発生時刻なし・震源座標なしでは描かない。
- 経過時間は端末の時計で測る。アプリ本体の NTP 補正は使っていないため、端末の時計のずれがそのまま円の半径に出る。
- 円は球面上の 90 頂点の多角形。アプリは Vincenty の式だが、この縮尺では差が見えない。

## 表示までの時間

- iOS 27.2 シミュレーターの Debug ビルドで測った内訳は、拡張のプロセス起動から `viewDidLoad` までが約 1.5 秒、`viewDidLoad` から
  `didReceive(_:)` までが約 0.3 秒、API の応答が 0.35〜0.9 秒。地図データの読み込みは約 20ms、走時表は約 60ms、描画は 0.1 秒未満。
  起動から `viewDidLoad` まではシステム側の処理と長押しの認識を含み、拡張のコードでは縮められない。Release ビルドと実機では未計測。
- 通知を受け取った時点で、カードの枠と塗りのない地図を先に描く。データの到着を待つと最初の描画が API の応答時間だけ遅れる。
- 地図データは `viewDidLoad` で、走時表は緊急地震速報の通知を受け取った時点で、裏のスレッドで読み始める。走時表は地震情報では読まない。
- 地震詳細 API の応答は能登半島地震で約 2MB ある（観測点・電文を含む）。通信時間の大半を占める。

## 地図データ

- `Resources/area_forecast_local_e.topojson` は `app/assets/jma_map.pb` の `AREA_FORECAST_LOCAL_E` から作る。
  `python3 tool/notification_map/build.py` を実行する（`npx` で mapshaper を取得する）。
- 既定値は簡略化 5%、2km² 未満の島を除去、量子化 20000 で、188 区域・約 72KB。
  隣り合う区域の境界は TopoJSON の arc を共有するため、簡略化しても隙間ができない。
- 拡張に同梱するリソースは約 4.9MB。内訳は GoogleSansFlex 4.2MB、走時表 0.6MB、GoogleSansCode 0.1MB、地図 72KB。
- 拡張のメモリ上限は、確認した Apple の文書（Content Extension・Service Extension の 4 ページ）に記載がない。
  シミュレーター上の描画ハーネスでは、地図・走時表の読み込みと 1 回の描画を終えた時点の `phys_footprint` が約 31MB
  （起動直後 20.5MB、地図 +2.4MB、走時表 +0.7MB）。拡張のプロセスそのものの値ではなく、実機では未計測。

## Xcode プロジェクト

- ターゲットは `NotificationContentExtension`（bundle ID は `net.yumnumm.eqmonitor${APP_ID_SUFFIX}.NotificationContentExtension`、iOS 17.6 以上）。
- 自分のフォルダーは synchronized group。`Widget/` のファイルは例外セットで追加し、`Shared/`・フォント・走時表・震源アイコンは
  個別の build file で追加している。`Widget/` や `Shared/` に依存を足したら、このターゲットのビルドも確認する。
- `IntensityValue.swift` が `EQMonitorAPI` を import するため、パッケージをリンクしている。
- entitlement は App Group のみ（`app/ios/NotificationContentExtension.entitlements`）。
  `scripts/ci/sign_ios_archive_for_export.sh` に appex と entitlement の対応を追加してある。対応がない appex があると CI が失敗する。
- 拡張単体のビルドは、このターゲットだけを含む一時 scheme を作って `xcodebuild` する（[ホーム画面 Widget](home_widget.md) と同じ手順）。
- 表示の確認は、拡張と共有ソースを `xcrun -sdk iphonesimulator swiftc` で 1 つの実行ファイルにまとめ、
  `xcrun simctl spawn` で `ImageRenderer` の PNG を書き出す（[Live Activity](live_activity.md) と同じ方式）。
  `EQMonitorAPI` は拡張をビルドした DerivedData の `Build/Products/Debug-iphonesimulator` を `-I` に渡し、同じ場所の `*.o` をリンクする。
  フォント・走時表・TopoJSON・震源アイコンは実行ファイルと同じフォルダーに置く。`NotificationMapView` の `fixedDate` で円の時刻を固定できる。

## デバッグ画面からの確認

- デバッグ画面の「通知の展開表示テスト」（iOS のみ）は Live Activity テストと同じ流れで使う。プリセットか実データ
  （発表中の緊急地震速報・直近の地震）から eventId を選び、「開始」で 5 秒後に届くローカル通知を 1 件予約する。「終了」は未配信の通知を取り消す。
  緊急地震速報が発表されていない地震を EEW として選ぶと、通知の文面だけの表示になる。
  category・`threadIdentifier`・`userInfo` はバックエンドの通知と同じ形で、`debugStep`・`debugStepCount`・`debugIntervalSeconds` を足している。
- 拡張は `debugStep` のある EEW の通知を受けると、その地震の全報を取得し、`debugIntervalSeconds` ごとに第 1 報から最終報へ表示を進める。
  WebSocket で続報が届いたときと同じ表示更新を確認できる。再生中は WebSocket を張らない。
- 再生中は時計をその報の発表時刻へ合わせるため、過去の地震でも P/S 波の円が動く。
- 通知の文面は Dart 側（`DebugNotificationContentMessageBuilder`）がバックエンドの `packages/notification-message` の日本語文面に合わせて組み立てる。
  緊急地震速報は第 1 報、地震情報は震源・震度情報（VXSE53）の形。現在地の予想震度の行は含めない。
- 通知の許可が未決定・仮の許可（provisional）なら、予約時に正式な許可を要求する。アプリは起動時に仮の許可を取るため、
  新規インストール直後はこの状態になる。仮の許可の通知は通知センターにだけ届き、バナーが出ない。
- 通知の識別子は予約のたびに変える。配信済みの通知と同じ識別子で予約すると更新扱いになる。
- アプリが前面のままだと通知が出ないことがあるため、開始後にホーム画面へ戻る。
- ネイティブ側は `Runner/NotificationContentDebugMethodChannel.swift`（`net.yumnumm.eqmonitor/notification_content_debug`）。

## シミュレーターでの自動確認

- 通知の長押しは XCUITest で自動化できる。`com.apple.springboard` の要素から通知の文言を含むものを探し、`pressForDuration:` で展開する。
  スクリーンショットは `XCUIScreen.mainScreen.screenshot` をホストのパスへ書き出せる。
- 通知の許可ダイアログも springboard の「許可」ボタンをタップして進める。`simctl privacy` は通知の許可を扱えない。
- Flutter のデバッグ画面からの操作は Patrol で確認できる。画面を `Navigator` へ直接 push し、プリセットと「開始」をタップして
  `grantPermissionDialogs` で許可し、`pressHome` のあとバナーを下へ `swipe` すると展開表示になる。スクリーンショットは host の `simctl io screenshot` で撮る。
- Patrol の既定ポート（8081・8082）を他のプロセス（OrbStack など）が使っていると、テストが 0 件のまま終わる
  （`Patrol app did not become ready`）。`--test-server-port`・`--app-server-port` で空いているポートを指定する。
- 署名なしのシミュレータービルドには App Group の領域がなく、現在地の保存値を使う現在地欄は確認できない。
- 確認時は `RunnerUITests.m` を一時的に差し替え、起動時の環境変数で通知を予約する処理を `AppDelegate` に一時的に入れて
  `xcodebuild test -workspace ios/Runner.xcworkspace -scheme Runner -only-testing:RunnerUITests/<クラス>` で実行した。どちらもコミットしない。

## 実装上の注意

- `UserNotifications`・`UserNotificationsUI` は `OTHER_LDFLAGS` で明示的にリンクする。Swift の自動リンクはシンボルを参照しない
  フレームワークを省くため、省かれると拡張の起動直後に `EXConcreteExtensionContextVendor _extensionContextClass` でクラッシュする。
- 高さは `UIHostingController.sizeThatFits(in:)` に幅を与えて測り、`preferredContentSize` へ入れる。
  `sizingOptions = .preferredContentSize` に任せると、固有の大きさを持たない地図の高さが 0 に近くなり表示されない。
- `objectWillChange` は値が変わる前に届く。その場で高さを測ると古い内容の高さになり、表示が 1 回しか変わらない地震情報で
  展開表示が潰れることがある。次の run loop でレイアウトを済ませてから測り直す。
- いずれも `ImageRenderer` の書き出しでは見つからない。表示を変えたら通知 UI 上でも確認する。
