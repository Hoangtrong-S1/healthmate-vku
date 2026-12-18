# HealthMate — Ứng dụng Quản lý Sức khỏe & Dinh dưỡng Thông minh (VKU Capstone)

> **Học phần:** Phát triển ứng dụng di động đa nền tảng (Cross-Platform Mobile App Development) — Lớp **23SE5**  
> **Trường:** Đại học Công nghệ Thông tin và Truyền thông Việt - Hàn (VKU) — Khoa Khoa học Máy tính  
> **Giảng viên hướng dẫn:** TS. Nguyễn Thanh Tuấn  
> **Tech Stack:** Flutter (Dart) · Supabase (PostgreSQL + RLS + Edge Functions) · SQLite (`sqflite` / `sqflite_common_ffi_web` Offline Sync) · Google ML Kit & Hybrid Cloud AI (Gemma 4 / Gemini 2.5 Flash / Llama)

---

## 1. Liên kết Sản phẩm & Tài liệu Nộp bài (M1 – M4)

- **Figma Interactive Prototype (8 màn hình Light/Dark + Design System):** https://www.figma.com/design/DUI6CZBqapgDYutLeTdfkB
- **Release APK chính thức (`v1.0.0`):** https://github.com/Hoangtrong-S1/healthmate-vku/releases/tag/v1.0.0
- **Báo cáo tổng kết hoàn chỉnh:** [BaoCao_HealthMate_VKU_HoanChinh.pdf](docs/BaoCao_HealthMate_VKU_HoanChinh.pdf) · [BaoCao_HealthMate_VKU_HoanChinh.docx](docs/BaoCao_HealthMate_VKU_HoanChinh.docx)
- **Tài liệu M1–M4:** [Đề xuất & Đặc tả M1](docs/M1_PROPOSAL_AND_SPEC.md) · [Báo cáo Markdown M4](docs/M4_FINAL_REPORT.md) · [Dàn ý Slide](docs/M4_DEFENSE_SLIDES.md) · [Kịch bản Video Demo](docs/M4_DEMO_VIDEO_SCRIPT.md) · [QA AI Coach](docs/ISSUE_10_AI_COACH_QA_REPORT.md)

---

## 2. Giới thiệu đề tài

**HealthMate** là ứng dụng đa nền tảng (Android, iOS, Web, Desktop) xây dựng theo kiến trúc **Clean Architecture 3 lớp** và nguyên lý **Offline-First**, hỗ trợ sinh viên và người dùng trẻ theo dõi toàn diện sức khỏe hằng ngày:

* **Theo dõi hằng ngày & Thói quen:** Nước uống (cốc mặc định tùy chỉnh + Habit Streak), giấc ngủ, cân nặng, nhật ký bữa ăn 4 bữa (Calo & Macro), Net Calories theo công thức BMR/TDEE (Mifflin-St Jeor), và xuất báo cáo 7 ngày (`JSON / CSV / Văn bản`).
* **Gym Pro & Vận động:** Thư viện **41 bài tập** kèm hướng dẫn 3 bước, **7 giáo án Gym mẫu** + tự tạo giáo án riêng, bấm giờ Cardio/HIIT Tabata, Rest Timer, tự động tính **1RM (Epley)**, phát hiện kỷ lục **PR**, biểu đồ cân bằng nhóm cơ và lịch sử tập luyện chi tiết kèm bộ lọc.
* **Trí tuệ nhân tạo lai (Hybrid AI 3.0 — On-Device + Cloud):**
  * **On-Device AI (Google ML Kit):** Quét mã vạch sản phẩm & OCR đọc nhãn dinh dưỡng trực tiếp trên thiết bị (kết hợp kho **63 món ăn Việt Nam & đặc sản Đà Nẵng** có mục Yêu thích và bộ lọc nhanh).
  * **AI Food Vision (`analyze-food` Edge Function):** Nhận diện ảnh món ăn đa món (`items[]`), tự ước lượng Calo/Đạm/Carb/Fat và từ chối rõ ảnh không phải đồ ăn (`not_food`).
  * **AI Health Coach Pro 3.0 (`health-coach` Edge Function + On-Device Analyzer):** Tư vấn cá nhân hóa theo dữ liệu thật (`HealthSnapshot`), hỗ trợ **ghi log tiếng Việt tự nhiên đa mục tiêu**, **chat kèm ảnh (Multimodal)**, **Tool Calling 1 chạm** (`+nước`, `+món ăn`, `bắt đầu buổi Gym`), so sánh món ăn và tra cứu kỹ thuật 41 bài tập ngay cả khi Offline.
* **Offline-First Sync:** Ghi dữ liệu cục bộ vào SQLite ngay lập tức khi mất mạng và tự động phát lại hàng đợi FIFO lên Supabase Cloud (bảo mật Row Level Security) khi có kết nối.
* **Chất lượng & Kiểm thử tự động:** Light/Dark Mode chuẩn Material 3, hỗ trợ màn hình nhỏ từ `320×568`, đạt **`flutter analyze` 0 lỗi** và **`flutter test` 107/107 ca kiểm thử pass** (16 tệp test) kèm GitHub Actions CI.

---

## 3. Thành viên nhóm & Phân công (Lớp 23SE5)

| STT | Họ và tên | MSSV | GitHub | Vai trò chính | Issues phụ trách |
| :-: | :--- | :---: | :--- | :--- | :-: |
| 1 | **Trịnh Hoàng Trọng** | `23IT.B235` | [@Hoangtrong-S1](https://github.com/Hoangtrong-S1) | Trưởng nhóm · Figma Prototype M1, Kiến trúc, Supabase Cloud, Offline Sync, CI/CD, AI Coach & Vision 3.0, Web & Release APK | `#1`, `#2`, `#8`, `#9`, `#10` |
| 2 | **Trần Xuân Tiến** | `23IT.B223` | [@Txtien-225](https://github.com/Txtien-225) | Module Dinh dưỡng, Calo Pro, Kho 63 món Việt/Favorites, BMR/TDEE, ML Kit Barcode/OCR & AI Vision QA | `#3`, `#6`, `#11`, `#12` |
| 3 | **Nguyễn Thành Thịnh** | `23IT262` | [@meomeohuhu](https://github.com/meomeohuhu) | Module Tập luyện Gym Pro (41 bài tập, 7 giáo án), Lịch sử chi tiết & bộ lọc, Cardio/HIIT Timer & Biểu đồ 1RM | `#4`, `#13`, `#14` |
| 4 | **Huỳnh Văn Tùng** | `23IT.B240` | [@tunghuynh2611](https://github.com/tunghuynh2611) | Branding (App Icon & Splash), Dashboard Habit Streak, Hồ sơ/Xuất báo cáo 7 ngày, QA thiết bị thật & Báo cáo/Slide/Kịch bản Demo M4 | `#5`, `#7`, `#15`, `#16` |

---

## 4. Lộ trình 4 Cột mốc (Milestones)

- [x] **M1 (10%):** Đề xuất đề tài, Yêu cầu nghiệp vụ (`docs/M1_PROPOSAL_AND_SPEC.md`) & Figma Interactive Prototype (8 màn hình Light/Dark)
- [x] **M2 (15%):** Kiến trúc Clean Architecture 3 lớp, CSDL Supabase (RLS) & Core Features (Auth, Onboarding, Dashboard, Nước/Ngủ/Cân nặng/Tập luyện Gym Pro, Biểu đồ 7 ngày)
- [x] **M3 (15%):** Tích hợp AI (Google ML Kit Barcode/OCR + Cloud AI Coach & Vision Edge Functions), Offline Sync Engine (SQLite ↔ Supabase) & 107 Automated Tests + CI
- [x] **M4 (60%):** Hoàn thiện UI/Figma, Báo cáo tổng kết PDF/Word, Dàn ý Slide, Kịch bản Video Demo, Release APK `v1.0.0` & hợp nhất `develop` → `main`

---

## 5. Kiến trúc thư mục (Clean Architecture 3 lớp)

```text
healthmate-vku/
├── lib/
│   ├── core/                    # Theme, DI (get_it), Router (go_router), Error, Local DB, Sync
│   └── features/                # Mỗi tính năng tuân thủ 3 lớp độc lập:
│       └── <feature>/
│           ├── data/            # Models, DataSources (Remote/Local), Repository Impl
│           ├── domain/          # Entities, Repository Interfaces, UseCases, Services
│           └── presentation/    # Bloc/Cubit, Pages, Widgets
├── supabase/
│   ├── migrations/              # SQL schema & Row Level Security (RLS)
│   └── functions/               # Deno Edge Functions (health-coach, analyze-food)
├── test/                        # 16 tệp Unit & Widget Tests (107 ca kiểm thử tự động)
└── docs/                        # Báo cáo M1–M4, PDF/DOCX hoàn chỉnh, Slide & Kịch bản Demo
```

---

## 6. Quy trình làm việc Git cho nhóm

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
4. **Đẩy nhánh & tạo Pull Request** vào `develop` để cả nhóm review + chạy CI trước khi merge vào `main`.

---

## 7. Hướng dẫn cài đặt, Chạy & Kiểm thử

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
