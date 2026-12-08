# 📜 Lịch Sử Phiên Bản & Nhật Ký Thay Đổi — Gas Manager V2

Tài liệu này là **Single Source of Truth** ghi lại lịch sử phát triển của dự án độc lập **Gas Manager V2 (Web & iOS Native App)**.

---

## 📑 Danh mục phiên bản

- [Build 12 (v2.0 / UI v5.8) - Thay nút Lưu hàng đợi & Tải lại bằng nút Thêm nhanh cùng hàng với Lưu thông tin](#build-12-v20--ui-v58---2026-12-08)
- [Build 11 (v2.0 / UI v5.8) - Sửa lỗi giao diện bàn phím iOS che form & đẩy modal Chi tiêu / Báo cáo lên sau Toolbar](#build-11-v20--ui-v58---2026-12-08)
- [Build 10 (v2.0 / UI v5.8) - Thiết kế lại Widget nhỏ (Phương án 1) & mở nhanh Thêm điểm gas](#build-10-v20--ui-v58---2026-12-07)
- [Build 9 (v2.0 / UI v5.8) - Tự động ẩn bàn phím/blur tab cũ khi chuyển tab (chống rò rỉ gợi ý `<datalist>`)](#build-9-v20--ui-v58---2026-12-07)
- [Build 8 (v2.0 / UI v5.8) - Đồng bộ tức thời lịch sử Clipboard khi tạo Báo cáo giữa các tab](#build-8-v20--ui-v58---2026-12-07)
- [Build 7 (v2.0 / UI v5.8) - Sửa lỗi Widget không hiển thị số tiền chi tiêu (`gasWidgetBridge` & `GasWidget`)](#build-7-v20--ui-v58---2026-12-07)
- [Build 6 (v2.0 / UI v5.8) - Sửa triệt để lỗi đơ cảm ứng & lỗi nội dung bị đè sau Toolbar](#build-6-v20--ui-v58---2026-12-06)
- [Build 5 (v2.0 / UI v5.8) - Đồng đều kích thước ô Thao tác nhanh & Giữ nguyên dữ liệu khi chuyển tab](#build-5-v20--ui-v58---2026-12-06)
- [Build 4 (v2.0 / UI v5.8) - Sửa lỗi SPM `CapApp-SPM/Package.swift` (`.v18` trên `swift-tools-version: 5.9`)](#build-4-v20--ui-v58---2026-12-06)
- [Build 3 (v2.0 / UI v5.8) - Sửa lỗi biên dịch Xcode (`SWIFT_VERSION = 5.0`, Concurrency & CI log)](#build-3-v20--ui-v58---2026-12-06)
- [Build 2 (v2.0 / UI v5.8) - Giao diện Native SwiftUI Liquid Glass chuẩn Apple iOS 26+](#build-2-v20--ui-v58---2026-12-06)
- [Build 1 (v2.0 / UI v5.7 baseline) - Khởi tạo project độc lập Gas Manager V2](#build-1-v20--ui-v57-baseline---2026-12-06)

---

## [Build 12 (v2.0 / UI v5.8)] - 2026-12-08
- **Commit SHA**: `main` (tối ưu cụm nút thao tác chính trên form Điểm gas sau commit `d32e287`)
- **Mục tiêu**: Bỏ nút **Lưu hàng đợi** (`#btn-queue-add`) và nút **Tải lại** (`.btn-reload`) dưới form chính, thay bằng nút **Thêm nhanh** (`#btn-quick-add`) gọi `quickActionAddPoint()` và bố trí nằm cùng 1 hàng với nút **Lưu thông tin** để tiết kiệm diện tích.
- **Chi tiết kỹ thuật**:
  - `index.html` & `www/index.html`:
    - Cập nhật `.button-group` (desktop & `@media (max-width: 640px)`) dùng `grid-template-columns: repeat(2, minmax(0, 1fr))` để 2 nút luôn nằm ngang trên cùng 1 hàng gọn gàng.
    - Xóa `#btn-queue-add` và `.btn-reload` trong `.button-group.control-actions`, thêm nút `#btn-quick-add` (`Thêm nhanh`, `onclick="quickActionAddPoint()"`).
    - Cập nhật `editItem()` và `resetForm()` để ẩn `#btn-quick-add` khi đang sửa điểm (`[ Cập nhật ] [ Hủy ]` trên 1 hàng) và hiện lại khi quay về form thêm mới.
    - Giữ nguyên toàn bộ hàm nền `luuVaoHangDoi()`, `taiDuLieu()`, modal hàng đợi và nút làm mới/thêm trên thanh công cụ native.
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Tăng `CURRENT_PROJECT_VERSION` lên `12`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 11 (v2.0 / UI v5.8)] - 2026-12-08
- **Commit SHA**: `main` (hotfix giao diện bàn phím modal Chi tiêu & Báo cáo sau commit `2f4c9aa`)
- **Mục tiêu**: Sửa triệt để lỗi khi nhập khoản chi hoặc chọn chip chi tiêu có sẵn trong modal **Quản lý chi tiêu trong ca (`#expense-modal`)** và **Báo cáo cuối ca (`#report-modal`)**, bàn phím iOS che khuất ô nhập liệu hoặc đẩy modal trượt lên sau thanh công cụ Liquid Glass phía trên.
- **Chi tiết kỹ thuật**:
  - `resources/ios/Sources/Views/GasRootView.swift` & `ios/App/App/Sources/Views/GasRootView.swift`: Thêm `.ignoresSafeArea(.keyboard)` cho `GeometryReader` đo safe-area trong `webTabBody` để `--ios-bottom-inset` chỉ đo thanh Tab Bar tĩnh, không bị đội lên theo chiều cao bàn phím.
  - `resources/ios/Sources/App/GasBridgeController.swift` & `ios/App/App/Sources/App/GasBridgeController.swift`: Lắng nghe `UIResponder.keyboardWillChangeFrameNotification` và `keyboardWillHideNotification`, truyền biến `--ios-keyboard-height`, class `ios-keyboard-open` và sự kiện `ios-keyboard-change` vào `WKWebView`; reset khi chuyển tab qua `dismissKeyboardForTabSwitch()`.
  - `assets/ios26-liquid-glass-shell.css` & `www/assets/ios26-liquid-glass-shell.css`: Giữ `.modal-content` ở chế độ flex column `overflow: hidden` (chỉ cuộn bên trong `.modal-body`), neo modal khít trong vùng nhìn giữa thanh tiêu đề và mép trên bàn phím qua `--ios-modal-visible-height` / `--ios-vv-offset-top`, đồng thời thu gọn header/footer 1 dòng trên `#expense-modal` và `#report-modal` khi bàn phím mở để tối đa không gian nhập liệu.
  - `index.html` & `www/index.html`: Thêm `syncModalViewportForKeyboard()` + `ensureModalFieldVisible()` chỉ cuộn `modalBody.scrollTop` (tránh `scrollIntoView` làm trượt viewport ngoài), dùng `focus({ preventScroll: true })` trong `selectExpenseChip()` & `addNewExpenseTemplatePrompt()`, và chỉ chạy `window.scrollTo` ở `focusout` khi không có modal đang mở.
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Tăng `CURRENT_PROJECT_VERSION` lên `11`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 10 (v2.0 / UI v5.8)] - 2026-12-07
- **Commit SHA**: `main` (nâng cấp Widget nhỏ sau commit `2c9413e`)
- **Mục tiêu**: Thiết kế lại Widget cỡ nhỏ (`2x2`) theo Phương án 1 hiển thị trực quan đầy đủ thông tin ca và bấm vào sẽ mở thẳng màn hình tạo nhanh điểm gas (`gasmanagerv2://add_point`).
- **Chi tiết kỹ thuật**:
  - `GasWidget.swift` (`GasWidgetSmallView`): Hiển thị 4 tầng cân đối không cắt chữ tên ca (Header tên ca + huy hiệu số điểm, Doanh thu lớn, Thanh tiến độ nộp tiền + tổng chi tiêu ca, Thanh nút `+ Thêm điểm`), bỏ padding kép thừa và gắn `.widgetURL(URL(string: "gasmanagerv2://add_point"))`.
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Tăng `CURRENT_PROJECT_VERSION` lên `10`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 9 (v2.0 / UI v5.8)] - 2026-12-07
- **Commit SHA**: `main` (hotfix gợi ý bàn phím khi chuyển tab sau commit `1a46ec1`)
- **Mục tiêu**: Ngăn danh sách gợi ý `<datalist>` điểm gas từ tab **Điểm gas** hiển thị lên thanh gợi ý bàn phím số khi chuyển sang tab **Đếm tiền**.
- **Chi tiết kỹ thuật**:
  - `GasBridgeController.swift` & `GasRootView.swift`: Thêm `dismissKeyboardForTabSwitch()` kích hoạt qua `.onChange(of: store.selectedTab)` và `.onChange(of: store.utilityPath)`, đóng phiên bàn phím hệ thống (`hostWindow?.endEditing(true)`) và tự `blur()` phần tử đang focus ở các WebView nền mà không ảnh hưởng đến dữ liệu đang nhập.
  - `diemtien.html`: Tắt `autocomplete`, `autocorrect`, `autocapitalize`, `spellcheck` trên ô nhập số lượng tờ tiền `.bill-input`.
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Tăng `CURRENT_PROJECT_VERSION` lên `9`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 8 (v2.0 / UI v5.8)] - 2026-12-07
- **Commit SHA**: `main` (hotfix đồng bộ lịch sử Clipboard sau commit `70452c1`)
- **Mục tiêu**: Khắc phục lỗi sau khi bấm nút **Tạo báo cáo**, mục báo cáo và xuất data chưa hiển thị ngay trong tab **Clipboard** (dù đã chép vào bộ nhớ tạm của máy).
- **Chi tiết kỹ thuật**:
  - `index.html` & `clipboard.html`: Gửi sự kiện `clipboardUpdated` qua `gasShellBridge` mỗi khi `clipboard_history` thay đổi (từ `saveClipboardToHistory`, `deleteItem`, `btn-clear-all`, `executeMergeShift`, `updateTimestampAndMoveToTop`), đồng thời bổ sung `window.loadHistory` và listener `storage` trên `clipboard.html`.
  - `GasBridgeController.swift`: Tiếp nhận `clipboardUpdated`, đồng bộ an toàn chuỗi JSON sang các WebView khác qua `JSONSerialization`, và tự gọi `refreshClipboardTab(_:)` mỗi khi chuyển sang tab **Clipboard**.
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Tăng `CURRENT_PROJECT_VERSION` lên `8`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 7 (v2.0 / UI v5.8)] - 2026-12-07
- **Commit SHA**: `main` (hotfix đồng bộ chi tiêu Widget sau commit `5147e48`)
- **Mục tiêu**: Khắc phục triệt để lỗi Widget luôn hiển thị `0 đ` ở vòng tròn Chi tiêu mặc dù bên trong app đã thêm khoản chi tiêu.
- **Chi tiết kỹ thuật**:
  - `SceneDelegate.swift` & `GasBridgeController.swift`: Gọi `configureMessageHandler(self)` trước `win.makeKeyAndVisible()`, tách `registeredMessageHandlerPages` độc lập với `configuredPages` để đảm bảo `gasWidgetBridge`, `gasLocationBridge`, `gasShellBridge` luôn được gắn trên WebView trang `Điểm gas` (Build 6 từng gắn `configuredPages` lúc `messageHandler` còn `nil` khiến `gasWidgetBridge` bị bỏ qua), đồng thời gọi `syncWidgetFromGasPoints()` khi `sceneWillResignActive`.
  - `GasWidget.swift`: Bổ sung helper `parseExpensesMap(_:)` để parse an toàn `expensesByShift` từ `[String: Any]` (xử lý được cả `NSNumber`/`Int`/`Double`).
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Tăng `CURRENT_PROJECT_VERSION` lên `7`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 6 (v2.0 / UI v5.8)] - 2026-12-06
- **Commit SHA**: `main` (hotfix cảm ứng & safe-area sau commit `d8433ee`)
- **Mục tiêu**:
  1. Khắc phục triệt để tình trạng phần nội dung trên cùng (`Ca ...`, ô tìm kiếm `Vị trí`) bị đẩy lên nằm đè sau thanh Toolbar Liquid Glass.
  2. Khắc phục triệt để tình trạng trang `Điểm gas` thỉnh thoảng bị đơ cảm ứng / khóa cuộn khi thao tác nhiều hoặc mở app liên tục.
- **Chi tiết kỹ thuật**:
  - `GasRootView.swift` & `GasWebSlotView.swift`: Tách lớp đo Safe Area thực tế bằng `GeometryReader` (gắn `.allowsHitTesting(false)`, không gắn `.ignoresSafeArea()`) khỏi `GasWebSlotView` để đo chính xác cả chiều cao thanh `NavigationStack` Toolbar, tránh bị tụt `--ios-top-inset` xuống `59px`; chỉ attach WebView khi chưa gắn để loại bỏ vòng lặp `updateUIView`.
  - `GasBridgeController.swift` & `SceneDelegate.swift`: Đặt ngưỡng floor `minTop`, chỉ đăng ký `WKScriptMessageHandler`/`WKUserScript`/KVO 1 lần cho mỗi trang, bổ sung `sanitizeInteractionState()` khi `sceneDidBecomeActive` để đảm bảo `isUserInteractionEnabled` / `isScrollEnabled` luôn bật và dọn `no-scroll` kẹt (nếu không có modal mở).
  - `ios26-liquid-glass-shell.css` & 7 file HTML: Nâng fallback `--ios-top-inset: 116px`, khóa `pointer-events: none` cho `#sidebar`/`#sidebar-overlay`/`.page-loader-overlay.hidden`, vô hiệu hóa `openSidebar()` và `setupSidebarSwipe()` khi chạy trong `ios-native-shell` để vuốt mép trái không kích hoạt sidebar ẩn gây khóa `no-scroll`, và vá `setupPullToRefresh()` trong `index.html` luôn reset `startY` khi ngắt cử chỉ (`blur`/`visibilitychange`).
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Tăng `CURRENT_PROJECT_VERSION` lên `6`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 5 (v2.0 / UI v5.8)] - 2026-12-06
- **Commit SHA**: `main` (cải tiến UX & kiến trúc Multi-WebView sau commit `7c57160`)
- **Mục tiêu**:
  1. Căn đều 100% kích thước các ô trong mục "Thao tác nhanh ca" trên tab **Tiện ích** và sửa lỗi thiếu icon/cắt chữ.
  2. Giữ nguyên hoàn toàn dữ liệu đang nhập, DOM và vị trí cuộn khi chuyển qua lại giữa các tab dưới dock (không reload trang web khi chuyển tab).
- **Chi tiết kỹ thuật**:
  - `UtilitiesHubView.swift` & `GasRootView.swift`: Thay `clock.badge.plus` (không tồn tại trong SF Symbols) bằng `calendar.badge.plus`; rút gọn nhãn `"Hàng đợi đồng bộ"` ➔ `"Hàng đợi"`; cố định khung icon (`26x26`) và chiều cao tối thiểu (`minHeight: 56`) + `.minimumScaleFactor(0.85)` cho `quickActionTile`; đọc Build number động từ `CFBundleVersion`.
  - `GasBridgeController.swift` & `SceneDelegate.swift`: Áp dụng kiến trúc Multi-WebView khởi tạo lười (`GasPageBridgeViewController: CAPBridgeViewController` override `instanceDescriptor()` đặt `appStartPath = page.fileName` cho từng tab/trang). Tất cả WebView dùng chung `WKWebsiteDataStore` và origin `capacitor://localhost` nên chia sẻ 100% `localStorage`, đồng thời mỗi tab giữ sống độc lập DOM và input đang nhập dở khi chuyển tab qua lại.
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Tăng `CURRENT_PROJECT_VERSION` lên `5`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 4 (v2.0 / UI v5.8)] - 2026-12-06
- **Commit SHA**: `main` (hotfix SPM sau Run #4 `362859d`)
- **Mục tiêu**: Khắc phục lỗi `xcodebuild: error: Could not resolve package dependencies:` phát sinh do `npx cap sync ios` sinh `platforms: [.iOS(.v18)]` vào `Package.swift` dùng `swift-tools-version: 5.9`.
- **Chi tiết kỹ thuật**:
  - `.github/workflows/build-ipa.yml`: Vá `ios/App/CapApp-SPM/Package.swift` (`.iOS(.v18)` / `.iOS(.v26)` ➔ `.iOS(.v15)`) ngay sau bước `npx cap sync ios` và mở rộng ngữ cảnh `::error::` lên 6 dòng.
  - `ios/App/CapApp-SPM/Package.swift`: Cập nhật `platforms: [.iOS(.v15)]` đồng bộ cục bộ (giữ nguyên `IPHONEOS_DEPLOYMENT_TARGET = 18.0` ở `project.pbxproj` cho App và GasWidgetExtension).
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Tăng `CURRENT_PROJECT_VERSION` lên `4`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 3 (v2.0 / UI v5.8)] - 2026-12-06
- **Commit SHA**: `main` (hotfix build sau commit `123f305`)
- **Mục tiêu**: Khắc phục lỗi `xcodebuild` trên GitHub Actions Run #3 (`123f305`) và nâng cấp chuẩn concurrency / log lỗi CI.
- **Chi tiết kỹ thuật**:
  - `resources/ios/project.pbxproj` & `ios/App/App.xcodeproj/project.pbxproj`: Đổi `SWIFT_VERSION` từ `5.10` (không hợp lệ với `-swift-version` trong `xcodebuild`) về `5.0` (chế độ ngôn ngữ Swift 5 trên trình biên dịch Xcode 26 / Swift 6.2, vẫn kích hoạt đầy đủ `#if compiler(>=6.2)` + `if #available(iOS 26.0, *)`), bọc ngoặc kép cho đường dẫn `Sources/...`, và tăng `CURRENT_PROJECT_VERSION` lên `3`.
  - `GasBridgeController.swift`, `GasWebSlotView.swift`, `SceneDelegate.swift`: Làm sạch các closure `@Sendable` / `@MainActor` cho trình biên dịch Swift 6.2 trên Xcode 26.
  - `.github/workflows/build-ipa.yml`: Bổ sung `tail -n 60 xcodebuild.log` và annotation `::error::` khi `xcodebuild` lỗi.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 2 (v2.0 / UI v5.8)] - 2026-12-06
- **Commit SHA**: `main` (xem lịch sử `git log -n 1` sau commit này)
- **Mục tiêu**:
  1. Thiết kế lại toàn bộ giao diện ứng dụng iOS theo chuẩn **Liquid Glass Native SwiftUI iOS 26+** mà vẫn giữ nguyên 100% logic nghiệp vụ, dữ liệu, cầu nối Widget (`gasWidgetBridge`), GPS (`gasLocationBridge`), Deep Link (`gasmanagerv2://`) và Quick Actions từ bản Build 1.
  2. Chuẩn hóa bộ App Icon 3 biến thể (`Light` RGB / `Dark` RGBA / `Tinted` RGBA), nâng nền tảng build lên iOS 18.0 / Swift 5.10 / Xcode 26 SDK trên CI `macos-15`, và loại bỏ 100% emoji khỏi giao diện.
- **Chi tiết kỹ thuật**:
  - **Tầng Native SwiftUI Liquid Glass (`resources/ios/Sources/`)**:
    - `Theme/LiquidGlassStyle.swift`: Tầng helper chuẩn Apple iOS 26+ (`LiquidGlassGroup` dùng `GlassEffectContainer`, `liquidGlassSurface`, `liquidGlassCapsule`, `liquidGlassCircle`, `liquidGlassButton` với `#if compiler(>=6.2)` + `if #available(iOS 26.0, *)` và fallback `.ultraThinMaterial` cho iOS 18–25).
    - `App/GasAppTab.swift` & `App/GasBridgeController.swift`: Kiến trúc 5 tab native (`Điểm gas`, `Đếm tiền`, `Vị trí`, `Clipboard`, `Tiện ích`) bọc một `CAPBridgeViewController` duy nhất, giữ nguyên `localStorage`, session, KVO đồng bộ URL không ghi đè `navigationDelegate`, và inject CSS insets + đồng bộ theme Tự động / Sáng / Tối.
    - `Views/GasRootView.swift` & `Views/UtilitiesHubView.swift` & `Views/GasWebSlotView.swift`: Dùng native `TabView(selection:)` + `Tab(...)`, `NavigationStack` + `.toolbar` (`.topBarLeading`, `Menu` ở `.topBarTrailing`, `.confirmationAction`), Hub Tiện ích native chứa Công & lương (`tinhluong.html`), Gas còn lại (`tinhgascon.html`), Dự đoán (`dudoandiemgas.html`) và các lối tắt ca nhanh, 100% SF Symbols, không lồng kính trong kính.
    - `SceneDelegate.swift`: Khởi chạy `UIHostingController(rootView: GasRootView(...))`, bổ sung `gasShellBridge`, đồng bộ Deep Links & 3D Touch Quick Actions với tab native.
  - **Giao diện Web trong vỏ iOS & Dọn Emoji**:
    - Tạo `assets/ios26-liquid-glass-shell.css` (scope `html.ios-native-shell` để giữ nguyên bản web độc lập), ẩn thanh header/sidebar cũ trên iOS, cho phép nội dung trượt qua sau thanh kính nổi trên/dưới, thẻ phẳng chống lồng kính.
    - Nhúng stylesheet vào cả 7 trang HTML (`index.html`, `diemtien.html`, `vitri.html`, `tinhluong.html`, `tinhgascon.html`, `dudoandiemgas.html`, `clipboard.html`), thay toàn bộ emoji bằng vector SVG sạch sẽ, nâng `<span class="version-tag">v5.8</span>`.
  - **App Icon & Cấu hình Build**:
    - Thiết kế mới `AppIcon-Light.png` (RGB không alpha), `AppIcon-Dark.png` (RGBA nền trong suốt), `AppIcon-Tinted.png` (RGBA đơn sắc luminosity mask nền trong suốt) cùng `Contents.json`.
    - Cập nhật `project.pbxproj` (`IPHONEOS_DEPLOYMENT_TARGET = 18.0`, `SWIFT_VERSION = 5.10`, `CURRENT_PROJECT_VERSION = 2`) và `.github/workflows/build-ipa.yml` chọn Xcode 26 SDK mới nhất trên `macos-15`.
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert HEAD
  ```

---

## [Build 1 (v2.0 / UI v5.7 baseline)] - 2026-12-06
- **Commit SHA**: `0dcce20`
- **Baseline**: Sao chép sạch từ bản ổn định `gas` `v5.7` (commit `735f208`), tách hoàn toàn khỏi lịch sử Git và cấu hình của project cũ.
- **Mục tiêu**:
  1. Tạo workspace & repository độc lập `nhdien07122012/gas-v2` để thiết kế lại giao diện iOS mà không ảnh hưởng đến ứng dụng `v5.7` đang chạy ổn định.
  2. Tách toàn bộ định danh iOS để có thể cài đặt song song cả 2 ứng dụng trên cùng một iPhone.
- **Thông số định danh riêng của Gas Manager V2**:
  - **Bundle ID App**: `com.vnpost.gasmanager.v2`
  - **Bundle ID Widget**: `com.vnpost.gasmanager.v2.GasWidget`
  - **App Group**: `group.com.vnpost.gasmanager.v2`
  - **URL Scheme**: `gasmanagerv2://`
  - **Tên hiển thị**: `Gas Manager V2`
  - **Marketing Version / Build**: `2.0` / `Build 1`
  - **Tên file IPA CI/CD**: `Gas-Manager-V2.ipa`
- **Lệnh khôi phục (Revert)**:
  ```bash
  git revert 0dcce20
  ```
