# Báo cáo Đề xuất Đề tài & Đặc tả Nghiệp vụ (Milestone 1)

## 1. Thông tin chung
* **Tên ứng dụng:** HealthMate (VKU Cross-Platform Health & Nutrition App)
* **Học phần:** Phát triển ứng dụng di động đa nền tảng (VKU)
* **Nền tảng công nghệ:** Flutter (Dart), Clean Architecture 3 lớp, Supabase (PostgreSQL + RLS + Edge Functions), SQLite (`sqflite` Offline-First), Google ML Kit (On-Device AI), Gemini API (LLM Coach).

## 2. Bài toán & Mục tiêu
Người dùng trẻ và sinh viên thường phải dùng nhiều ứng dụng rời rạc để theo dõi nước uống, giấc ngủ, cân nặng, bữa ăn và lịch tập, đồng thời nhiều ứng dụng bị gián đoạn khi mất kết nối mạng. **HealthMate** giải quyết bài toán này với 4 trụ cột:
1. **Theo dõi sức khỏe hợp nhất (Unified Daily Dashboard):** Nước uống, giấc ngủ, cân nặng, calo/macros và bài tập trong một giao diện tối giản, hỗ trợ Light/Dark mode.
2. **Offline-First & Đồng bộ tự động:** Toàn bộ thao tác ghi nhận được lưu ngay vào SQLite (`sqflite`) trên thiết bị và xếp hàng đồng bộ (Sync Queue) lên Supabase ngay khi thiết bị có mạng.
3. **AI thực dụng (Hybrid On-Device + Cloud):**
   * *On-Device AI (Google ML Kit):* Quét mã vạch sản phẩm và OCR đọc bảng thành phần dinh dưỡng trực tiếp không cần gửi ảnh nặng lên server.
   * *Cloud AI Coach (Gemini API qua Supabase Edge Function):* Phân tích dữ liệu sức khỏe cá nhân và gợi ý cải thiện an toàn theo phạm vi sức khỏe.
4. **Kiến trúc chuẩn & Kiểm thử tự động:** Tuân thủ nghiêm ngặt Clean Architecture 3 lớp (`data`, `domain`, `presentation`) và bộ Unit/Widget Tests tự động.

## 3. Danh sách 7 Luồng Màn hình Chính (dùng cho Figma Prototype M1)
1. **Luồng 1 — Xác thực & Onboarding:** Đăng nhập / Đăng ký (Supabase Auth hoặc chế độ Offline Guest) → Thiết lập hồ sơ cá nhân (chiều cao, cân nặng, mục tiêu nước & calo hằng ngày).
2. **Luồng 2 — Dashboard Hôm nay:** Thẻ tổng quan 4 chỉ số (Nước, Giấc ngủ, Calo, Vận động), thanh tiến độ mục tiêu, nút ghi nhanh (+250ml nước, thêm bữa ăn, bấm giờ tập), huy hiệu trạng thái đồng bộ Offline/Online.
3. **Luồng 3 — Chi tiết Theo dõi Sức khỏe (Nước / Giấc ngủ / Cân nặng):** Nhập log nhanh, lịch sử theo ngày, biểu đồ xu hướng 7 ngày (`fl_chart`).
4. **Luồng 4 — Theo dõi Vận động (Workout Timer):** Chọn loại bài tập (Chạy bộ, Gym, Yoga, Đạp xe), bấm giờ thời gian thực, ước lượng calo tiêu hao và lưu lịch sử buổi tập.
5. **Luồng 5 — Dinh dưỡng & Quét Thực phẩm AI (ML Kit):** Nhật ký bữa ăn theo ngày (Sáng/Trưa/Tối/Phụ), quét mã vạch (ML Kit Barcode + Open Food Facts), quét nhãn dinh dưỡng (ML Kit Text Recognition OCR) tự bóc tách kcal/protein/carbs/fat.
6. **Luồng 6 — Trợ lý Sức khỏe AI (HealthMate Coach):** Hỏi đáp dựa trên dữ liệu sức khỏe tổng hợp của chính người dùng, nhận nhận xét tức thì (Gemini Edge Function + phân tích cục bộ khi offline).
7. **Luồng 7 — Hồ sơ & Cài đặt:** Chỉnh sửa mục tiêu cá nhân, chuyển giao diện Sáng/Tối, kích hoạt đồng bộ thủ công, xem hàng đợi Offline Sync và đăng xuất.

## 4. Kiến trúc 3 lớp (Clean Architecture)
```text
Presentation (Pages, Widgets, Cubit/Bloc)
      │
      ▼
Domain (Entities, Abstract Repositories, UseCases)
      │
      ▼
Data (Models, SQLite LocalDataSource, Supabase RemoteDataSource, RepositoryImpl)
```
* **Dependency Rule:** `domain` không phụ thuộc vào Flutter, SQLite hay Supabase. Mọi phụ thuộc được đảo ngược thông qua interface và tiêm bằng `get_it`.
