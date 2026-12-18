# QA Checklist — HealthMate VKU trên Android (Issue #5)

Người phụ trách: **tunghuynh2611** · Nhánh: `feat/app-branding-and-qa`

Tài liệu gồm 2 phần: (A) kết quả kiểm thử tự động đã chạy, (B) checklist kiểm thử thủ công trên điện thoại Android thật. Lỗi phát hiện ở phần B ghi vào bảng cuối file **và** comment vào Issue #5.

---

## A. Kiểm thử tự động (đã chạy)

| Hạng mục | File test | Kết quả |
|---|---|---|
| 5 tab (`Hôm nay`, `Ăn uống`, `Tập luyện`, `AI Coach`, `Hồ sơ`) trên màn hình **320×568** và **360×640**, cả **Light & Dark** — không có `RenderFlex overflow` | `test/features/qa/app_qa_test.dart` | ✅ 4/4 |
| Hồ sơ: sửa mục tiêu nước/calo/ngủ (giá trị vượt ngưỡng bị chặn), đổi Dark Mode (lưu SharedPreferences), đăng xuất → đăng nhập lại giữ nguyên dữ liệu | `test/features/qa/app_qa_test.dart` | ✅ 1/1 |
| Toàn bộ test suite (`flutter test`, gồm cả #15 & #16) | `test/` | ✅ 63/63 |
| `flutter analyze` | — | ✅ 0 lỗi |

### Lỗi đã phát hiện & sửa trong nhánh này

Test màn hình nhỏ phát hiện các hàng (`Row`) không co giãn, gây tràn chữ khi tên/giá trị dài hoặc cỡ chữ hệ thống lớn:

| # | Vị trí | Hiện tượng | Cách sửa |
|---|---|---|---|
| 1 | `nutrition/.../net_calorie_card.dart` — `_FormulaRow` | Tràn ngang ở dòng công thức calo | Nhãn `Flexible` + ellipsis, giá trị `FittedBox(scaleDown)` |
| 2 | `nutrition/.../net_calorie_card.dart` — `_MacroBar` | Tràn ngang ở thanh Macro | Nhãn `Flexible` + ellipsis |
| 3 | `nutrition/.../nutrition_page.dart` — nút chọn ngày | Nhãn ngày tràn trên 320px | `Flexible` + ellipsis |
| 4 | `workout/.../workout_hub_page.dart` — tiêu đề "Mẫu buổi tập của tôi" | Tràn khi cạnh nút "Tạo mẫu riêng" | `Expanded`, tối đa 2 dòng |
| 5 | `ai_coach/.../coach_message_bubble.dart` — nhãn nguồn AI | Tràn trong bong bóng chat hẹp | `Flexible` + ellipsis |
| 6 | `ai_coach/.../coach_score_banner.dart` — "Điểm Sức khỏe" + nhãn | Tràn ngang | Đổi `Row` → `Wrap` |

> Lưu ý: test dùng font Ahem (mỗi ký tự rộng bằng cỡ chữ) nên khắt khe hơn font thật — đạt được trong test thì trên máy thật còn dư chỗ.

---

## B. Checklist thủ công trên điện thoại Android

**Thiết bị đề xuất:** 1 máy màn hình nhỏ (≤ 5.5", 720p) và 1 máy phổ biến (6–6.7", 1080p). Ghi rõ model + phiên bản Android.

Cài bản build: `flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk` (hoặc `flutter run --release` khi cắm cáp).

### B1. Thương hiệu: App Icon & Splash Screen
- [ ] Icon trên màn hình chính là **trái tim trắng + nhịp tim trên nền teal** (không còn logo Flutter).
- [ ] Tên dưới icon hiển thị **HealthMate VKU** (không bị cắt khó đọc).
- [ ] Android 8+: icon đổi hình đúng theo launcher (tròn / squircle), logo không bị cắt mép.
- [ ] Android 13+: bật *Themed icons* → icon đơn sắc hiển thị đúng.
- [ ] Mở app ở **Light Mode**: splash nền teal, logo trắng ở giữa.
- [ ] Mở app ở **Dark Mode** hệ thống: splash nền tối `#0B1120`, logo màu teal sáng.
- [ ] Android 12+: splash dùng SplashScreen API (icon giữa, nền đúng màu), chuyển sang app mượt, không nháy trắng.

### B2. Light / Dark Mode trên 5 tab
Với mỗi chế độ (Hồ sơ → *Giao diện tối*), duyệt lần lượt 5 tab và cuộn hết trang:
- [ ] Không có vạch sọc vàng-đen (overflow), không chữ bị cắt mất nghĩa.
- [ ] Chữ đủ tương phản trên nền (đặc biệt chữ phụ màu xám trong Dark Mode).
- [ ] Biểu đồ 7 ngày (nước, giấc ngủ), biểu đồ Gym hiển thị rõ ở cả hai chế độ.
- [ ] Bottom sheet / dialog (ghi giấc ngủ, cân nặng, chọn món, sửa mục tiêu) hiển thị đúng màu.
- [ ] Thử **cỡ chữ hệ thống lớn nhất** (Cài đặt → Hiển thị → Cỡ chữ): các tab vẫn dùng được.

### B3. Chức năng trang Hồ sơ
- [ ] Sửa **chiều cao/cân nặng** (qua thẻ Cân nặng trên Dashboard) → BMI trên Hồ sơ cập nhật đúng.
- [ ] Sửa **mục tiêu nước / calo / ngủ** → Dashboard cập nhật thanh tiến độ ngay.
- [ ] Nhập giá trị vô lý (ví dụ 99999 ml) → được giới hạn về 8000 ml.
- [ ] Đổi **Dark Mode** → tắt hẳn app, mở lại → vẫn giữ chế độ đã chọn.
- [ ] **Đồng bộ**: bấm đồng bộ khi có mạng → hàng đợi về 0; tắt Wi-Fi, thêm dữ liệu → hàng đợi tăng; bật lại → tự đồng bộ.
- [ ] **Đăng xuất** → về màn Đăng nhập; **đăng nhập lại** → dữ liệu cũ còn nguyên.

### B4. Luồng chính (smoke test)
- [ ] Đăng nhập / Offline → Onboarding 3 bước → Dashboard.
- [ ] Thêm nước, giấc ngủ, cân nặng; xoay ngang màn hình không lỗi.
- [ ] Ăn uống: thêm món, quét mã vạch / chụp ảnh (cấp quyền Camera).
- [ ] Tập luyện: bắt đầu buổi Gym, Rest Timer chạy khi khóa màn hình ngắn.
- [ ] AI Coach: nút gợi ý 1 chạm trả lời được (online & offline).

---

## C. Bảng ghi nhận lỗi (điền khi test máy thật)

| # | Thiết bị / Android | Màn hình | Mô tả lỗi | Mức độ | Trạng thái |
|---|---|---|---|---|---|
| 1 | | | | | |
| 2 | | | | | |
