# AdMob 広告・課金セットアップ手順（せきレコ / CoughLog）

## 1. 導入済み広告フォーマット（3種類・本番ID設定済み）

`DEBUG` ビルド（開発・シミュレータ検証）では Google 公式テスト広告 ID が自動適用され、`Release` 本番ビルドでは以下の『せきレコ（CoughLog）』専用 ID が自動適用されます。

1. **`CoughLog/Resources/Info.plist`**
   - `GADApplicationIdentifier`: `ca-app-pub-4261439423960578~5250520617`
2. **`CoughLog/Services/AdService.swift`（`#else` ブロック内）**
   - `bannerAdUnitID` (`BottomBanner`): `ca-app-pub-4261439423960578/7807712838`
   - `interstitialAdUnitID` (`MorningReportInterstitial`): `ca-app-pub-4261439423960578/1422744219`
   - `rewardedAdUnitID` (`RewardedTrial`): `ca-app-pub-4261439423960578/6279485070`

## 2. UMP / ATT / プライバシー整合性

- **初期化順序:** `UserMessagingPlatform`（EEA/UK 同意確認）→ `ATTrackingManager.requestTrackingAuthorization()` → `MobileAds.shared.start` の正規順序で実装済みです。
- **`PrivacyInfo.xcprivacy`:** `NSPrivacyTracking = true`、および `DeviceID` / `AdvertisingData` / `ProductInteraction` / `CrashData` / `PerformanceData` / `CustomerSupport` を申告済みです。App Store Connect 側の「アプリのプライバシー」質問票も同じ内容で回答してください。
- **録音中・Plus 加入中の保護:** 夜間録音進行中および「せきレコ Plus」有効時はバナー・インタースティシャル・リワード広告を表示しません。
