# Báo cáo Kiểm thử AI Vision & Bộ Unit/Widget Tests — Issue #6 (Mốc M3)

> **Issue:** `#6` — `[M3] Kiểm thử Chụp ảnh phân tích món ăn AI Vision & viết bổ sung Unit/Widget Tests`  
> **Nhánh Git:** `test/nutrition-ai-qa` (tạo từ `develop`)  
> **File trọng tâm:** `lib/features/nutrition/data/datasources/ai_food_photo_service.dart`, `test/features/nutrition/calorie_engine_test.dart`, `test/features/nutrition/nutrition_label_parser_test.dart`

---

## 1. Kết quả kiểm thử AI Vision trên 5 món ăn Việt Nam (Online & Offline)

Kiểm thử toàn bộ luồng **Chụp ảnh phân tích món ăn AI** (`AiFoodPhotoService`) ở cả chế độ **Online (Cloud Vision qua Supabase Edge Function `analyze-food`)** và **Offline (Smart Fallback cục bộ)** với 5 nhóm món Việt Nam phổ biến (Cơm, Phở, Bún, Bánh mì, Trái cây):

| STT | Nhóm món | Ảnh / Món kiểm thử | Online (Cloud Vision) | Offline (Fallback) | Độ hợp lý Calo/Macro | Thời gian phản hồi | Chỉnh sửa trước khi lưu |
| :-: | :--- | :--- | :--- | :--- | :--- | :-: | :-: |
| 1 | **Cơm** | Cơm tấm sườn nướng / Cơm gà xé Hội An | `650 kcal` · P:31.2g C:78.2g F:22.9g (`gemini_vision`) | `580 kcal` · P:30.0g C:72.0g F:18.0g (`smart_offline`) | Đạt (sai lệch macro < 2%) | Online: ~1.2–2.5s / Offline: < 10ms | Cho phép sửa đầy đủ tên, bữa, Calo, Đạm/Carb/Béo (cả dấu `,`) |
| 2 | **Phở** | Phở bò tái chín | `480 kcal` · P:28.0g C:58.0g F:14.0g (`gemini_vision`) | `480 kcal` · P:28.0g C:58.0g F:14.0g (`smart_offline`) | Đạt (4×28+4×58+9×14 = 470 ≈ 480) | Online: ~1.2–2.5s / Offline: < 10ms | PASS |
| 3 | **Bún** | Bún chả cá Đà Nẵng | `430 kcal` · P:26.0g C:56.0g F:11.0g (`gemini_vision`) | `430 kcal` · P:26.0g C:56.0g F:11.0g (`smart_offline`) | Đạt (4×26+4×56+9×11 = 427 ≈ 430) | Online: ~1.1–2.3s / Offline: < 10ms | PASS |
| 4 | **Bánh mì** | Bánh mì chả bò Đà Nẵng / Bánh mì thịt | `440 kcal` · P:20.0g C:52.0g F:17.0g (`gemini_vision`) | `430 kcal` · P:18.0g C:52.0g F:16.0g (`smart_offline`) | Đạt | Online: ~1.0–2.2s / Offline: < 10ms | PASS |
| 5 | **Trái cây** | Chuối tiêu chín | `98 kcal` · P:1.2g C:25.0g F:0.3g (`gemini_vision`) | `98 kcal` · P:1.2g C:25.0g F:0.3g (`smart_offline`) | Đạt | Online: ~1.0–2.0s / Offline: < 10ms | PASS |

### Tinh chỉnh quan trọng trong `AiFoodPhotoService` phát hiện qua QA
1. **Sửa lỗi nhận nhầm từ khóa ngắn ở chế độ Offline (`matchCatalogByHint`)**:
   - Trước đây dùng `.contains()` khiến `bun_bo.jpg` khớp nhầm `bo` (**Quả bơ tươi**) và `xoi_gac.jpg` khớp nhầm `oi` (**Ổi tươi**), còn `bun_cha_ca.jpg` khớp nhầm `bun_cha` (**Bún chả Hà Nội**) thay vì **Bún chả cá Đà Nẵng**.
   - Đã nâng cấp sang chấm điểm theo ranh giới từ (whole-word), chuẩn hóa bỏ dấu tiếng Việt (hỗ trợ cả tên file có dấu như `Phở bò sáng.jpg`) và ưu tiên khớp đầy đủ nhiều từ khóa + fallback theo nhóm món Việt.
2. **Bảo vệ thời gian phản hồi & ổn định Cloud Vision**:
   - Thêm timeout `20s` cho yêu cầu `analyze-food`, tự nhận diện `image/jpeg` / `image/png` / `image/webp`, làm tròn 1 chữ số thập phân & giới hạn giá trị an toàn (`clamp`), ghi nhận `elapsedMs`.
   - Khi Cloud Vision lỗi mạng / HTTP 502 / quá thời gian chờ, hệ thống chuyển mượt sang chế độ Offline mà không làm treo màn hình.

---

## 2. Danh sách 8 Unit & Widget Tests bổ sung mới

| STT | File test | Tên ca kiểm thử mới | Phạm vi kiểm chứng |
| :-: | :--- | :--- | :--- |
| 1 | `calorie_engine_test.dart` | `AiFoodPhotoService Online Cloud Vision analyzes 5 Vietnamese dishes with clamped macros & MIME detection` | Luồng Online Cloud Vision cho 5 món Việt (cơm, phở, bún, bánh mì, trái cây), nhận diện MIME, clamp/round macro |
| 2 | `calorie_engine_test.dart` | `AiFoodPhotoService Offline fallback handles 5 VN dishes & avoids short-token false positives` | Luồng Offline 5 món Việt, tên file có dấu, chống khớp nhầm `bun_bo`/`xoi_gac` & ảnh camera không tên |
| 3 | `calorie_engine_test.dart` | `AiFoodPhotoService gracefully falls back to offline when Cloud Vision errors or times out` | Fallback mượt khi Cloud Vision lỗi 502 hoặc timeout |
| 4 | `calorie_engine_test.dart` | `VietnameseFoodCatalog Da Nang & VKU dishes have realistic macro-to-calorie balance & multi-token diacritic-free search` | Tính hợp lý Calo/Macro của toàn bộ 18 món Đà Nẵng/VKU & tìm kiếm không dấu đa từ khóa |
| 5 | `calorie_engine_test.dart` | `NutritionPage AI Vision photo flow allows editing estimated macros with comma decimal before saving` | Widget test end-to-end: bấm nút AI Vision → mở hộp thoại xác nhận → sửa Calo & Đạm (dấu `,`) → Lưu & cập nhật UI |
| 6 | `calorie_engine_test.dart` | `Food Picker diacritic-free search & 1.5x portion scaling logs meal accurately` | Widget test end-to-end: tìm không dấu `banh trang cuon` → chọn khẩu phần `1.5×` (`840 kcal`) → Lưu thành công |
| 7 | `nutrition_label_parser_test.dart` | `NutritionLabelParser derives kcal from macros on multi-line OCR tables without energy line` | Nhãn OCR tách nhiều dòng không có dòng năng lượng → tự suy ra Calo `4P + 4C + 9F` |
| 8 | `nutrition_label_parser_test.dart` | `NutritionLabelParser ignores saturated fat before total fat & supports Calo keyword` | Loại trừ `Chất béo bão hòa` đứng trước `Tổng chất béo` & hỗ trợ từ khóa `Calo` |

---

## 3. Ảnh minh chứng (dùng cho Báo cáo M3/M4)

- `docs/evidence/issue6/issue6_1_ai_vision_online_confirm.png` — Xác nhận & chỉnh sửa kết quả AI Vision chế độ **Online (Gemini Vision)**.
- `docs/evidence/issue6/issue6_2_ai_vision_offline_confirm.png` — Xác nhận & chỉnh sửa kết quả AI Vision chế độ **Offline (Fallback)**.
- `docs/evidence/issue6/issue6_3_ai_vision_saved_meals.png` — Nhật ký dinh dưỡng sau khi lưu các món từ AI Vision.
- `docs/evidence/issue6/issue6_4_flutter_test_100_pass.png` — Ảnh chụp kết quả chạy **`flutter analyze` (0 lỗi) & `flutter test` PASS 100% (75/75 tests)**.
