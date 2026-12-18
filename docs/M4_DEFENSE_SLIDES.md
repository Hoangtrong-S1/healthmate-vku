# Dàn ý Slide bảo vệ M4 — HealthMate VKU

**Thời lượng:** 10–12 phút trình bày + 1 phút video highlight (hoặc demo trực tiếp) · **14 slide** · Trọng tâm: **kiến trúc** và **demo thực tế**.

**Phong cách gợi ý:** nền trắng/xám nhạt, màu nhấn teal `#0D9488` (màu thương hiệu app), chữ tối `#0F172A`; font Be Vietnam Pro hoặc Inter; logo `docs/assets/app_icon_512.png`. Mỗi slide tối đa 5 ý, ưu tiên hình/sơ đồ hơn chữ.

**Phân vai trình bày (gợi ý):** Trưởng nhóm — slide 1–6, 9; @Txtien-225 — slide 7; @meomeohuhu — slide 8; @tunghuynh2611 — slide 10–14.

---

### Slide 1 — Trang bìa
- Logo HealthMate VKU + tên đề tài: *Ứng dụng Quản lý Sức khỏe & Dinh dưỡng Thông minh đa nền tảng*
- Học phần, GVHD, tên nhóm, 4 thành viên (họ tên, MSSV)
- Link GitHub + mã QR tải APK

> **Lời thoại:** "Kính chào thầy/cô, nhóm em xin trình bày đồ án HealthMate VKU — trợ lý sức khỏe cho sinh viên, chạy được cả khi không có mạng."

### Slide 2 — Vấn đề & Mục tiêu
- Sinh viên dùng 3–4 app rời rạc: nước, ngủ, ăn, tập
- App ngoại: thiếu món Việt, cần mạng liên tục, lời khuyên chung chung
- Mục tiêu: **1 app – dữ liệu thống nhất – Offline-First – AI dựa trên dữ liệu thật**

> **Lời thoại:** nêu một tình huống thật: "Ăn cơm gà ở căng tin, muốn biết bao nhiêu calo, trong khi Wi-Fi ký túc xá chập chờn."

### Slide 3 — Tính năng chính (7 luồng)
- Lưới 7 ô có icon: Đăng nhập & Onboarding · Dashboard · Nước/Ngủ/Cân nặng · Gym Pro · Dinh dưỡng & AI Vision · AI Coach Pro · Hồ sơ & Đồng bộ
- Ảnh ghép 3 màn hình đẹp nhất (Dashboard, Gym, AI Coach)

### Slide 4 — Công nghệ sử dụng
- Flutter · Dart · BLoC/Cubit · `get_it` · `go_router`
- SQLite (`sqflite`) · Supabase (Auth, PostgreSQL + RLS, Edge Functions)
- Google ML Kit (Barcode, OCR) · LLM: Gemini / Gemma / Llama
- Lý do chọn: một mã nguồn cho nhiều nền tảng; Supabase có RLS và serverless sẵn

### Slide 5 — Kiến trúc Clean Architecture 3 lớp ⭐
- Sơ đồ 3 lớp: Presentation → Domain ← Data (lấy từ Báo cáo, mục 2.1–2.2)
- Ví dụ một luồng thật: bấm "+250 ml" → `HealthCubit` → `AddWaterLogUseCase` → `HealthRepository` → SQLite + `sync_queue`
- Nhấn mạnh: Domain **thuần Dart**, test được không cần thiết bị

> **Lời thoại:** "Nhờ đảo ngược phụ thuộc, nếu đổi Supabase sang Firebase thì chỉ viết lại lớp Data, Domain và UI giữ nguyên."

### Slide 6 — State Management & Dependency Injection
- Cubit + state bất biến (`Equatable`, `copyWith`)
- `AuthState` dạng `sealed class` + `go_router` tự điều hướng Login → Onboarding → Dashboard
- `get_it`: đăng ký theo tầng; override CSDL in-memory khi test
- `Either<Failure, T>` thay cho ném exception

### Slide 7 — Cơ sở dữ liệu & Bảo mật ⭐
- ERD 6 bảng (`user_profiles` + 5 bảng log)
- SQLite (nguồn chính) ↔ PostgreSQL (đồng bộ); UUID tạo trên máy; xóa mềm
- **Row Level Security**: `auth.uid() = user_id` — đoạn SQL ngắn trên slide
- Ràng buộc `CHECK` chặn dữ liệu vô lý

### Slide 8 — Offline-First Sync Queue ⭐
- Sơ đồ tuần tự (Báo cáo mục 4.1): ghi SQLite → `sync_queue` → có mạng → upsert Supabase
- Lỗi → giữ lại, `retry_count + 1`; không bao giờ mất dữ liệu
- Ảnh: chip "3 chờ đồng bộ" → "Đã đồng bộ"

> **Lời thoại:** "Phần demo nhóm em sẽ tắt Wi-Fi ngay trước mặt hội đồng để chứng minh."

### Slide 9 — Tích hợp AI (Hybrid On-Device + Cloud) ⭐
- Bảng 4 dòng: Barcode · OCR (trên máy) | AI Vision · AI Coach Pro (cloud + dự phòng offline)
- An toàn: khóa API ở Supabase Secrets, AI chỉ dùng số liệu thật, không chẩn đoán bệnh
- Ảnh: chụp đĩa cơm → kết quả calo; AI Coach trả lời có nút hành động

### Slide 10 — Trải nghiệm & Gắn kết người dùng
- **🔥 Habit Streak**: chuỗi ngày uống đủ nước, chuỗi ghi nhật ký
- Cốc mặc định 200/250/350 ml; Dark Mode; icon + splash thương hiệu
- **Xuất báo cáo 7 ngày** JSON/CSV/Văn bản để sao lưu hoặc gửi chuyên gia tư vấn
- Onboarding có kiểm tra dữ liệu: không cho đặt mục tiêu dưới BMI 18.5

### Slide 11 — Demo trực tiếp / Video
- Chiếu video 3–5 phút (`docs/M4_DEMO_VIDEO_SCRIPT.md`) hoặc demo trên điện thoại qua phản chiếu màn hình (scrcpy)
- Phương án dự phòng: video quay sẵn nếu demo trực tiếp lỗi mạng/thiết bị

### Slide 12 — Kiểm thử & Chất lượng ⭐
- `flutter analyze`: **0 lỗi** · `flutter test`: **63/63 đạt** *(cập nhật số cuối cùng)*
- Phủ: Domain (BMR, 1RM, Streak, Validator) · Repository với SQLite thật · Widget test các luồng chính · QA màn hình 320px Light/Dark
- GitHub Actions CI chạy trên mỗi Pull Request (ảnh CI xanh)
- QA trên điện thoại thật: checklist + 6 lỗi tràn bố cục đã phát hiện và sửa

### Slide 13 — Quy trình nhóm & Phân công
- Bảng 4 thành viên × Issue phụ trách
- Git flow: `feat/*` → PR → review + CI → `develop` → `main`
- Ảnh GitHub Insights → Contributors

### Slide 14 — Kết luận & Hướng phát triển
- Đã đạt: 7 luồng, Offline-First, AI hybrid, RLS, kiểm thử tự động, APK release
- Hạn chế: thông báo đẩy nhắc uống nước chưa có; AI Vision phụ thuộc chất lượng ảnh; chưa có iOS bản phát hành
- Hướng phát triển: push notification, đồng bộ Google Fit / Health Connect, đồng hồ thông minh, chia sẻ báo cáo PDF
- "Cảm ơn thầy/cô đã lắng nghe — mời hội đồng đặt câu hỏi"

---

## Câu hỏi hội đồng có thể đặt & ý trả lời

| Câu hỏi | Ý trả lời chính |
|---|---|
| Vì sao chọn Cubit thay vì Bloc đầy đủ / Provider / Riverpod? | Cubit gọn, đủ cho luồng sự kiện đơn giản; vẫn hệ sinh thái `flutter_bloc` (BlocBuilder, test dễ); có thể nâng lên Bloc khi cần event phức tạp |
| Hai thiết bị cùng sửa một bản ghi thì sao? | Bản ghi là log chỉ thêm (append-only), UUID tạo trên máy → hầu như không xung đột; với hồ sơ, `upsert` ghi đè nên bản được đồng bộ sau cùng sẽ thắng (*last-write-wins*) — hướng cải tiến: so sánh `updated_at` trước khi ghi |
| Nếu khóa `anon` bị lộ? | Khóa `anon` vốn công khai; RLS chặn truy cập chéo; khóa AI chỉ nằm trên server |
| AI trả lời sai về y tế? | Prompt bắt buộc dựa trên số liệu thật, không chẩn đoán/kê đơn; có rào chắn khi người dùng mô tả triệu chứng bệnh (có test kiểm chứng) |
| Test có chạy trên CSDL thật không? | Có — SQLite in-memory qua `sqflite_common_ffi`, cùng schema với app |
| App xử lý mất mạng giữa chừng khi đồng bộ? | Mục chưa gửi xong vẫn còn trong hàng đợi; mục lỗi tăng `retry_count`; lần có mạng sau sẽ gửi tiếp; `upsert` nên gửi lại không tạo bản trùng |
