#if !IS_PRODUCTION
//
//  AppIntentExtension.swift
//  AppIntentExtension
//
//  Created by ryotaro.onoue on 2026/07/03.
//

import AppIntents

struct EQMonitorShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: GetLatestEarthquakesIntent(),
            phrases: [
                "\(.applicationName)で最新の地震を確認",
                "\(.applicationName)で地震情報を見る",
            ],
            shortTitle: "最新の地震",
            systemImageName: "waveform.path.ecg"
        )
        AppShortcut(
            intent: GetEarthquakesNearMeIntent(),
            phrases: [
                "\(.applicationName)で保存地域の地震を確認",
                "\(.applicationName)で保存地域の地震を見る",
            ],
            shortTitle: "保存地域の地震",
            systemImageName: "location"
        )
        AppShortcut(
            intent: SearchEarthquakeHistoryIntent(),
            phrases: [
                "\(.applicationName)で地震を検索",
                "\(.applicationName)で過去の地震を調べる",
            ],
            shortTitle: "地震を検索",
            systemImageName: "magnifyingglass"
        )
    }
}

#endif
