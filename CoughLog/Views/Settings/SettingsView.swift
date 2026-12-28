import StoreKit
import SwiftUI

/// アプリ設定・医療情報サポート・リマインダー・フィードバック・免責事項画面
struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var notificationService: NotificationService
    @EnvironmentObject private var adService: AdService
    @EnvironmentObject private var plusService: PlusEntitlementService
    @EnvironmentObject private var recorderService: AudioRecorderService
    @Environment(\.openURL) private var openURL

    @State private var showClearConfirm = false
    @State private var notificationDeniedAlert = false
    @State private var reminderTime: Date = Date()
    @State private var hasLoadedInitialTime = false
    @State private var legalDocument: LegalDocumentType?
    @State private var showFeedbackForm = false
    @State private var showPlusPaywall = false
    @State private var showApneaOverlay = false
    @State private var showAdditiveOverlay = false
    @State private var showYomichiOverlay = false

    var body: some View {
        NavigationStack {
            Form {
                // 1. 医療情報サポート・免責事項・参考出典（最上部に配置）
                Section {
                    NavigationLink {
                        MedicalSupportView(showCloseButton: false)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "books.vertical.fill")
                                .font(.title3)
                                .foregroundStyle(.blue)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "medical.nav_title"))
                                    .font(.headline)
                                Text(String(localized: "medical.settings_subtitle"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if let specialistURL = URL(
                        string: AmazonAffiliateService.isJapanLocale()
                            ? "https://www.jrs.or.jp/search/senmoni/"
                            : "https://medlineplus.gov/cough.html"
                    ) {
                        Button {
                            openURL(specialistURL)
                        } label: {
                            Label(String(localized: "consult.find_respiratory_specialist"), systemImage: "stethoscope")
                        }
                    }
                } header: {
                    Text(String(localized: "settings.section.medical_support"))
                }

                // 2. せきレコ Plus（任意のアップグレード）
                Section {
                    Button {
                        showPlusPaywall = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: plusService.isPlus ? "checkmark.seal.fill" : "sparkles")
                                .font(.title3)
                                .foregroundStyle(plusService.isPlus ? .green : .orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "plus.title"))
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(
                                    plusService.isPlus
                                        ? String(localized: "plus.status.active")
                                        : String(localized: "plus.settings.subtitle")
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text(String(localized: "settings.section.plus"))
                }

                // 3. せき検出感度
                Section {
                    Picker(String(localized: "settings.sensitivity.title"), selection: $appState.sensitivity) {
                        ForEach(AudioSensitivity.allCases) { level in
                            Text(level.localizedTitle).tag(level)
                        }
                    }
                } header: {
                    Text(String(localized: "settings.section.audio"))
                } footer: {
                    Text(String(localized: "settings.sensitivity.footer"))
                }

                // 4. 就寝前リマインダー通知
                Section {
                    Toggle(
                        String(localized: "settings.reminder.toggle"),
                        isOn: Binding(
                            get: { notificationService.isReminderEnabled },
                            set: { newValue in
                                Task {
                                    await applyReminder(enabled: newValue)
                                }
                            }
                        )
                    )

                    if notificationService.isReminderEnabled {
                        DatePicker(
                            String(localized: "settings.reminder.time"),
                            selection: $reminderTime,
                            displayedComponents: .hourAndMinute
                        )
                        .onChange(of: reminderTime) { _, _ in
                            guard hasLoadedInitialTime else { return }
                            Task {
                                await applyReminder(enabled: true)
                            }
                        }
                    }
                } header: {
                    Text(String(localized: "settings.section.notification"))
                }

                // 5. 匿名フィードバック・要望送信（FormSubmit）
                Section {
                    Button {
                        showFeedbackForm = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "bubble.left.and.exclamationmark.bubble.right.fill")
                                .font(.title3)
                                .foregroundStyle(.teal)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "settings.feedback.title"))
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(String(localized: "settings.feedback.subtitle"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text(String(localized: "settings.section.support"))
                }

                // 6. 姉妹アプリ紹介（SKOverlay による相互送客）
                Section(String(localized: "settings.section.other_apps")) {
                    Button {
                        showApneaOverlay = true
                    } label: {
                        Label(String(localized: "settings.other_apps.sleep_apnea"), systemImage: "bed.double.fill")
                    }
                    .appStoreOverlay(isPresented: $showApneaOverlay) {
                        SKOverlay.AppConfiguration(appIdentifier: "6837932006", position: .bottom)
                    }

                    Button {
                        showAdditiveOverlay = true
                    } label: {
                        Label(String(localized: "settings.other_apps.additive_checker"), systemImage: "barcode.viewfinder")
                    }
                    .appStoreOverlay(isPresented: $showAdditiveOverlay) {
                        SKOverlay.AppConfiguration(appIdentifier: "6840566899", position: .bottom)
                    }

                    Button {
                        showYomichiOverlay = true
                    } label: {
                        Label(String(localized: "settings.other_apps.yomichi"), systemImage: "figure.walk.motion")
                    }
                    .appStoreOverlay(isPresented: $showYomichiOverlay) {
                        SKOverlay.AppConfiguration(appIdentifier: "6840279783", position: .bottom)
                    }
                }

                // 7. データ管理
                Section {
                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Text(String(localized: "settings.data.clear_all"))
                    }
                    .disabled(recorderService.isRecording)
                } header: {
                    Text(String(localized: "settings.section.data"))
                } footer: {
                    if recorderService.isRecording {
                        Text(String(localized: "settings.data.clear_disabled_recording"))
                    }
                }

                // 8. 免責事項・規約・アプリ情報
                Section(String(localized: "settings.section.about")) {
                    DisclaimerBanner()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)

                    Button(String(localized: "legal.privacy_policy.title")) {
                        legalDocument = .privacyPolicy
                    }

                    Button(String(localized: "legal.terms.title")) {
                        legalDocument = .termsOfUse
                    }

                    if adService.isPrivacyOptionsRequired {
                        Button(String(localized: "settings.privacy_options")) {
                            Task { await adService.presentPrivacyOptions() }
                        }
                    }

                    HStack {
                        Text(String(localized: "settings.version"))
                        Spacer()
                        Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "-")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(String(localized: "settings.title"))
            .onAppear {
                var components = DateComponents()
                components.hour = notificationService.reminderHour
                components.minute = notificationService.reminderMinute
                if let date = Calendar.current.date(from: components) {
                    reminderTime = date
                }
                DispatchQueue.main.async {
                    hasLoadedInitialTime = true
                }
            }
            .sheet(item: $legalDocument) { doc in
                LegalDocumentView(documentType: doc)
            }
            .sheet(isPresented: $showFeedbackForm) {
                FeedbackView()
            }
            .sheet(isPresented: $showPlusPaywall) {
                PlusPaywallView()
            }
            .confirmationDialog(
                String(localized: "settings.data.clear_confirm_title"),
                isPresented: $showClearConfirm,
                titleVisibility: .visible
            ) {
                Button(String(localized: "settings.data.clear_confirm_button"), role: .destructive) {
                    appState.clearAllHistory()
                }
                Button(String(localized: "common.cancel"), role: .cancel) {}
            } message: {
                Text(String(localized: "settings.data.clear_confirm_message"))
            }
            .alert(String(localized: "settings.notification.denied_title"), isPresented: $notificationDeniedAlert) {
                Button(String(localized: "monitor.permission.open_settings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                Button(String(localized: "common.cancel"), role: .cancel) {}
            } message: {
                Text(String(localized: "settings.notification.denied_message"))
            }
        }
    }

    private func applyReminder(enabled: Bool) async {
        let components = Calendar.current.dateComponents([.hour, .minute], from: reminderTime)
        let hour = components.hour ?? 22
        let minute = components.minute ?? 30
        let ok = await notificationService.updateSchedule(enabled: enabled, hour: hour, minute: minute)
        if enabled && !ok {
            notificationDeniedAlert = true
        }
    }
}
