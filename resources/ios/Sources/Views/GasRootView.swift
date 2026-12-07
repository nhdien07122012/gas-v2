import SwiftUI

struct GasRootView: View {
    @ObservedObject var store: GasBridgeController

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $store.selectedTab) {
                ForEach(GasAppTab.allCases) { tab in
                    Tab(tab.title, systemImage: tab.symbolName, value: tab) {
                        tabContent(for: tab)
                    }
                }
            }
            .onChange(of: store.selectedTab) { _, _ in
                store.dismissKeyboardForTabSwitch()
            }
            .onChange(of: store.utilityPath) { _, _ in
                store.dismissKeyboardForTabSwitch()
            }

            if let toast = store.toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: store.toastSymbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.blue)
                    Text(toast)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .liquidGlassCapsule()
                .padding(.top, 8)
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(50)
            }
        }
        .preferredColorScheme(store.colorSchemeMode.preferredColorScheme)
        .sheet(isPresented: $store.showAboutSheet) {
            AboutGasManagerSheet(store: store)
        }
    }

    @ViewBuilder
    private func tabContent(for tab: GasAppTab) -> some View {
        switch tab {
        case .gasPoints, .moneyCount, .locations, .clipboard:
            if let page = tab.webPage {
                NavigationStack {
                    webTabBody(for: page, isActive: store.selectedTab == tab)
                        .navigationTitle(page.title)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            webToolbar(for: page)
                        }
                }
            }
        case .utilities:
            NavigationStack(path: $store.utilityPath) {
                UtilitiesHubView(store: store)
                    .navigationTitle("Tiện ích")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        utilitiesHubToolbar()
                    }
                    .navigationDestination(for: GasWebPage.self) { page in
                        webTabBody(
                            for: page,
                            isActive: store.selectedTab == .utilities && store.utilityPath.last == page
                        )
                        .navigationTitle(page.title)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            webToolbar(for: page)
                        }
                    }
            }
        }
    }

    @ViewBuilder
    private func webTabBody(for page: GasWebPage, isActive: Bool) -> some View {
        ZStack {
            GasWebSlotView(page: page, isActive: isActive)
                .ignoresSafeArea()

            GeometryReader { proxy in
                let globalFrame = proxy.frame(in: .global)
                let topMeasured = max(globalFrame.minY, proxy.safeAreaInsets.top)
                let windowHeight = store.hostWindow?.bounds.height ?? 0
                let bottomMeasured = max(
                    proxy.safeAreaInsets.bottom,
                    windowHeight > 0 ? max(0, windowHeight - globalFrame.maxY) : 0
                )

                Color.clear
                    .allowsHitTesting(false)
                    .onAppear {
                        if isActive {
                            store.updateSafeAreaInsets(top: topMeasured, bottom: bottomMeasured)
                        }
                    }
                    .onChange(of: topMeasured) { _, newTop in
                        if isActive {
                            store.updateSafeAreaInsets(top: newTop, bottom: bottomMeasured)
                        }
                    }
                    .onChange(of: bottomMeasured) { _, newBottom in
                        if isActive {
                            store.updateSafeAreaInsets(top: topMeasured, bottom: newBottom)
                        }
                    }
                    .onChange(of: isActive) { _, active in
                        if active {
                            store.updateSafeAreaInsets(top: topMeasured, bottom: bottomMeasured)
                        }
                    }
            }
            .ignoresSafeArea(.keyboard)
            .allowsHitTesting(false)
        }
    }

    @ToolbarContentBuilder
    private func webToolbar(for page: GasWebPage) -> some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            Button {
                store.triggerRefresh(for: page)
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .accessibilityLabel("Làm mới dữ liệu")

            if page == .gasPoints {
                Button {
                    store.openGasPointsAndRun(jsCode: "if (typeof openExpenseModal === 'function') { openExpenseModal(); true; } else { false; }")
                } label: {
                    Image(systemName: "creditcard")
                }
                .accessibilityLabel("Chi tiêu ca")

                if store.queueCount > 0 || store.isOffline || store.isSyncing {
                    Button {
                        store.openGasPointsAndRun(jsCode: "if (typeof openModal === 'function') { openModal('queue-modal'); true; } else { false; }")
                    } label: {
                        Image(systemName: store.isOffline ? "wifi.slash" : "tray.and.arrow.up.fill")
                    }
                    .accessibilityLabel("Hàng đợi đồng bộ")
                }
            } else if page == .moneyCount {
                Button {
                    store.evaluateJS("if (typeof resetForm === 'function') resetForm();", on: page)
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                }
                .accessibilityLabel("Đặt lại mệnh giá")
            }
        }

        ToolbarItem(placement: .topBarTrailing) {
            overflowMenu(currentPage: page)
        }

        ToolbarItem(placement: .confirmationAction) {
            Button(page.primaryActionTitle) {
                store.triggerPrimaryAction(for: page.owningTab, utilityPage: page)
            }
        }
    }

    @ToolbarContentBuilder
    private func utilitiesHubToolbar() -> some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            Button {
                store.liveSummary = LiveShiftSummary.loadFromSharedDefaults()
                store.showNativeToast("Đã cập nhật số liệu ca", symbol: "arrow.clockwise.circle.fill")
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .accessibilityLabel("Làm mới tổng quan")
        }

        ToolbarItem(placement: .topBarTrailing) {
            overflowMenu(currentPage: nil)
        }

        ToolbarItem(placement: .confirmationAction) {
            Button("Thêm") {
                store.openGasPointsAndRun(jsCode: "if (typeof window.quickActionAddPoint === 'function') { window.quickActionAddPoint(); true; } else { false; }")
            }
        }
    }

    @ViewBuilder
    private func overflowMenu(currentPage: GasWebPage?) -> some View {
        Menu {
            Section("Nghiệp vụ ca") {
                Button {
                    store.openGasPointsAndRun(jsCode: "if (typeof openReportModal === 'function') { openReportModal(); true; } else { false; }")
                } label: {
                    Label("Báo cáo cuối ca", systemImage: "doc.text.fill")
                }

                Button {
                    store.openGasPointsAndRun(jsCode: "if (typeof openExpenseModal === 'function') { openExpenseModal(); true; } else { false; }")
                } label: {
                    Label("Quản lý chi tiêu ca", systemImage: "creditcard.fill")
                }

                Button {
                    store.openGasPointsAndRun(jsCode: "if (typeof openOutOfHoursModal === 'function') { openOutOfHoursModal(); true; } else { false; }")
                } label: {
                    Label("Thêm điểm ngoài ca", systemImage: "calendar.badge.plus")
                }

                Button {
                    store.openGasPointsAndRun(jsCode: "if (typeof openModal === 'function') { openModal('queue-modal'); true; } else { false; }")
                } label: {
                    Label("Hàng đợi đồng bộ", systemImage: "tray.full.fill")
                }

                Button {
                    store.openGasPointsAndRun(jsCode: "if (typeof openBatchStatusModal === 'function') { openBatchStatusModal(); true; } else { false; }")
                } label: {
                    Label("Chuyển tất cả chưa nộp", systemImage: "arrow.triangle.2.circlepath")
                }

                Button {
                    store.openGasPointsAndRun(jsCode: "if (typeof openQuickViewModal === 'function') { openQuickViewModal(); true; } else { false; }")
                } label: {
                    Label("Xem nhanh điểm theo ca", systemImage: "eye.fill")
                }

                Button {
                    store.openGasPointsAndRun(jsCode: "if (typeof exportToText === 'function') { exportToText(); true; } else { false; }")
                } label: {
                    Label("Xuất data của ca", systemImage: "square.and.arrow.up")
                }
            }

            Section("Công cụ chuyên sâu") {
                Button {
                    store.openUtilityPage(.salary)
                } label: {
                    Label("Tính công & lương", systemImage: GasWebPage.salary.symbolName)
                }

                Button {
                    store.openUtilityPage(.gasRemaining)
                } label: {
                    Label("Tính tiền gas còn lại", systemImage: GasWebPage.gasRemaining.symbolName)
                }

                Button {
                    store.openUtilityPage(.prediction)
                } label: {
                    Label("Dự đoán điểm gas", systemImage: GasWebPage.prediction.symbolName)
                }
            }

            Section("Giao diện & Hệ thống") {
                Picker("Chế độ hiển thị", selection: Binding(
                    get: { store.colorSchemeMode },
                    set: { store.applyColorScheme($0) }
                )) {
                    ForEach(AppColorSchemeMode.allCases) { mode in
                        Label(mode.title, systemImage: mode.symbolName).tag(mode)
                    }
                }

                Button {
                    store.openGasPointsAndRun(jsCode: "if (typeof openModal === 'function') { openModal('help-modal'); true; } else { false; }")
                } label: {
                    Label("Hướng dẫn sử dụng", systemImage: "questionmark.circle")
                }

                Button {
                    store.showAboutSheet = true
                } label: {
                    Label("Thông tin phiên bản", systemImage: "info.circle")
                }
            }

            if currentPage == .gasPoints {
                Section {
                    Button(role: .destructive) {
                        store.evaluateJS("if (typeof resetForm === 'function') resetForm();", on: .gasPoints)
                    } label: {
                        Label("Xóa trắng biểu mẫu", systemImage: "xmark.circle")
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel("Menu chức năng")
    }
}

private struct AboutGasManagerSheet: View {
    @ObservedObject var store: GasBridgeController
    @Environment(\.dismiss) private var dismiss

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "2"
        return "v\(short) (Build \(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Ứng dụng") {
                    LabeledContent("Tên ứng dụng", value: "Gas Manager V2")
                    LabeledContent("Phiên bản iOS", value: appVersion)
                    LabeledContent("Giao diện web", value: "v5.8 Liquid Glass")
                    LabeledContent("Kiến trúc", value: "Native SwiftUI iOS 26+")
                }

                Section("Chế độ màu") {
                    Picker("Hiển thị", selection: Binding(
                        get: { store.colorSchemeMode },
                        set: { store.applyColorScheme($0) }
                    )) {
                        ForEach(AppColorSchemeMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.symbolName).tag(mode)
                        }
                    }
                    .pickerStyle(.inline)
                }
            }
            .navigationTitle("Thông tin")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") {
                        dismiss()
                    }
                }
            }
        }
    }
}
