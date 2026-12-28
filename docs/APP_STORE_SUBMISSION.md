# App Store 申請メタデータ・審査メモ（せきレコ / CoughLog）

## 1. アプリ基本情報（ASO 最適化案）

- **Bundle ID:** `com.naritamasayuki.coughlog`
- **プライマリカテゴリ:** ヘルスケア／フィットネス（Health & Fitness） ※医療機器ではないため「メディカル」ではなく「ヘルスケア／フィットネス」推奨
- **年齢制限:** 4+（医療・治療情報に関する質問項目がある場合は「まれ／軽度」または非医療ログとして適切に申告）

### 日本語（`ja`）
- **アプリ名（30文字以内）:** `せきレコ - 夜間せき・喘息録音ログ`
- **サブタイトル（30文字以内）:** `寝てる間の咳回数・時間帯を自動記録＆医師向けPDF`
- **キーワード（100文字以内）:** `咳,記録,せき,咳喘息,喘息,録音,夜間,睡眠,長引く咳,風邪,花粉,黄砂,のど,呼吸器,レポート`
- **プロモーションテキスト:**
  `寝ている間の「咳の回数・出やすい時間帯」を枕元で自動カウント＆録音。診察室でそのまま実際の咳の音とA4 PDFレポートを医師に見せられます（端末内完結・サーバー送信ゼロ）。`
- **概要（Description）:**
  ```text
  「夜中にどれくらい咳が出ていたか、診察室でうまく説明できない…」
  「診察のときに限って咳が出ず、どんな音か先生に伝わらない…」

  『せきレコ』は、寝ている間の「咳（せき）の回数・集中した時間帯」を自動でカウント・録音し、診察時に医師へそのまま音声と A4 PDF レポートを見せられる受診サポート・セルフログアプリです。

  ■ 主な機能
  ・夜間せきの自動カウント＆時間帯グラフ：枕元に置いて寝るだけで、Apple 標準のオンデバイス音声分類が咳の回数・連続せき込み・「深夜何時頃に多かったか」を自動集計します。
  ・診察室でワンタップ音声再生：検出された咳リストをタップするだけで、前後数秒の実際の咳の音をその場でサッと再生して医師に聴いてもらえます。
  ・医師提出用 A4 PDF レポート出力：夜間の咳回数、時間帯別内訳、咳が続いている期間やきっかけを A4 1枚にまとめて印刷・共有できます。
  ・室内環境＆のどケアタグ比較：加湿器・空気清浄機・保湿マスクなどを使った夜と使わなかった夜のせき傾向を比較できます。
  ・プライバシー安心の端末内完結：録音音声と解析はすべて iPhone / iPad 端末内で処理され、外部サーバーへ送信されません。

  ■ 医療免責事項（重要）
  本アプリは咳の回数・時間帯を記録して医療機関受診時の説明を補助するセルフログツールであり、医療機器（プログラム医療機器を含む）ではありません。咳喘息・気管支喘息・感染症その他の疾患の医学的診断・治療・予防を行うものではありません。症状が長引く場合、息苦しさ・喘鳴（ゼーゼー・ヒューヒュー）・発熱・血痰などがある場合、または医療上の判断を行う前は、必ず医師・医療機関へご相談ください。
  アプリ内の「医療情報のサポート・参考出典」画面から、日本呼吸器学会・環境再生保全機構（ERCA）・アレルギーポータル等の公的医療情報をいつでもご確認いただけます。

  ■ せきレコ Plus（任意アップグレード）
  基本機能（夜間録音・ワンタップ音声再生・セルフチェック・直近5夜分の医師向けPDF）は無料でご利用いただけます。任意の「せきレコ Plus」では、広告非表示、全対策タグ比較、最大14夜分の長期PDF出力をご利用いただけます。

  利用規約（Apple Standard EULA）: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
  プライバシーポリシー: https://naritamasayuki.github.io/CoughLog/privacy-policy.html
  ```

### 英語（`en-US`）
- **Name:** `CoughLog: Night Cough Recorder`
- **Subtitle:** `Auto-Count Sleep Coughs & PDF`
- **Keywords:** `cough,tracker,recorder,night,sleep,asthma,log,monitor,audio,doctor,report,pdf,throat,allergy`

---

## 2. StoreKit アプリ内課金（IAP）登録商品一覧

| 種別 | Product ID | 参考価格（日本） | 備考 |
|---|---|---|---|
| 自動更新サブスクリプション（年額） | `com.naritamasayuki.coughlog.plus.yearly` | ¥2,400 / 年 | おすすめバッジ付き |
| 自動更新サブスクリプション（月額） | `com.naritamasayuki.coughlog.plus.monthly` | ¥350 / 月 | 短期利用向け |
| 非消耗型（買い切り） | `com.naritamasayuki.coughlog.plus.lifetime` | ¥3,800 | 初回バージョンと同時に審査提出 |

---

## 3. App Review 審査メモ（Guideline 1.4.1 / 5.1.1 対策テンプレート）

```text
[Medical Disclaimer & Guideline 1.4.1 Compliance]
CoughLog ("せきレコ") is a non-medical personal symptom diary and physician-visit preparation tool.
1. NOT a Medical Device: It clearly and persistently displays a Medical Disclaimer across Onboarding, the Night Recorder tab, the Self-Check tab, Morning Report details, exported A4 PDFs, and Settings, stating that the app is NOT a medical device, does NOT diagnose/treat/prevent asthma, cough-variant asthma, or any condition, and users must consult a qualified physician before making medical decisions.
2. Authoritative Medical Information Support & Citations: Tapping "Medical Info Support & Official Guidelines" on the top banner or in Settings opens dedicated links to authoritative public health & medical society sources, including:
   - The Japanese Respiratory Society (JRS): https://www.jrs.or.jp/citizen/disease/b/
   - Environmental Restoration and Conservation Agency (ERCA): https://www.erca.go.jp/yobou/zensoku/basic/adult/
   - Japanese Society of Allergology / MHLW Allergy Portal: https://allergyportal.jp/knowledge/asthma/
   - U.S. National Library of Medicine (NIH MedlinePlus): https://medlineplus.gov/cough.html
   - Global Initiative for Asthma (GINA): https://ginasthma.org/
3. On-Device Audio Privacy: Cough counting uses Apple's built-in SoundAnalysis framework (SNClassifySoundRequest .version1 "cough" label) completely on-device. Recorded audio never leaves the user's device.
4. Testing Without Waiting Overnight: Reviewers can tap "Preview Sample Morning & Doctor Report" on the first tab ("Night Log") to immediately inspect the hourly cough chart and report UI, or record a short test clip and tap "Stop".
```
