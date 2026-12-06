# 📜 Lịch Sử Phiên Bản & Nhật Ký Thay Đổi — Gas Manager V2

Tài liệu này là **Single Source of Truth** ghi lại lịch sử phát triển của dự án độc lập **Gas Manager V2 (Web & iOS Native App)**.

---

## 📑 Danh mục phiên bản

- [Build 1 (v2.0 / UI v5.7 baseline) - Khởi tạo project độc lập Gas Manager V2](#build-1-v20--ui-v57-baseline---2026-12-06)

---

## [Build 1 (v2.0 / UI v5.7 baseline)] - 2026-12-06
- **Commit SHA**: `(pending)`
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
  git revert <commit-sha>
  ```
