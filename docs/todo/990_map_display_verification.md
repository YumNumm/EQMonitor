# 地図の描画・操作・実機検証

実機での可視出力と性能は未検証。

## 990: PowerVR GPU での地図の停止・推計震度の実機確認

- 対象: fork の `maplibre_native`（`addImage` の CPU デコード）と maplibre-native-ffi（`color-relief` のパッチ、Android OpenGL ES 版のアーカイブ）。
- 2026-11-25、Pixel 11 Pro Fold（PowerVR CXTP、Android 17 Beta DP11）の arm64 debug build で、地震詳細の画像登録と全レイヤーの追加、バックグラウンド → 復帰（5 回）、推計震度の表示を確認した。原因は [MapLibre の知見](../knowledge/maplibre.md) を参照。
- 残り: release / profile build と Play 版での確認、armeabi-v7a・x86_64 の実機確認、Pixel 10 での確認。Flutter のエンジン側（flutter/flutter#186573）が直ったら、CPU デコードを外すか決める。
- Android のマニフェストに `eqmonitor://` スキームの intent-filter がなく、`adb shell am start -d eqmonitor:///...` は解決できない（Activity を明示すると届く）。意図した構成か確認する。

## 800: タイル境界の直線の実機確認

- iOS シミュレータでタイル境界の両側に出ていた直線は、`maplibre_native_ffi` を fork のビルドへ override して解消した。経緯は [MapLibre の知見](../knowledge/maplibre.md) の「PMTiles と native 障害の切り分け」を参照。
- iOS 実機と Android で、ズーム 10・熊本付近（北緯 32.8 / 東経 130.7）と九州の広域表示に直線が出ないことを確認する。実機は upstream のビルドのままで、コード上は該当しないが未検証。

## 800: 区域アイコンの配信と実機確認

- 対象: `app/lib/feature/earthquake_history/ui/layer/earthquake_history_area_icon_layer.dart`、backend `tools/base-map-pmtiles/label_points.py`。
- 点層 `areaForecastLocalELabel` / `areaInformationCityQuakeLabel` を含む Asset Pack は未配信。配信して同梱 Pack を更新するまで、アイコンは描画されない。
- ホームの区域名・市区町村名ラベルは、配信中の Pack に点層が無いためポリゴン層に描いており、タイルで分かれた断片ごとに同じ名前が並ぶ（東京都23区など）。点層と `rank`（backend YumNumm/eqmonitor-backend#1585）を含む Pack を配信すると、アプリは自動で点層に切り替える。配信後に、実データ・実機で zoom ごとの出し分けと `rank` の閾値（`HomeMapLabelLayerBuilder`）を確認する。
- 2026-11-23 に iOS Simulator で、ローカル生成の `all.pmtiles` を同梱した検証用画面（固定の震度データ）を表示した。細分区域・市区町村のアイコン描画、zoom による切替、観測点表示中の非表示、点層のない現行 Pack で例外が出ないことを確認した。実データ・実機・Android は未検証。
- 同じ検証で、Pack を差し替えた直後の初回起動だけ、地図を操作するまで市区町村のアイコンが出なかった（3 回中 1 回）。原因は未特定。再現条件を調べる。
- 隣接する区域のアイコンが重なると、大きい震度から順に配置した残りが隠れる。震度 4 の隣の震度 3 が隠れ、離れた震度 1 が残る場合がある。許容するか決める。
- 残りの確認: 新しい Pack で、全国表示に細分区域のアイコンが出ること、`regionToCity` と `stationMinZoom` で切り替わること、長周期表示・設定の切替・テーマ変更後の表示を iOS/Android で確認する。
- 設定シートの「市区町村に切り替える縮尺」「観測点に切り替える縮尺」は analyze と既存テストのみで、実機での操作は未確認。縮尺を変えた直後に、新しく範囲に入った zoom で区域アイコンが出ない不具合（iOS 実機で報告）へ、layer id の世代番号で対処した。対処後の実機確認は未実施で、観測点（縮尺を下げた直後）も同じ手順で確認する。`stationMinZoom` の既定値を 6 から 8 に上げたため、未変更のユーザーは z6〜8 で観測点の代わりに市区町村のアイコンを見る。この見え方も実機で未確認。
- `areaIconSize` の既定値 0.13 と衝突時の間引き具合は未調整。デバッグシートで実機の見え方に合わせる。
- 離島・飛び地は 1 区域 1 点（最大のポリゴン）。天草・芦北、五島、十島村、檜山地方、上島町などの位置を地図で確認し、必要なら backend の `LABEL_PART_HINTS` へ追加する。
- 完了条件: 上記を実機で確認し、震度データベース表示・市区町村別最大震度・EEW 予報区域へ展開するかを決める。
- `packages/jma_map/bin/jma_map.dart` の `polylabel2D` は精度が既定の 1.0（度）で、`app/assets/jma_map.pb` の点の大半が bbox の隅にある。精度を指定して再生成する。

## 800: テーマ切替・リサイズ時の地図の作り直し

- ホーム、EEW 詳細、地震履歴詳細、震央分布、地域選択は、テーマ切替で `mapConfigurationProvider` が再読込されるたびに `MapLibreMap` を作り直し、カメラが初期位置へ戻る。ホームは `ValueKey(constraints.biggest)` により、表示領域の大きさが変わるたびにも作り直す。市区町村別最大震度と表示範囲選択は style の差し替えへ移行済み（2026-11-23、iOS Simulator で確認）。
- 残りの画面を移行する前に、次のレイヤーを style の差し替えへ対応させる。いずれもコードの読解による指摘で、実機での再現は未確認。
  - 新しい `StyleController` へ直接切り替わると、古い cleanup が共有の `disposed` / `isInitialized` を後から書き換え、以後の更新が止まる: `eew_ps_wave_layer.dart`、`eew_estimated_intensity_layer.dart`、`eew_warning_regions_layer.dart`、`eew_hypocenter_layer.dart`、`shake_detection_layer.dart`、`eew_simulation_ps_wave_layer.dart`。
  - 送信済み GeoJSON のキャッシュを新しい `StyleController` で破棄しない: `eew_ps_wave_layer.dart`、`shake_detection_layer.dart`。
  - cleanup が世代を確認せず固定 ID を削除する: `eew_forecast_region_layer.dart`（配色・明暗）、`earthquake_history_area_icon_layer.dart`（アイコン画像・設定）、`earthquake_history_details_estimated_intensity_layer.dart`（配色・タイル URL）。
- 次の 2 つは style の差し替えと無関係に、現行の構成でも layer が消える可能性がある。再現を確認する。
  - `hypocenter_pmtiles_layer.dart`: 配色モードの切替、経過時間表示の 10 分ごとの更新、アーカイブ選択の変更。
  - `kyoshin_monitor_observation_layer.dart` の観測点名ラベル: 観測点サイズの変更。
- `intensity_icon_provider.dart` と `shindo_db_intensity_icon_provider.dart` は OS の明暗（`brightnessProvider`）を監視する。アプリの明暗を固定していても、OS の切替でアイコンを再生成する。
- 観測点アイコンは生成時の端末ピクセル比で描画する。ピクセル比の異なる画面へ移動すると、アイコンの大きさと観測点名ラベルの位置がずれる。
- 地域選択は地図を作り直すが、テーマ切替後に「地図を読み込めませんでした」と表示される不具合は `region_selection_map_layer.dart` の cleanup で修正した（2026-11-23、iOS Simulator で確認）。
- 地域選択で都道府県を選んで拡大すると、塗りと輪郭にタイル境界の筋が出る（テーマ切替の有無によらない）。原因は未調査。
- 市区町村別最大震度の塗りは、style の差し替え後の再表示を実データで未確認（検証環境で API が 403 を返したため）。選択枠は両方向の切替で残ることを確認した。
- BasicModalSheet の回転は iPhone のシミュレータで確認した。iPad のウィンドウサイズ変更とキーボード表示時の位置は未確認。

## 800: 地震履歴の観測点キャッシュの実機性能確認

- Android の profile/release で、観測点の多い地震詳細を移動・拡大縮小し、通常震度・長周期・震度DBの表示とフレーム時間を確認する。GeoJSON の再生成抑止による実機での改善幅は未計測。
- 観測データ・配色・表示種別の変更と地図の再作成で最新データが表示されることを確認する。

## 790: 推計震度の色分け選択と強震モニタ配色の実機確認

- 対象: `app/lib/feature/earthquake_history/ui/components/estimated_intensity_display_settings.dart`、`earthquake_history_map_legend.dart`、`earthquake_history_details_estimated_intensity_dem_layer.dart`。
- 推計震度カードの「色分け」（震度階級・グラデーション・強震モニタ）と「観測点を重ねて表示」は、analyze・既存テスト・Widget の画像出力で確認した。地図の `color-relief` へ強震モニタ配色が反映されること、凡例の色と地図の色が一致することは iOS/Android とも未確認。
- 強震モニタ配色の凡例は計測震度 3.5〜7.0 を切り出し、目盛りは 4〜7。範囲と向き（横）を実機の見え方で決める。

## 790: 強震モニタ観測点の震度アイコンの実機確認

- マップレイヤーのデバッグ欄で「強震モニタの震度アイコン」を有効にし（既定は無効）、リアルタイム震度 0.0 以上の観測点が震度アイコンに切り替わり、0.0 未満と震度以外のデータ種別では従来の円のまま表示されることを iOS/Android で確認する。filter と `icon-image` の `step` 式の native 変換は未検証で、例外が出る場合は解析 isolate で画像 ID を property に書き出す方式へ切り替える。
- リプレイで観測点の多い地震を再生し、`kmoni.updateGeoJsonSource` の所要時間とフレーム時間を確認する。シンボルの毎秒再レイアウトの負荷は未計測。
- 文字入りアイコンへ切り替える zoom（`KyoshinMonitorObservationLayerBuilder.iconTextMinZoom`）と `icon-size` は暫定値。円の直径と見比べて調整し、テーマ変更・観測点サイズ変更・観測点フィルター併用後の表示も確認する。

## 780: EEW と強震モニタの描画順の実機確認

- Home で、P/S 波の線と震源マーク（点滅中を含む）が強震モニタ観測点より上に表示されることを iOS/Android で確認する。EEW 開始・終了、marker サイズ・枠設定変更、強震モニタ再有効化、P/S 波の表示切替、テーマ変更後も同じ順序を保つことを確認する。
- S 波の塗りつぶしの位置・透明度と、警報区域の塗りつぶしが観測点の下に表示されることを確認する。native の可視出力は未検証。

## 780: 市区町村別最大震度の選択枠と詳細シートの表示確認

- 詳細シートの一覧が画面下端まで描画され、末尾までスクロールするとホームインジケーター・ナビゲーションバーと最終項目が重ならないことを iOS/Android 実機で確認する。横画面での左右の安全領域とシートの拡大・縮小も未検証。
- 地図タップでカメラが動かず、上部パネルが全国の見出しのまま変わらないこと、詳細シート見出しの震度アイコン・市区町村名・閉じるボタンが縦中央で揃うことを iOS/Android の native 地図で確認する。変更後の native 可視確認は未実施。
- 大崎市など東北の市区町村、小さい市区町村、文字拡大、画面回転、シートの拡大・閉じる操作で枠の表示と操作を確認する。最大震度APIの取得前・失敗時も選択枠を確認する。
- 地震詳細の市区町村ポップアップから開いたとき、初期カメラで選択枠が詳細シートの上に収まることを iOS/Android で確認する。Android でタップ直後に枠とシートが出ることも確認する。native の可視確認は未実施（同一レイヤー定義の描画は MapLibre GL JS でのみ確認）。

## 780: 共通地域選択の実機確認

- `app/lib/feature/region_selection` の一覧・地図・単一／複数選択は自動テストで確認する。iOS/Android の native 地図表示と hit test は未検証。
- Asset Pack v0.1 を使い、都道府県・観測用／通知用細分区域・市区町村・震央領域のタップと選択highlightを確認する。通知地域では横浜が神奈川県東部 `360`、小田原が西部 `361` となり、一覧・地図・保存後の地域が一致することを確認する。震央の海域、境界上の複数候補、地図領域のない地名の一覧選択、旧packの案内も確認する。
- 種別・一覧／地図切替、連打、選択解除中のlookup完了、戻る、theme変更、background復帰で選択が復活せず、layer重複・例外がないことを確認する。
- 小画面・文字拡大で選択確認欄と候補ボタンが操作できることを確認し、端末・OS・build modeと結果を記録する。
