# HealthMate — Ứng dụng Quản lý Sức khỏe & Dinh dưỡng Thông minh (VKU Capstone)

> **Học phần:** Phát triển ứng dụng di động đa nền tảng (Cross-Platform Mobile App Development)  
> **Trường:** Đại học Công nghệ Thông tin và Truyền thông Việt - Hàn (VKU) — Khoa Khoa học Máy tính  
> **Tech Stack:** Flutter (Dart) · Supabase (PostgreSQL + RLS + Edge Functions) · SQLite (`sqflite` Offline Sync) · Google ML Kit & Gemini AI

---

## 1. Giới thiệu đề tài

**HealthMate** là ứng dụng di động đa nền tảng xây dựng theo kiến trúc **Clean Architecture 3 lớp** và nguyên lý **Offline-First**, hỗ trợ người dùng theo dõi toàn diện sức khỏe hằng ngày:

* **Theo dõi hằng ngày:** Nước uống, giấc ngủ, cân nặng, bữa ăn (calo & macros), vận động/tập luyện.
* **Trí tuệ nhân tạo (AI):**
  * **On-Device AI (Google ML Kit):** Quét mã vạch sản phẩm & OCR đọc nhãn dinh dưỡng trực tiếp trên thiết bị.
  * **AI Health Coach (Gemini API qua Supabase Edge Function):** Tư vấn dinh dưỡng và phân tích xu hướng dựa trên dữ liệu cá nhân.
* **Offline-First Sync:** Ghi dữ liệu cục bộ vào SQLite (`sqflite`) khi mất mạng và tự động đồng bộ lên Supabase khi có kết nối.
* **Thống kê & Kiểm thử:** Biểu đồ xu hướng 7/30 ngày, Light/Dark theme, cùng bộ Unit & Widget Tests tự động.

---

## 2. Thành viên nhóm & Phân công

| STT | Họ và tên | MSSV | GitHub | Vai trò chính | Issues phụ trách |
| :-: | :--- | :--- | :--- | :--- | :-: |
| 1 | *(Cập nhật)* | *(Cập nhật)* | [@Hoangtrong-S1](https://github.com/Hoangtrong-S1) | Trưởng nhóm · Kiến trúc, Supabase Cloud, Offline Sync, CI/CD, AI Coach & Release APK | `#2`, `#8`, `#9`, `#10` |
| 2 | *(Cập nhật)* | *(Cập nhật)* | [@Txtien-225](https://github.com/Txtien-225) | Module Dinh dưỡng, Calo Pro, Kho món Việt/Favorites, BMR/TDEE, ML Kit & AI Vision QA | `#3`, `#6`, `#11`, `#12` |
| 3 | *(Cập nhật)* | *(Cập nhật)* | [@meomeohuhu](https://github.com/meomeohuhu) | Figma Prototype M1, Module Tập luyện Gym Pro, Lịch sử chi tiết, Cardio/HIIT & Biểu đồ 1RM | `#1`, `#4`, `#13`, `#14` |
| 4 | *(Cập nhật)* | *(Cập nhật)* | [@tunghuynh2611](https://github.com/tunghuynh2611) | Branding (App Icon), Dashboard Streak, Hồ sơ/Xuất báo cáo, QA thiết bị thật & Báo cáo/Slide M4 | `#5`, `#7`, `#15`, `#16` |

---

## 3. Lộ trình 4 Cột mốc (Milestones)

- [x] **M1 (10%):** Đề xuất đề tài, Yêu cầu nghiệp vụ (`docs/M1_PROPOSAL_AND_SPEC.md`) & chuẩn bị khung Figma Prototype
- [x] **M2 (15%):** Kiến trúc Clean Architecture 3 lớp, CSDL Supabase (RLS) & Core Features (Auth, Onboarding, Dashboard, Nước/Ngủ/Cân nặng/Tập luyện, Biểu đồ 7 ngày)
- [x] **M3 (15%):** Tích hợp AI (Google ML Kit Barcode/OCR + Gemini Edge Function), Offline Sync Engine (SQLite ↔ Supabase) & Automated Tests + CI
- [ ] **M4 (60%):** Hoàn thiện UI/Figma, Release APK, Video Demo (2–5 phút) & Slide bảo vệ

---

## 4. Kiến trúc thư mục (Clean Architecture 3 lớp)

```text
healthmate-vku/
├── lib/
│   ├── core/                    # Theme, DI (get_it), Router (go_router), Error, Local DB, Sync
│   └── features/                # Mỗi tính năng tuân thủ 3 lớp độc lập:
│       └── <feature>/
│           ├── data/            # Models, DataSources (Remote/Local), Repository Impl
│           ├── domain/          # Entities, Repository Interfaces, UseCases
│           └── presentation/    # Bloc/Cubit, Pages, Widgets
├── supabase/
│   ├── migrations/              # SQL schema & Row Level Security (RLS)
│   └── functions/               # Deno Edge Functions (AI Coach, Nutrition)
├── test/                        # Unit Tests & Widget Tests (phản chiếu cấu trúc lib/)
└── docs/                        # Báo cáo M1–M4, sơ đồ kiến trúc, hướng dẫn
```

---

## 5. Quy trình làm việc Git cho nhóm

1. **Clone dự án:**
   ```bash
   git clone https://github.com/Hoangtrong-S1/healthmate-vku.git
   cd healthmate-vku
   ```
2. **Tạo nhánh riêng cho từng tính năng từ `develop`:**
   ```bash
   git checkout develop
   git pull origin develop
   git checkout -b feature/<ten-tinh-nang>
   ```
3. **Commit rõ ràng theo chuẩn Conventional Commits:**
   * `feat: ...` (thêm tính năng mới)
   * `fix: ...` (sửa lỗi)
   * `test: ...` (bổ sung unit/widget test)
   * `docs: ...` (cập nhật tài liệu/báo cáo)
4. **Đẩy nhánh & tạo Pull Request** vào `develop` để cả nhóm review trước khi merge vào `main`.

---

## 6. Hướng dẫn cài đặt & Kiểm thử

```bash
git clone https://github.com/Hoangtrong-S1/healthmate-vku.git
cd healthmate-vku
cp .env.example .env   # (Tùy chọn: điền SUPABASE_URL & SUPABASE_ANON_KEY; không có vẫn chạy được Chế độ Offline)
flutter pub get
flutter analyze
flutter test
flutter run --dart-define-from-file=.env
flutter build apk --release --dart-define-from-file=.env
```

### Triển khai Backend Supabase (tùy chọn để bật đồng bộ Cloud & AI)
```bash
supabase db push
supabase secrets set GEMINI_API_KEY=<your_ai_api_key>
supabase functions deploy health-coach
supabase functions deploy analyze-food
```
