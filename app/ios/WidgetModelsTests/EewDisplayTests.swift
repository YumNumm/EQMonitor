//
//  EewDisplayTests.swift
//  WidgetModelsTests
//
//  取消報で誤情報（予想震度・主要動到達カウントダウン）を出さないことを保証する。
//  Lock Screen と Dynamic Island の両方がこの判定を参照しているため、
//  ここを固定しておけば片方だけ抑止し忘れる回帰を防げる。
//

import Foundation
import Testing

struct EewDisplayTests {
    private let arrival = Date(timeIntervalSince1970: 1_704_093_150)

    private func display(
        isCanceled: Bool = false,
        isWarning: Bool = true,
        isFinal: Bool = false,
        serialNo: Int? = 3,
        maxIntensity: IntensityValue? = .sixUpper,
        forecastIntensity: IntensityValue? = .fiveLower,
        arrivalDate: Date? = nil,
        depth: Double? = 10,
        isLowAccuracyDetection: Bool = false,
        isLocationWarning: Bool = false,
        isLocationPlum: Bool = false
    ) -> EewDisplay {
        EewDisplay(
            isCanceled: isCanceled,
            isWarning: isWarning,
            isFinal: isFinal,
            serialNo: serialNo,
            maxIntensity: maxIntensity,
            forecastIntensity: forecastIntensity,
            arrivalDate: arrivalDate ?? arrival,
            depth: depth,
            isLowAccuracyDetection: isLowAccuracyDetection,
            isLocationWarning: isLocationWarning,
            isLocationPlum: isLocationPlum
        )
    }

    // MARK: - 取消報の抑止

    @Test func canceledReportHidesIntensity() {
        #expect(display(isCanceled: true).intensity == nil)
    }

    @Test func canceledReportHidesEarthquakeDetails() {
        #expect(display(isCanceled: true).showsEarthquakeDetails == false)
        #expect(display().showsEarthquakeDetails)
    }

    /// 取消済みなのに秒読みが動き続けると誤情報になる
    @Test func canceledReportHidesArrivalCountdown() {
        #expect(display(isCanceled: true).countdownArrivalDate == nil)
        #expect(display().countdownArrivalDate == arrival)
    }

    /// backend は取消報で headline に「地震発生」を残す。取消時は出さない。
    @Test func canceledReportHidesHeadline() {
        #expect(display(isCanceled: true).headline(from: "地震発生") == nil)
        #expect(display().headline(from: "石川県で地震") == "石川県で地震")
        #expect(display().headline(from: "東京都２３区で地震") == "東京都23区で地震")
    }

    @Test func canceledReportOverridesWarningInTypeLabel() {
        #expect(display(isCanceled: true, isWarning: true).typeLabel == "緊急地震速報")
    }

    // MARK: - 震度の優先順位

    @Test func prefersForecastIntensityForCurrentLocation() {
        let subject = display(maxIntensity: .sixUpper, forecastIntensity: .fiveLower)
        #expect(subject.intensity == .fiveLower)
        #expect(subject.intensityLabel == "予想震度")
    }

    @Test func fallsBackToNationwideMaxIntensity() {
        let subject = display(maxIntensity: .sixUpper, forecastIntensity: nil)
        #expect(subject.intensity == .sixUpper)
        #expect(subject.intensityLabel == "最大震度")
    }

    @Test func hasNoIntensityWhenBothAreMissing() {
        #expect(display(maxIntensity: nil, forecastIntensity: nil).intensity == nil)
    }

    // MARK: - 深発地震の注釈

    @Test func forecastBelowFourUsesMaximumAndHidesCountdown() {
        let subject = display(isWarning: false, forecastIntensity: .three)
        #expect(subject.localIntensity == nil)
        #expect(subject.intensity == .sixUpper)
        #expect(subject.intensityLabel == "最大震度")
        #expect(subject.countdownArrivalDate == nil)
        #expect(subject.locationNotice == nil)
    }

    @Test func forecastAtFourShowsLocalIntensityAndCountdown() {
        let subject = display(isWarning: false, forecastIntensity: .four)
        #expect(subject.localIntensity == .four)
        #expect(subject.usesLocalIntensity)
        #expect(subject.countdownArrivalDate == arrival)
        #expect(subject.locationNotice == .forecast)
    }

    @Test func warningCanShowLocalIntensityBelowFour() {
        let subject = display(forecastIntensity: .three)
        #expect(subject.localIntensity == .three)
        #expect(subject.countdownArrivalDate == arrival)
        #expect(subject.locationNotice == .forecast)
    }

    @Test(arguments: [IntensityValue.zero, .one])
    func weakShakingRequiresIntensityBelowTwo(intensity: IntensityValue) {
        let subject = display(forecastIntensity: intensity)
        #expect(subject.locationNotice == .weak)
        #expect(subject.locationNotice?.title(areaName: "新島") == "新島で弱い揺れ")
        #expect(subject.localIntensity == intensity)
    }

    @Test(arguments: [IntensityValue.two, .three, .four, .seven])
    func shakingAtTwoAndAbove(intensity: IntensityValue) {
        #expect(display(forecastIntensity: intensity).locationNotice == .forecast)
    }

    @Test func warningAndCancellationTakePriorityOverWeakShaking() {
        #expect(display(forecastIntensity: .one, isLocationWarning: true).locationNotice == .warning)
        #expect(display(isCanceled: true, forecastIntensity: .one).locationNotice == nil)
        #expect(display(forecastIntensity: nil).locationNotice == nil)
    }

    @Test func warningNoticeRequiresCurrentLocationTarget() {
        #expect(display().locationNotice == .forecast)
        #expect(display(isLocationWarning: true).locationNotice == .warning)
        #expect(display(isWarning: false, isLocationWarning: true).locationNotice == .forecast)
        #expect(display(forecastIntensity: nil, isLocationWarning: true).locationNotice == .warning)
    }

    @Test func missingLocalIntensityNeverPairsMaximumWithCountdown() {
        let subject = display(forecastIntensity: nil)
        #expect(subject.usesLocalIntensity == false)
        #expect(subject.countdownArrivalDate == nil)
        #expect(subject.dynamicIslandLayout == .summary)
    }

    @Test func eventTimeIsShownOnlyWithoutDisplayedLocalIntensity() {
        #expect(display(forecastIntensity: nil).showsEventTime)
        #expect(display(isWarning: false, forecastIntensity: .three).showsEventTime)
        #expect(display(forecastIntensity: nil, isLocationWarning: true).showsEventTime)
        #expect(display(forecastIntensity: .four).showsEventTime == false)
        #expect(display(isCanceled: true, forecastIntensity: nil).showsEventTime == false)
    }

    @Test func localPlumSuppressesArrivalButKeepsIntensity() {
        let subject = display(isLocationPlum: true)
        #expect(subject.localIntensity == .fiveLower)
        #expect(subject.countdownArrivalDate == nil)
        #expect(subject.showsImminentArrival)
        #expect(display().showsImminentArrival == false)
        #expect(display(isCanceled: true, isLocationPlum: true).showsImminentArrival == false)
    }

    @Test func canceledReportSuppressesLocalWarningAndForecast() {
        let subject = display(isCanceled: true, isLocationWarning: true)
        #expect(subject.localIntensity == nil)
        #expect(subject.locationNotice == nil)
        #expect(subject.countdownArrivalDate == nil)
    }

    @Test func decodesCurrentLocationWarningAndPlumFromPayload() throws {
        let data = Data(#"{"regionName":"神奈川県東部","forecastIntensity":"6+","isWarning":true,"isPlum":true}"#.utf8)
        let location = try JSONDecoder().decode(LocationInfo.self, from: data)
        #expect(location.isWarning == true)
        #expect(location.isPlum == true)
        #expect(location.forecastIntensityValue == .sixUpper)
    }

    @Test func oldPayloadDoesNotImplyCurrentLocationWarning() throws {
        let data = Data(#"{"regionName":"神奈川県東部","forecastIntensity":"3"}"#.utf8)
        let location = try JSONDecoder().decode(LocationInfo.self, from: data)
        #expect(location.isWarning == nil)
        #expect(location.isPlum == nil)
    }

    /// 深さ 150km より深く予想震度が未発表のときだけ理由を添える
    @Test func deepHypocenterNoticeRequiresMissingIntensityAndDeepDepth() {
        #expect(display(maxIntensity: nil, depth: 151).showsDeepHypocenterIntensityNotice)
        #expect(display(maxIntensity: nil, depth: 420).showsDeepHypocenterIntensityNotice)
    }

    /// 150km 以下は深発を理由にできない（150km は「より深い」に当たらない）
    @Test func deepHypocenterNoticeIsAbsentForShallowDepth() {
        #expect(display(maxIntensity: nil, depth: 150).showsDeepHypocenterIntensityNotice == false)
        #expect(display(maxIntensity: nil, depth: 10).showsDeepHypocenterIntensityNotice == false)
        #expect(display(maxIntensity: nil, depth: nil).showsDeepHypocenterIntensityNotice == false)
    }

    /// 150km より深くても最大震度が発表されていれば理由を添えない
    @Test func deepHypocenterNoticeIsAbsentWhenIntensityIsPublished() {
        #expect(display(maxIntensity: .three, depth: 420).showsDeepHypocenterIntensityNotice == false)
    }

    /// PLUM法・レベル法・1点検知は未発表の理由が深さではない
    @Test func deepHypocenterNoticeIsAbsentForLowAccuracyDetection() {
        #expect(
            display(maxIntensity: nil, depth: 420, isLowAccuracyDetection: true)
                .showsDeepHypocenterIntensityNotice == false
        )
    }

    @Test func deepHypocenterNoticeIsAbsentOnCanceledReport() {
        #expect(
            display(isCanceled: true, maxIntensity: nil, depth: 420)
                .showsDeepHypocenterIntensityNotice == false
        )
    }

    // MARK: - 文言

    @Test func typeLabelDistinguishesWarningFromForecast() {
        #expect(display(isWarning: true).typeLabel == "緊急地震速報(警報)")
        #expect(display(isWarning: false).typeLabel == "緊急地震速報(予報)")
    }

    @Test func serialLabelMarksFinalReport() {
        #expect(display(isFinal: false, serialNo: 32).serialLabel == "第32報")
        #expect(display(isFinal: true, serialNo: 47).serialLabel == "最終 第47報")
    }

    /// 報番号が無い / 0 のときは「第0報」を出さない
    @Test func serialLabelIsAbsentWithoutSerialNumber() {
        #expect(display(serialNo: nil).serialLabel == nil)
        #expect(display(serialNo: 0).serialLabel == nil)
    }

    @Test func headerLabelJoinsTypeAndSerial() {
        #expect(display(isWarning: true, isFinal: true, serialNo: 47).headerLabel
                == "緊急地震速報(警報) 最終 第47報")
        #expect(display(isWarning: false, serialNo: nil).headerLabel == "緊急地震速報(予報)")
    }

    @Test func headlineIsAbsentWhenEmptyOrMissing() {
        #expect(display().headline(from: nil) == nil)
        #expect(display().headline(from: "") == nil)
    }

    /// 取消報ではヘッダーの見出し行を取消の主文に差し替える
    @Test func headerHeadlineReplacesStaleHeadlineOnCanceledReport() {
        #expect(display(isCanceled: true).headerHeadline(from: "地震発生")
                == EewDisplay.canceledTitle)
        #expect(display().headerHeadline(from: "石川県で地震") == "石川県で地震")
        #expect(display().headerHeadline(from: nil) == nil)
    }

    // MARK: - Dynamic Island のレイアウト選択

    /// 到達予想があるときは主要動到達カウントダウンを主役にする
    @Test func dynamicIslandEmphasizesCountdownWhenArrivalIsKnown() {
        #expect(display().dynamicIslandLayout == .countdown)
    }

    /// 到達予想が無いときは予想最大震度と震源要素の要約にする
    @Test func dynamicIslandFallsBackToSummaryWithoutArrival() {
        let withoutArrival = EewDisplay(
            isCanceled: false,
            isWarning: true,
            isFinal: false,
            serialNo: 3,
            maxIntensity: .sixUpper,
            forecastIntensity: nil,
            arrivalDate: nil,
            depth: 10,
            isLowAccuracyDetection: false
        )
        #expect(withoutArrival.dynamicIslandLayout == .summary)
    }

    /// 取消報では到達予想が残っていてもカウントダウンを主役にしない
    @Test func dynamicIslandUsesCanceledLayoutEvenWithStaleArrival() {
        #expect(display(isCanceled: true).dynamicIslandLayout == .canceled)
    }
}
