# BÁO CÁO TỔNG KẾT ĐỒ ÁN — MỐC M4

## HealthMate VKU — Ứng dụng Quản lý Sức khỏe & Dinh dưỡng Thông minh đa nền tảng

| | |
|---|---|
| **Học phần** | Phát triển ứng dụng di động đa nền tảng |
| **Trường / Khoa** | Đại học CNTT & Truyền thông Việt – Hàn (VKU) — Khoa Khoa học Máy tính |
| **Giảng viên hướng dẫn** | *(Cập nhật)* |
| **Nhóm** | *(Cập nhật tên nhóm / lớp học phần)* |
| **Mã nguồn** | https://github.com/Hoangtrong-S1/healthmate-vku |
| **Công nghệ** | Flutter (Dart) · Clean Architecture 3 lớp · BLoC/Cubit · `get_it` · SQLite (`sqflite`) · Supabase (PostgreSQL + RLS + Edge Functions) · Google ML Kit · LLM (Gemini / Gemma / Llama) |

> Hướng dẫn xuất PDF: mở file này trong VS Code với extension *Markdown PDF* → `Export (pdf)`, hoặc `pandoc docs/M4_FINAL_REPORT.md -o M4_FINAL_REPORT.pdf`. Các sơ đồ Mermaid hiển thị trực tiếp trên GitHub; khi xuất PDF có thể chụp lại từ GitHub hoặc dùng https://mermaid.live.

---

## MỤC LỤC

1. Tổng quan bài toán & Yêu cầu chức năng
2. Kiến trúc hệ thống
3. Thiết kế Cơ sở dữ liệu
4. Offline-First Sync Queue & Tích hợp AI
5. Kết quả kiểm thử tự động & Ảnh chụp màn hình
6. Phân công công việc, Đóng góp GitHub & Cam kết liêm chính học thuật

---

## CHƯƠNG 1. TỔNG QUAN BÀI TOÁN & YÊU CẦU CHỨC NĂNG

### 1.1. Bối cảnh và bài toán

Sinh viên thường phải dùng nhiều ứng dụng rời rạc để theo dõi nước uống, giấc ngủ, cân nặng, bữa ăn và lịch tập. Phần lớn các ứng dụng này cần mạng liên tục, giao diện tiếng Anh, thiếu dữ liệu món ăn Việt Nam, và không đưa ra lời khuyên dựa trên dữ liệu thật của người dùng.

**HealthMate VKU** gom các nhu cầu đó vào một ứng dụng duy nhất, dựa trên 4 trụ cột (chi tiết tại `docs/M1_PROPOSAL_AND_SPEC.md`):

1. **Dashboard sức khỏe hợp nhất** — nước, giấc ngủ, cân nặng, calo/macro, vận động trên một màn hình; hỗ trợ Light/Dark Mode.
2. **Offline-First** — mọi thao tác ghi ngay vào SQLite trên máy, xếp hàng đồng bộ lên Supabase khi có mạng.
3. **AI thực dụng (Hybrid On-Device + Cloud)** — ML Kit quét mã vạch/OCR nhãn dinh dưỡng ngay trên máy; AI Coach và AI Vision chạy qua Supabase Edge Functions, có phương án dự phòng offline.
4. **Kiến trúc chuẩn & kiểm thử tự động** — Clean Architecture 3 lớp, Unit/Widget Test và `flutter analyze` sạch lỗi.

### 1.2. Đối tượng người dùng

- Sinh viên VKU và người trẻ muốn xây dựng thói quen sống lành mạnh.
- Người tập Gym cần theo dõi giáo án, mức tạ, kỷ lục cá nhân (PR).
- Người kiểm soát cân nặng cần theo dõi calo theo món ăn Việt Nam.

### 1.3. Yêu cầu chức năng (theo 7 luồng chính)

| # | Luồng | Chức năng chính |
|---|---|---|
| F1 | Xác thực & Onboarding | Đăng ký/Đăng nhập Supabase Auth hoặc **Chế độ Offline**; Onboarding 3 bước (tên & mục tiêu ngủ → chiều cao, cân nặng, cân nặng mục tiêu → mục tiêu đề xuất), có kiểm tra dữ liệu hợp lệ và tính BMI |
| F2 | Dashboard Hôm nay | 4 chỉ số (Nước, Ngủ, Dinh dưỡng, Vận động), thanh tiến độ, thêm nước nhanh theo **cốc mặc định**, thẻ **🔥 Chuỗi ngày duy trì thói quen (Habit Streak)**, trạng thái đồng bộ |
| F3 | Theo dõi Nước / Ngủ / Cân nặng | Ghi log nhanh, lịch sử, biểu đồ xu hướng 7 ngày (`fl_chart`) |
| F4 | Tập luyện (Gym Pro, Cardio, HIIT) | Thư viện bài tập & giáo án mẫu, ghi set/rep/tạ, Rest Timer, phát hiện PR, ước lượng 1RM (Epley), cân bằng nhóm cơ theo tuần, HIIT interval |
| F5 | Dinh dưỡng & AI | Nhật ký 4 bữa, kho món Việt, quét mã vạch (ML Kit + Open Food Facts), OCR nhãn dinh dưỡng, chụp ảnh món ăn AI Vision, BMR/TDEE (Mifflin-St Jeor), Net Calories |
| F6 | AI Coach Pro | Hỏi đáp dựa trên dữ liệu thật của người dùng, nút hỏi nhanh 1 chạm, Điểm Sức khỏe 0–100, chạy được cả khi offline |
| F7 | Hồ sơ & Cài đặt | Sửa mục tiêu nước/calo/ngủ, cốc nước mặc định, Light/Dark Mode, đồng bộ thủ công & hàng đợi, **xuất báo cáo sức khỏe 7 ngày (JSON/CSV/Văn bản)**, đăng xuất |

### 1.4. Yêu cầu phi chức năng

| Mã | Yêu cầu | Cách đáp ứng |
|---|---|---|
| NF1 | Hoạt động không cần mạng | SQLite là nguồn dữ liệu chính; Sync Queue; AI Coach & AI Vision có chế độ dự phòng offline |
| NF2 | Bảo mật dữ liệu cá nhân | Supabase Row Level Security: mỗi người chỉ đọc/ghi được dữ liệu của mình; khóa AI chỉ nằm ở server (Supabase Secrets) |
| NF3 | Dễ bảo trì, dễ kiểm thử | Clean Architecture, Dependency Injection, domain thuần Dart |
| NF4 | Giao diện thân thiện | Material 3, tiếng Việt 100%, Light/Dark Mode, kiểm thử không tràn bố cục trên màn hình 320px |
| NF5 | Đa nền tảng | Một mã nguồn Flutter: Android (chính), iOS, Windows |

---

## CHƯƠNG 2. KIẾN TRÚC HỆ THỐNG

### 2.1. Tổng quan kiến trúc

```mermaid
flowchart TB
  subgraph Device["📱 Thiết bị (Flutter App)"]
    P["Presentation<br/>Pages · Widgets · Cubit"]
    D["Domain<br/>Entities · UseCases · Repository interfaces · Services"]
    DA["Data<br/>RepositoryImpl · Local/Remote DataSources · Models"]
    SQL[("SQLite<br/>6 bảng + sync_queue")]
    ML["Google ML Kit<br/>Barcode · OCR"]
    SYNC["OfflineSyncEngine"]
    P --> D
    DA --> D
    DA --> SQL
    DA --> ML
    SYNC --> SQL
  end
  subgraph Cloud["☁️ Supabase"]
    AUTH["Auth"]
    PG[("PostgreSQL + RLS")]
    EF1["Edge Function<br/>health-coach"]
    EF2["Edge Function<br/>analyze-food"]
  end
  LLM["LLM Provider<br/>Gemini · Gemma (OpenRouter) · Llama (Groq)"]
  OFF["Open Food Facts API"]
  SYNC -- "upsert / soft delete" --> PG
  DA -- "đăng nhập" --> AUTH
  DA -- "hỏi AI Coach" --> EF1
  DA -- "ảnh món ăn" --> EF2
  EF1 --> LLM
  EF2 --> LLM
  DA -- "mã vạch" --> OFF
```

### 2.2. Clean Architecture 3 lớp

Mỗi tính năng trong `lib/features/<feature>/` gồm 3 lớp độc lập:

| Lớp | Nội dung | Ví dụ trong dự án |
|---|---|---|
| **Presentation** | UI (Pages, Widgets) và quản lý trạng thái (Cubit) | `DashboardPage`, `HabitStreakCard`, `HealthCubit`, `NutritionCubit` |
| **Domain** | Entities, Repository interfaces, UseCases, Services nghiệp vụ — **thuần Dart**, không phụ thuộc Flutter/SQLite/Supabase | `UserProfile`, `AddWaterLogUseCase`, `HabitStreakCalculator`, `HealthScoreEngine`, `CalorieCalculator` (BMR/TDEE), `OnboardingValidator` |
| **Data** | Cài đặt repository, nguồn dữ liệu Local (SQLite) / Remote (Supabase, Open Food Facts), Models | `HealthRepositoryImpl`, `HealthLocalDataSource`, `AuthRemoteDataSourceImpl`, `UserProfileModel` |

**Quy tắc phụ thuộc (Dependency Rule):** lớp ngoài phụ thuộc lớp trong; `domain` không biết gì về `data` hay `presentation`. Lớp Data cài đặt interface do Domain định nghĩa (đảo ngược phụ thuộc).

Các module: `auth`, `health_tracking`, `nutrition`, `workout`, `ai_coach`; phần dùng chung đặt trong `lib/core/` (theme, router, database, DI, sync, network, error).

### 2.3. Quản lý trạng thái: BLoC / Cubit

- Mỗi màn hình lớn có một Cubit: `AuthCubit`, `HealthCubit`, `NutritionCubit`, `AiCoachCubit`, `SyncCubit`, `ThemeCubit`, `WaterCupCubit`.
- State là đối tượng bất biến kế thừa `Equatable`, cập nhật qua `copyWith` → UI chỉ build lại khi dữ liệu thật sự đổi.
- `AuthState` dùng `sealed class` (`AuthInitial`, `AuthLoading`, `AuthUnauthenticated`, `AuthNeedsOnboarding`, `AuthAuthenticated`); `go_router` lắng nghe stream của `AuthCubit` để tự chuyển Đăng nhập → Onboarding → Dashboard.
- Lỗi được trả về dạng `Either<Failure, T>` (thư viện `dartz`) thay vì ném exception, giúp UI xử lý lỗi tường minh.

### 2.4. Dependency Injection: `get_it`

`lib/core/di/service_locator.dart` đăng ký toàn bộ phụ thuộc theo thứ tự: hạ tầng (SharedPreferences, AppDatabase, ConnectivityService) → Sync Engine → từng feature (DataSource → Repository → UseCase → Cubit).

- `registerLazySingleton` cho repository/datasource (tạo một lần khi cần).
- `registerFactory` cho Cubit (mỗi lần tạo mới).
- Hàm `initDependencies(...)` nhận tham số override (database in-memory, kết nối giả lập) → dễ thay thế khi kiểm thử.

---

## CHƯƠNG 3. THIẾT KẾ CƠ SỞ DỮ LIỆU

### 3.1. Chiến lược 2 tầng

| | SQLite (trên máy) | Supabase PostgreSQL (cloud) |
|---|---|---|
| Vai trò | **Nguồn dữ liệu chính** — mọi đọc/ghi của UI | Bản sao lưu & đồng bộ đa thiết bị |
| Bảng | 6 bảng nghiệp vụ + `sync_queue` | 6 bảng nghiệp vụ (`supabase/migrations/001_init_healthmate_schema.sql`) |
| Khóa chính | UUID tạo trên máy (`uuid`) → không trùng khi đồng bộ | UUID, `gen_random_uuid()` mặc định |
| Xóa | Xóa mềm `is_deleted = 1` | Xóa mềm `is_deleted = true` |
| Cờ đồng bộ | `is_synced` | — |
| Bảo mật | Dữ liệu nằm trong sandbox của ứng dụng | Row Level Security |

### 3.2. Sơ đồ ERD (6 bảng)

```mermaid
erDiagram
  USER_PROFILES ||--o{ WATER_LOGS : "ghi"
  USER_PROFILES ||--o{ SLEEP_LOGS : "ghi"
  USER_PROFILES ||--o{ WEIGHT_LOGS : "ghi"
  USER_PROFILES ||--o{ WORKOUT_LOGS : "ghi"
  USER_PROFILES ||--o{ MEAL_LOGS : "ghi"

  USER_PROFILES {
    uuid id PK "= auth.users.id"
    text email
    text full_name
    numeric height_cm "80–250"
    numeric weight_kg "20–300"
    numeric target_weight_kg
    int daily_water_goal_ml "500–8000"
    int daily_calorie_goal "800–6000"
    numeric daily_sleep_goal_hours "3–14"
    bool onboarding_completed
    timestamptz updated_at
  }
  WATER_LOGS {
    uuid id PK
    uuid user_id FK
    int amount_ml "1–5000"
    timestamptz logged_at
    bool is_deleted
  }
  SLEEP_LOGS {
    uuid id PK
    uuid user_id FK
    numeric duration_hours
    int quality "1–5"
    timestamptz bedtime
    timestamptz wake_time
    bool is_deleted
  }
  WEIGHT_LOGS {
    uuid id PK
    uuid user_id FK
    numeric weight_kg
    text note
    bool is_deleted
  }
  WORKOUT_LOGS {
    uuid id PK
    uuid user_id FK
    text activity_type
    int duration_seconds
    int calories_burned
    text note "JSON chi tiết set/rep/tạ"
    bool is_deleted
  }
  MEAL_LOGS {
    uuid id PK
    uuid user_id FK
    text name
    text meal_type "breakfast|lunch|dinner|snack"
    int calories
    numeric protein_g
    numeric carbs_g
    numeric fat_g
    text source "manual|barcode|ocr|ai"
    text barcode
    bool is_deleted
  }
```

Ghi chú thiết kế:

- Mọi bảng log có chỉ mục `(user_id, logged_at DESC)` để truy vấn nhanh "hôm nay" và "7 ngày gần nhất".
- Ràng buộc `CHECK` ngay ở CSDL chặn dữ liệu vô lý (ví dụ `amount_ml ≤ 5000`), tương ứng với kiểm tra ở tầng Domain/UI.
- Trigger `handle_updated_at()` tự cập nhật `updated_at` khi sửa.
- `workout_logs.note` lưu JSON chi tiết buổi Gym (bài tập, set, rep, tạ) → không cần thêm bảng mà vẫn phân tích được PR, 1RM, volume.

### 3.3. Row Level Security (RLS)

Mỗi bảng đều bật RLS, thu hồi quyền của vai trò `anon` và chỉ cấp cho `authenticated`:

```sql
ALTER TABLE public.water_logs ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.water_logs FROM anon;

CREATE POLICY water_logs_own ON public.water_logs
  FOR ALL TO authenticated
  USING (auth.uid() = user_id)
  WITH CHECK (auth.uid() = user_id);
```

→ Kể cả khi biết `anon key` (được nhúng trong app), người dùng **không thể** đọc hay ghi dữ liệu của người khác. Bảng `user_profiles` dùng `auth.uid() = id` cho SELECT/INSERT/UPDATE.

---

## CHƯƠNG 4. OFFLINE-FIRST SYNC QUEUE & TÍCH HỢP AI

### 4.1. Cơ chế Offline-First Sync Queue

```mermaid
sequenceDiagram
  participant U as Người dùng
  participant R as Repository (Data)
  participant L as SQLite
  participant Q as sync_queue
  participant E as OfflineSyncEngine
  participant S as Supabase

  U->>R: Thêm 250 ml nước
  R->>L: INSERT water_logs (is_synced = 0)
  R->>Q: INSERT {table, record_id, operation, payload_json}
  R-->>U: UI cập nhật ngay (không chờ mạng)
  Note over E: Khi có mạng (connectivity_plus)<br/>hoặc bấm "Đồng bộ" ở Hồ sơ
  E->>Q: Lấy tối đa 100 mục theo thứ tự
  loop Mỗi mục
    E->>S: upsert / soft delete
    alt Thành công
      E->>L: UPDATE is_synced = 1
      E->>Q: DELETE mục khỏi hàng đợi
    else Lỗi
      E->>Q: retry_count + 1, lưu last_error
    end
  end
```

Các điểm chính (`lib/core/sync/offline_sync_engine.dart`):

1. **Ghi cục bộ trước:** repository ghi SQLite và thêm một dòng vào `sync_queue` trong cùng thao tác → người dùng không bao giờ phải chờ mạng.
2. **Kích hoạt tự động:** `startListening()` lắng nghe `ConnectivityService.onStatusChanged`; khi có mạng lại → `syncNow()`.
3. **Không mất dữ liệu:** mục lỗi được giữ lại trong hàng đợi, tăng `retry_count` và lưu `last_error` để thử lại lần sau.
4. **Chống chạy trùng:** cờ `_syncing` ngăn 2 lần đồng bộ song song.
5. **Idempotent:** dùng `upsert` theo UUID tạo trên máy → gửi lại nhiều lần vẫn không tạo bản ghi trùng.
6. **Minh bạch:** `SyncCubit` + `SyncStatusCard` hiển thị số bản ghi chờ, kết quả lần đồng bộ gần nhất; Dashboard có chip "Đã đồng bộ / X chờ đồng bộ".

### 4.2. Tích hợp AI (Hybrid On-Device + Cloud)

| Thành phần | Chạy ở đâu | Công nghệ | Vai trò |
|---|---|---|---|
| Quét mã vạch | Trên máy | Google ML Kit Barcode + Open Food Facts API | Tra calo/macro sản phẩm đóng gói |
| OCR nhãn dinh dưỡng | Trên máy | Google ML Kit Text Recognition + `NutritionLabelParser` | Bóc tách kcal/protein/carbs/fat từ ảnh nhãn |
| **AI Vision** — chụp ảnh món ăn | Cloud, dự phòng trên máy | Edge Function `analyze-food` (Gemini 2.5 Flash / Gemma / Llama 4 Scout); offline: OCR + so khớp kho món Việt | Nhận diện món và ước lượng calo từ ảnh |
| **AI Coach Pro** | Cloud, dự phòng trên máy | Edge Function `health-coach` (4 vai trò: Tổng quát, PT Gym, Dinh dưỡng, Phục hồi); offline: `HealthCoachAnalyzer` | Tư vấn dựa trên dữ liệu thật của người dùng |
| Điểm Sức khỏe 0–100 | Trên máy | `HealthScoreEngine` | Chấm điểm và cảnh báo chủ động từ dữ liệu SQLite |

**Thiết kế an toàn cho AI Coach:**

- Khóa API chỉ lưu trong Supabase Secrets; app gọi Edge Function bằng JWT của người dùng → **không lộ khóa trong APK**.
- Edge Function tự chọn nhà cung cấp theo tiền tố khóa (`AIza…` Google AI Studio, `AQ.…` Vertex AI Express, `sk-or-…` OpenRouter, `gsk_…` Groq) và có mô hình dự phòng.
- System prompt bắt buộc: chỉ trả lời chủ đề sức khỏe, **dựa trên số liệu thật** trong `healthSnapshot`, không chẩn đoán/kê đơn, tiếng Việt ngắn gọn, kết thúc bằng một hành động cụ thể.
- Mất mạng hoặc lỗi server → tự động chuyển sang bộ phân tích trên máy, người dùng vẫn nhận được câu trả lời (gắn nhãn "HealthMate Expert AI (Offline)").

---

## CHƯƠNG 5. KẾT QUẢ KIỂM THỬ TỰ ĐỘNG & ẢNH CHỤP MÀN HÌNH

### 5.1. Môi trường

- Flutter 3.47 (stable), Dart 3; chạy `flutter analyze` và `flutter test` trên Windows 11.
- Test dùng SQLite **in-memory** qua `sqflite_common_ffi` → kiểm thử với CSDL thật, không cần thiết bị.
- CI: GitHub Actions chạy `flutter analyze` + `flutter test` trên mỗi Pull Request (cấu hình mẫu `docs/github_actions_ci.yml`, Issue #9).

### 5.2. Kết quả

| Chỉ số | Kết quả |
|---|---|
| `flutter analyze` | **0 lỗi / 0 cảnh báo** |
| `flutter test` | **63 / 63 test đạt** *(31 test nền tảng + 32 test bổ sung ở Issue #15, #16, #5 — cập nhật lại con số cuối cùng sau khi merge toàn bộ Issue vào `develop`)* |

### 5.3. Danh mục bộ test

| Nhóm | File | Nội dung kiểm thử |
|---|---|---|
| Core | `test/widget_test.dart`, `test/core/sync/offline_sync_engine_test.dart` | Ngày DST-safe; ghi khi offline nằm trong hàng đợi và phát lại đúng thứ tự (FIFO) khi online; đồng bộ lỗi giữ lại mục & tăng `retry_count` |
| Auth | `test/features/auth/auth_usecases_test.dart` | BMI, mục tiêu đề xuất; validate đăng nhập; luồng Offline Guest lưu SQLite; `OnboardingValidator` (tên, chiều cao, cân nặng, mục tiêu BMI ≥ 18.5) |
| Auth (UI) | `test/features/auth/login_onboarding_widget_test.dart` | Validate form Đăng nhập/Đăng ký; **trọn luồng người dùng mới**: Offline → Onboarding 3 bước (chặn dữ liệu sai) → Dashboard qua `go_router`; "Bỏ qua" tự sửa mục tiêu không an toàn |
| Health tracking | `test/features/health_tracking/*.dart` | Repository; **Habit Streak** (đếm chuỗi, giữ chuỗi khi hôm nay chưa xong); `WaterCupCubit`; **xuất báo cáo** JSON/CSV/Text và sao chép clipboard |
| Dashboard (UI) | `test/features/dashboard/dashboard_widget_test.dart` | Nút +250 ml cập nhật trực tiếp; thẻ 🔥 Chuỗi ngày từ dữ liệu SQLite; đổi cốc 350 ml ở Hồ sơ → Dashboard đổi theo; AI Coach trả lời nút hỏi nhanh |
| Dinh dưỡng | `test/features/nutrition/*.dart` | BMR/TDEE (Mifflin-St Jeor) & macro; tìm món Việt không dấu & quy đổi khẩu phần; xu hướng calo 7 ngày; AI Vision dự phòng offline; parser nhãn dinh dưỡng tiếng Anh/Việt; giao diện Net Calories & Food Picker |
| Tập luyện | `test/features/workout/workout_domain_and_ui_test.dart` | Thống kê tuần & chuỗi ngày tập; 1RM (Epley), huy hiệu PR, số set theo nhóm cơ; 30+ bài tập & 6 giáo án mẫu; chuyển tab Gym/Cardio/Analytics |
| AI Coach | `test/features/ai_coach/ai_coach_engine_test.dart` | Điểm Sức khỏe 0–100 & độ sẵn sàng; gợi ý giáo án Gym và món Việt theo calo còn lại kèm nút hành động; rào chắn an toàn y tế; bù nước sau tập; ghi nhớ chế độ chuyên gia & lịch sử hội thoại; trả lời offline dựa trên dữ liệu thật |
| QA giao diện | `test/features/qa/app_qa_test.dart` | 5 tab trên màn hình **320×568 & 360×640**, **Light & Dark**, không tràn bố cục; chức năng Hồ sơ (giới hạn mục tiêu, lưu theme, đăng xuất/đăng nhập lại) |

Ảnh chụp kết quả cần chèn:

- [ ] *Hình 5.1* — Terminal `flutter analyze` → `No issues found!`
- [ ] *Hình 5.2* — Terminal `flutter test` → `All tests passed!`
- [ ] *Hình 5.3* — Tab **Actions** trên GitHub: CI xanh trên Pull Request

### 5.4. Ảnh chụp màn hình ứng dụng thật

Chụp trên điện thoại Android thật (bản release), lưu vào `docs/assets/screenshots/` rồi chèn vào bảng:

| Hình | Màn hình | File |
|---|---|---|
| 5.4 | App Icon & Splash Screen | `docs/assets/screenshots/01_icon_splash.png` |
| 5.5 | Đăng nhập | `02_login.png` |
| 5.6 | Onboarding 3 bước | `03_onboarding.png` |
| 5.7 | Dashboard (🔥 Chuỗi ngày, Light) | `04_dashboard_light.png` |
| 5.8 | Dashboard (Dark Mode) | `05_dashboard_dark.png` |
| 5.9 | Dinh dưỡng — chụp ảnh AI & Calo Pro | `06_nutrition_ai.png` |
| 5.10 | Gym Pro — Rest Timer & PR | `07_gym_pro.png` |
| 5.11 | AI Coach Pro | `08_ai_coach.png` |
| 5.12 | Hồ sơ — Xuất báo cáo 7 ngày | `09_profile_export.png` |
| 5.13 | Đồng bộ Offline (hàng đợi) | `10_offline_sync.png` |

Logo ứng dụng (512 px) có sẵn tại `docs/assets/app_icon_512.png` (khi nhánh Issue #5 được merge).

---

## CHƯƠNG 6. PHÂN CÔNG CÔNG VIỆC, ĐÓNG GÓP GITHUB & CAM KẾT LIÊM CHÍNH HỌC THUẬT

### 6.1. Phân công

| STT | Thành viên (MSSV) | GitHub | Vai trò | Issues |
|:-:|---|---|---|:-:|
| 1 | *(Cập nhật)* | @Hoangtrong-S1 | Trưởng nhóm — Figma Prototype, Kiến trúc, Supabase Cloud (RLS, Edge Functions), Offline Sync, CI/CD, AI Coach Pro, Release APK | #1, #2, #8, #9, #10 |
| 2 | *(Cập nhật)* | @Txtien-225 | Dinh dưỡng — Calo Pro, kho món Việt & Favorites, BMR/TDEE, ML Kit & AI Vision QA | #3, #6, #11, #12 |
| 3 | *(Cập nhật)* | @meomeohuhu | Tập luyện — Gym Pro, lịch sử chi tiết, Cardio/HIIT, biểu đồ 1RM | #4, #13, #14 |
| 4 | *(Cập nhật)* | @tunghuynh2611 | Branding (App Icon, Splash), Dashboard Habit Streak, Hồ sơ & Xuất báo cáo, Onboarding test, QA thiết bị thật, Báo cáo/Slide/Kịch bản M4 | #5, #7, #15, #16 |

### 6.2. Quy trình làm việc trên GitHub

- Nhánh `main` (bản phát hành) ← `develop` (tích hợp) ← nhánh tính năng `feat/…`, `docs/…` tạo từ `develop`.
- Mỗi Issue có nhãn mốc (`M1-design`, `M2-core`, `M3-ai-sync`, `M4-delivery`) và nhãn loại (`ui-ux`, `testing`).
- Commit theo **Conventional Commits** (`feat:`, `fix:`, `test:`, `docs:`); Pull Request ghi `Closes #<số issue>` để tự đóng Issue khi merge.
- PR phải qua CI (`flutter analyze` + `flutter test`) và được thành viên khác review trước khi merge.

### 6.3. Thống kê đóng góp

Lấy số liệu thật trước khi nộp (chạy trên nhánh `develop` sau khi merge đủ):

```bash
git shortlog -sne develop          # số commit theo thành viên
git log --author="<tên>" --oneline --since=2026-09-01 | wc -l
```

Chụp thêm trang **Insights → Contributors** của repository và chèn vào đây (*Hình 6.1*).

| Thành viên | Số commit | Số PR đã merge | Issue đã đóng |
|---|---|---|---|
| @Hoangtrong-S1 | | | |
| @Txtien-225 | | | |
| @meomeohuhu | | | |
| @tunghuynh2611 | | | |

### 6.4. Cam kết liêm chính học thuật

Nhóm cam kết:

1. Mã nguồn và tài liệu là sản phẩm của nhóm, thực hiện trong khuôn khổ học phần. Lịch sử commit trên GitHub phản ánh đúng phần việc của từng thành viên.
2. Thư viện mã nguồn mở (Flutter, `flutter_bloc`, `get_it`, `sqflite`, `supabase_flutter`, `fl_chart`, Google ML Kit…) và dịch vụ bên thứ ba (Supabase, Open Food Facts, các API mô hình ngôn ngữ) được sử dụng đúng giấy phép và ghi nhận trong `pubspec.yaml` / tài liệu này.
3. Công cụ hỗ trợ AI (nếu có dùng khi lập trình hoặc soạn tài liệu) chỉ đóng vai trò trợ giúp; mọi nội dung đã được thành viên phụ trách đọc, kiểm tra, chạy thử và chịu trách nhiệm. *(Nhóm điền cụ thể công cụ và phạm vi đã dùng.)*
4. Dữ liệu trong ảnh chụp và video demo là dữ liệu thử nghiệm, không chứa thông tin cá nhân của người khác.
5. Ứng dụng chỉ mang tính tham khảo sức khỏe, **không thay thế chẩn đoán hay chỉ định của bác sĩ**.

| Thành viên | Ký xác nhận |
|---|---|
| *(Họ tên — MSSV)* | |
| *(Họ tên — MSSV)* | |
| *(Họ tên — MSSV)* | |
| *(Họ tên — MSSV)* | |

---

## PHỤ LỤC

- A. Hướng dẫn cài đặt & chạy: xem `README.md` mục 6.
- B. Kịch bản Video Demo: `docs/M4_DEMO_VIDEO_SCRIPT.md`.
- C. Dàn ý Slide bảo vệ: `docs/M4_DEFENSE_SLIDES.md`.
- D. Checklist QA thiết bị Android: `docs/QA_CHECKLIST_ANDROID.md` (nhánh Issue #5).
