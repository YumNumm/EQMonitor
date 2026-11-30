# v2 アプリの更新誘導

2026-11-29 に v2 系の各タグ、公開中のストア情報、`api.eqmonitor.app` の応答と照合した。
v2 系の端末に v3 への更新を促す手段は版ごとに異なり、すべての v2 を一律に止める方法はない。

## 版ごとの仕組み

| 版 | 仕組み | 強さ |
| --- | --- | --- |
| v2.0.0〜v2.3.2 | なし。API クライアントに `getAppInformation` の定義だけがあり、アプリからは呼ばれない。 | なし |
| v2.3.3〜v2.5.2 | ホームの `UpdateWidget` が `GET /v3/app_information` を取得する。最低版と最新版の両方が手元の版より新しいとき、更新を求めるボトムシートを出す。最新版だけが新しいときはホームにバナーを出す。 | 弱い。`isDismissible: false` だけで、下へのスワイプと Android の戻るで閉じられる。表示は起動ごとに1回。 |
| v2.6.0 | upgrader 10.3.0 の `UpgradeAlert`。ストアの版が手元の版より新しいと更新ダイアログを出す。ストアの説明文に最低版のタグがあると「無視」「後で」を消し、背景のタップと戻るも無効にする。 | 強い。閉じられず、アプリに戻るたびに再判定する。 |

## v2.6.0: ストア説明文の最低版タグ

- iOS は App Store の説明文に `[:mav: 3.0.0]` を書く。upgrader は iTunes lookup の `description` だけを読むため、プロモーション用テキストでは効かない。説明文は版ごとの項目なので、新しい版の申請時に入れる。
- Android は Play の説明文に `[Minimum supported app version: 3.0.0]` を書く。upgrader は Play のページの HTML から版と説明文を読む。
- 参照するストアの国は端末の地域設定で決まり、地域のない locale は US になる。タグは全言語の説明文に入れる。
- 英語・米国の Play ページでは版の解析に失敗し、ダイアログ自体が出ない。日本向けのページでは版と説明文を取得できる（2026-11-29 に upgrader 10.3.0 の解析コードを実ページに対して実行して確認）。
- タグの文字列はストアページにそのまま表示される。
- upgrader のストア経由の判定は端末の OS を見ない。v3 は iOS 17.6 / Android 10（minSdk 29）以上、v2.6.0 は iOS 15.0 / Android 8（minSdk 26）以上で動く。iOS 15.0〜17.5 と Android 8〜9 の v2.6.0 は、ダイアログを閉じられず更新もできない。
- `appInformationProvider` は定義だけで呼ばれず、API 経由の誘導は効かない。`shorebird.yaml` はあるが、CI は `flutter build` で作っているため、パッチ配信はできない見込み（Shorebird の管理画面では未確認）。

## v2.3.3〜v2.5.2: `/v3/app_information`

- 応答は [YumNumm/eqapi](https://github.com/YumNumm/eqapi) の `apis/eqapi/src/api/v3.ts` に直書きしている。本番は Cloudflare Workers の `eqmonitor-prod` で、`api.eqmonitor.app` がこの Worker の応答を返す。配布した v2 の接続先は CI シークレット `ENV` の `REST_API_URL` で決まる。
- シートは `{ios,android}_minimum_version` と `{ios,android}_latest_version` の両方が手元の版より新しいときだけ出る。シートの見出しは最新版、本文は `force_update_message` を表示する。
- `{ios,android}_download_url` が null だと、アプリは終了済みの Firebase Dynamic Links（`eqmonitor.page.link`）を開く。必ず値を入れる。
- v2 は `x-operation-system-version` ヘッダーに `Platform.operatingSystemVersion` を送る。OS ごとの形式は未確認で、OS による出し分けには使っていない。
