import Foundation
import os
import UIKit

/// 呼吸器内科・内科等への受診時に持参できる A4 PDF レポートを生成するサービス
enum ReportExportService {
    private static let logger = Logger(subsystem: "com.naritamasayuki.coughlog", category: "ReportExportService")

    /// 夜間せき録音履歴およびセルフチェック履歴から A4 PDF を生成し、一時ファイル URL を返す
    static func generateDoctorReportPDF(
        screenings: [CoughScreeningResult],
        audioSessions: [CoughAudioSession],
        includeExtendedSessions: Bool = false,
        generatedAt: Date = Date(),
        calendar: Calendar = .current
    ) -> URL? {
        // A4 サイズ (72 DPI: 595.2 x 841.8 pt)
        let pageRect = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        let margin: CGFloat = 38
        let contentWidth = pageRect.width - margin * 2
        let footerReserveHeight: CGFloat = 78
        let maxContentY = pageRect.height - margin - footerReserveHeight

        // デモ（シミュレーション）結果は医師提出用レポートから除外する
        let realSessions = audioSessions.filter { !$0.isSimulated }
        let maxSessions = includeExtendedSessions ? 14 : 5

        // ダークモード端末でも白い紙の上で確実に読める固定ライト配色を使用
        let primaryTextColor = UIColor.black
        let secondaryTextColor = UIColor.darkGray
        let accentColor = UIColor(red: 0.06, green: 0.44, blue: 0.72, alpha: 1.0)
        let warningBgColor = UIColor(red: 0.94, green: 0.97, blue: 1.0, alpha: 1.0)

        let titleFont = UIFont.boldSystemFont(ofSize: 19)
        let headingFont = UIFont.boldSystemFont(ofSize: 13.5)
        let bodyBoldFont = UIFont.boldSystemFont(ofSize: 10.5)
        let bodyFont = UIFont.systemFont(ofSize: 10.5)
        let captionFont = UIFont.systemFont(ofSize: 9.0)

        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)
        let data = renderer.pdfData { context in
            func drawFooter() {
                let disclaimerY = pageRect.height - margin - 64
                drawDivider(at: disclaimerY - 8, margin: margin, width: contentWidth, in: context.cgContext)
                let nextY = drawText(
                    String(localized: "disclaimer.banner"),
                    font: captionFont,
                    color: secondaryTextColor,
                    x: margin,
                    y: disclaimerY,
                    width: contentWidth
                )
                _ = drawText(
                    String(localized: "pdf.report.audio_playback_hint"),
                    font: captionFont,
                    color: accentColor,
                    x: margin,
                    y: nextY + 3,
                    width: contentWidth
                )
            }

            func startNewPage() -> CGFloat {
                context.beginPage()
                drawFooter()
                return margin
            }

            var y = startNewPage()

            func ensureSpace(_ requiredHeight: CGFloat) {
                if y + requiredHeight > maxContentY {
                    y = startNewPage()
                }
            }

            // ヘッダー
            y = drawText(
                String(localized: "pdf.report.title"),
                font: titleFont,
                color: primaryTextColor,
                x: margin,
                y: y,
                width: contentWidth
            )
            y += 4

            let dateStr = generatedAt.formatted(date: .long, time: .shortened)
            y = drawText(
                String(localized: "pdf.report.generated_at \(dateStr)"),
                font: captionFont,
                color: secondaryTextColor,
                x: margin,
                y: y,
                width: contentWidth
            )
            y += 10

            // 上部免責ボックス（医師・患者双方が一目で参考ログと分かるよう明示）
            let boxText = String(localized: "pdf.report.top_disclaimer")
            let boxHeight = measureTextHeight(boxText, font: captionFont, width: contentWidth - 16) + 12
            context.cgContext.saveGState()
            context.cgContext.setFillColor(warningBgColor.cgColor)
            let boxRect = CGRect(x: margin, y: y, width: contentWidth, height: boxHeight)
            context.cgContext.addPath(UIBezierPath(roundedRect: boxRect, cornerRadius: 6).cgPath)
            context.cgContext.fillPath()
            context.cgContext.restoreGState()
            _ = drawText(boxText, font: captionFont, color: secondaryTextColor, x: margin + 8, y: y + 6, width: contentWidth - 16)
            y += boxHeight + 12

            // 1. 夜間せき録音ログ（実録音のみ）
            ensureSpace(50)
            y = drawText(
                String(localized: "pdf.report.section.audio"),
                font: headingFont,
                color: accentColor,
                x: margin,
                y: y,
                width: contentWidth
            )
            y += 6

            if realSessions.isEmpty {
                y = drawText(
                    String(localized: "pdf.report.no_data"),
                    font: bodyFont,
                    color: secondaryTextColor,
                    x: margin,
                    y: y,
                    width: contentWidth
                )
                y += 8
            } else {
                for session in realSessions.prefix(maxSessions) {
                    ensureSpace(56)
                    let itemDate = session.recordedAt.formatted(date: .abbreviated, time: .shortened)
                    let mins = max(1, Int(session.durationSeconds / 60))
                    let perHour = session.isShortRecording ? "—" : String(format: "%.1f", session.coughsPerHour)
                    let peakRange = session.formattedPeakHourRange ?? "—"

                    var summaryLine = String(
                        localized: "pdf.report.audio_line \(itemDate) \(mins) \(session.totalCoughCount) \(perHour) \(session.coughBoutCount) \(peakRange)"
                    )
                    if session.isShortRecording {
                        summaryLine += " " + String(localized: "pdf.report.short_flag")
                    }
                    if session.interruptionCount > 0 {
                        summaryLine += " " + String(localized: "pdf.report.interruptions \(session.interruptionCount)")
                    }
                    y = drawText(summaryLine, font: bodyBoldFont, color: primaryTextColor, x: margin, y: y, width: contentWidth)

                    // 時間帯別の内訳（1回以上あった時間帯のみ抜粋）
                    let nonZeroBuckets = session.hourlyBuckets(calendar: calendar).filter { $0.count > 0 }
                    if !nonZeroBuckets.isEmpty {
                        let hourlyDetail = nonZeroBuckets
                            .map { String(format: "%02d:00(%d)", $0.hour, $0.count) }
                            .joined(separator: " / ")
                        let hourlyPrefix = String(localized: "pdf.report.hourly_breakdown")
                        y = drawText(
                            "   \(hourlyPrefix): \(hourlyDetail)",
                            font: captionFont,
                            color: secondaryTextColor,
                            x: margin,
                            y: y + 2,
                            width: contentWidth
                        )
                    }

                    var metaParts: [String] = []
                    if !session.tags.isEmpty {
                        metaParts.append("[" + session.tags.map(\.localizedTitle).joined(separator: ", ") + "]")
                    }
                    if !session.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        metaParts.append(session.note.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                    if !metaParts.isEmpty {
                        y = drawText(
                            "   " + metaParts.joined(separator: "  "),
                            font: captionFont,
                            color: secondaryTextColor,
                            x: margin,
                            y: y + 2,
                            width: contentWidth
                        )
                    }
                    y += 7
                }
            }

            y += 10
            ensureSpace(70)
            drawDivider(at: y, margin: margin, width: contentWidth, in: context.cgContext)
            y += 12

            // 2. せき傾向セルフチェック（受診準備メモ・直近3件）
            y = drawText(
                String(localized: "pdf.report.section.screening"),
                font: headingFont,
                color: accentColor,
                x: margin,
                y: y,
                width: contentWidth
            )
            y += 6

            if screenings.isEmpty {
                _ = drawText(
                    String(localized: "pdf.report.no_data"),
                    font: bodyFont,
                    color: secondaryTextColor,
                    x: margin,
                    y: y,
                    width: contentWidth
                )
            } else {
                for item in screenings.prefix(3) {
                    ensureSpace(52)
                    let itemDate = item.date.formatted(date: .abbreviated, time: .shortened)
                    let headerLine = "• \(itemDate)  |  \(item.urgencyLevel.localizedTitle)  |  \(item.durationCategory.localizedTitle)  |  \(item.timingPattern.localizedTitle)"
                    y = drawText(headerLine, font: bodyBoldFont, color: primaryTextColor, x: margin, y: y, width: contentWidth)

                    let triggerList = item.triggers.isEmpty
                        ? "—"
                        : item.triggers.map(\.localizedTitle).joined(separator: ", ")
                    let triggersLabel = String(localized: "pdf.report.checked_triggers")
                    y = drawText(
                        "   \(triggersLabel): \(triggerList)",
                        font: captionFont,
                        color: secondaryTextColor,
                        x: margin,
                        y: y + 2,
                        width: contentWidth
                    )

                    if !item.redFlags.isEmpty {
                        let redFlagText = item.redFlags.map(\.localizedTitle).joined(separator: ", ")
                        let redFlagLabel = String(localized: "pdf.report.red_flags")
                        y = drawText(
                            "   \(redFlagLabel): \(redFlagText)",
                            font: captionFont,
                            color: UIColor(red: 0.78, green: 0.12, blue: 0.12, alpha: 1.0),
                            x: margin,
                            y: y + 2,
                            width: contentWidth
                        )
                    }
                    y += 6
                }
            }
        }

        // 一時ディレクトリにファイルが増殖しないよう固定ファイル名で上書きする
        let fileName = "CoughLog_Doctor_Report.pdf"
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try data.write(to: fileURL, options: [.atomic])
            return fileURL
        } catch {
            logger.error("PDF レポート保存失敗: \(error.localizedDescription)")
            return nil
        }
    }

    private static func measureTextHeight(_ text: String, font: UIFont, width: CGFloat) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [.font: font]
        let bounding = (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: attributes,
            context: nil
        )
        return ceil(bounding.height)
    }

    private static func drawText(
        _ text: String,
        font: UIFont,
        color: UIColor,
        x: CGFloat,
        y: CGFloat,
        width: CGFloat
    ) -> CGFloat {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color
        ]
        let height = measureTextHeight(text, font: font, width: width)
        (text as NSString).draw(in: CGRect(x: x, y: y, width: width, height: height), withAttributes: attributes)
        return y + height
    }

    private static func drawDivider(at y: CGFloat, margin: CGFloat, width: CGFloat, in ctx: CGContext) {
        ctx.saveGState()
        ctx.setStrokeColor(UIColor(white: 0.78, alpha: 1.0).cgColor)
        ctx.setLineWidth(0.75)
        ctx.move(to: CGPoint(x: margin, y: y))
        ctx.addLine(to: CGPoint(x: margin + width, y: y))
        ctx.strokePath()
        ctx.restoreGState()
    }
}
