import SwiftUI

struct UtilitiesHubView: View {
    @ObservedObject var store: GasBridgeController
    @Environment(\.colorScheme) private var colorScheme

    private let quickShiftColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                shiftSummaryCard
                toolsSection
                quickActionsSection
                appearanceSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(canvasBackground.ignoresSafeArea())
        .onAppear {
            store.liveSummary = LiveShiftSummary.loadFromSharedDefaults()
        }
    }

    private var canvasBackground: Color {
        colorScheme == .dark ? Color.black : Color(uiColor: .systemGroupedBackground)
    }

    private var cardFill: Color {
        colorScheme == .dark
            ? Color(white: 0.12).opacity(0.92)
            : Color(uiColor: .secondarySystemGroupedBackground)
    }

    private var cardStroke: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.06)
    }

    private var shiftSummaryCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Label(store.liveSummary.shiftName, systemImage: "clock.fill")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Text(store.liveSummary.updatedAt)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Tổng thu ca")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(store.liveSummary.totalFormatted)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.blue)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    Text("\(store.liveSummary.count) điểm")
                        .font(.subheadline.weight(.semibold))
                    Text("Đã nộp \(store.liveSummary.daNop) • Chưa \(store.liveSummary.chuaNop)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 10) {
                Label("Chi ca: \(store.liveSummary.expenseFormatted)", systemImage: "creditcard")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.orange)

                Spacer()
            }

            LiquidGlassGroup(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        store.openGasPointsAndRun(jsCode: "if (typeof window.quickActionAddPoint === 'function') { window.quickActionAddPoint(); true; } else { false; }")
                    } label: {
                        Label("Thêm điểm", systemImage: "plus.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .liquidGlassButton(prominent: true, tint: .blue)

                    Button {
                        store.openGasPointsAndRun(jsCode: "if (typeof openReportModal === 'function') { openReportModal(); true; } else { false; }")
                    } label: {
                        Label("Báo cáo ca", systemImage: "doc.text.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .liquidGlassButton(prominent: false)
                }
            }
        }
        .padding(16)
        .background(cardSurface)
    }

    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Công cụ chuyên sâu")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                toolRow(for: .salary, tint: .green)
                Divider().padding(.leading, 52)
                toolRow(for: .gasRemaining, tint: .orange)
                Divider().padding(.leading, 52)
                toolRow(for: .prediction, tint: .purple)
            }
            .background(cardSurface)
        }
    }

    private func toolRow(for page: GasWebPage, tint: Color) -> some View {
        NavigationLink(value: page) {
            HStack(spacing: 12) {
                Image(systemName: page.symbolName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(page.navigationTitle)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(page.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Thao tác nhanh ca")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            LazyVGrid(columns: quickShiftColumns, spacing: 12) {
                quickActionTile(
                    title: "Chi tiêu ca",
                    symbol: "creditcard.fill",
                    tint: .orange
                ) {
                    store.openGasPointsAndRun(jsCode: "if (typeof openExpenseModal === 'function') { openExpenseModal(); true; } else { false; }")
                }

                quickActionTile(
                    title: "Điểm ngoài ca",
                    symbol: "calendar.badge.plus",
                    tint: .indigo
                ) {
                    store.openGasPointsAndRun(jsCode: "if (typeof openOutOfHoursModal === 'function') { openOutOfHoursModal(); true; } else { false; }")
                }

                quickActionTile(
                    title: "Hàng đợi",
                    symbol: "tray.full.fill",
                    tint: store.queueCount > 0 ? .red : .teal
                ) {
                    store.openGasPointsAndRun(jsCode: "if (typeof openModal === 'function') { openModal('queue-modal'); true; } else { false; }")
                }

                quickActionTile(
                    title: "Chuyển chưa nộp",
                    symbol: "arrow.triangle.2.circlepath",
                    tint: .blue
                ) {
                    store.openGasPointsAndRun(jsCode: "if (typeof openBatchStatusModal === 'function') { openBatchStatusModal(); true; } else { false; }")
                }

                quickActionTile(
                    title: "Xem nhanh điểm",
                    symbol: "eye.fill",
                    tint: .cyan
                ) {
                    store.openGasPointsAndRun(jsCode: "if (typeof openQuickViewModal === 'function') { openQuickViewModal(); true; } else { false; }")
                }

                quickActionTile(
                    title: "Xuất data ca",
                    symbol: "square.and.arrow.up",
                    tint: .mint
                ) {
                    store.openGasPointsAndRun(jsCode: "if (typeof exportToText === 'function') { exportToText(); true; } else { false; }")
                }
            }
        }
    }

    private func quickActionTile(
        title: String,
        symbol: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 26, height: 26, alignment: .leading)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .padding(14)
            .background(cardSurface)
        }
        .buttonStyle(.plain)
    }

    private var buildLabel: String {
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "5"
        return "v5.8 • Build \(build)"
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Giao diện & Hệ thống")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)

            VStack(spacing: 12) {
                HStack {
                    Label("Chế độ hiển thị", systemImage: store.colorSchemeMode.symbolName)
                        .font(.subheadline.weight(.medium))
                    Spacer()
                }

                Picker("Chế độ hiển thị", selection: Binding(
                    get: { store.colorSchemeMode },
                    set: { store.applyColorScheme($0) }
                )) {
                    ForEach(AppColorSchemeMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                Divider()

                HStack {
                    Button {
                        store.openGasPointsAndRun(jsCode: "if (typeof openModal === 'function') { openModal('help-modal'); true; } else { false; }")
                    } label: {
                        Label("Hướng dẫn", systemImage: "questionmark.circle")
                            .font(.subheadline.weight(.medium))
                    }

                    Spacer()

                    Button {
                        store.showAboutSheet = true
                    } label: {
                        Label(buildLabel, systemImage: "info.circle")
                            .font(.subheadline.weight(.medium))
                    }
                }
            }
            .padding(14)
            .background(cardSurface)
        }
    }

    private var cardSurface: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(cardFill)
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(cardStroke, lineWidth: 0.8)
            }
    }
}
