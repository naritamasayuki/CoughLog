# AdMob 広告・課金セットアップ手順（せきレコ / CoughLog）

## 1. 導入済み広告フォーマット（3種類）

`DEBUG` ビルド（開発・シミュレータ検証）では Google 公式テスト広告 ID が自動適用されます。  
初回 App Store 申請（`Release` アーカイブ作成）前に、AdMob コンソールで『せきレコ（CoughLog）』を新規アプリ登録し、以下 4 箇所を本番 ID に更新してください。

1. **`CoughLog/Resources/Info.plist`**
   - `GADApplicationIdentifier`: 新規発行した AdMob アプリ ID（`ca-app-pub-4261439423960578~XXXXXXXXXX`）
2. **`CoughLog/Services/AdService.swift`（`#else` ブロック内）**
   - `bannerAdUnitID`: 下部アダプティブバナー広告ユニット ID
   - `interstitialAdUnitID`: 朝のレポート閲覧後 1日1回インタースティシャル広告ユニット ID
   - `rewardedAdUnitID`: 24時間 Plus お試し解放リワード広告ユニット ID

## 2. UMP / ATT / プライバシー整合性

- **初期化順序:** `UserMessagingPlatform`（EEA/UK 同意確認）→ `ATTrackingManager.requestTrackingAuthorization()` → `MobileAds.shared.start` の正規順序で実装済みです。
- **`PrivacyInfo.xcprivacy`:** `NSPrivacyTracking = true`、および `DeviceID` / `AdvertisingData` / `ProductInteraction` / `CrashData` / `PerformanceData` / `CustomerSupport` を申告済みです。App Store Connect 側の「アプリのプライバシー」質問票も同じ内容で回答してください。
- **録音中・Plus 加入中の保護:** 夜間録音進行中および「せきレコ Plus」有効時はバナー・インタースティシャル・リワード広告を表示しません。
