# Báo cáo Triển khai & Kiểm thử Issue #3 — Dinh dưỡng & Calo Pro (Đà Nẵng / VKU & ML Kit Barcode/OCR)

> **Issue:** `#3` — `[M2/M3] Mở rộng kho món ăn Việt Nam (đặc sản miền Trung/Đà Nẵng) & kiểm thử ML Kit Barcode/OCR`  
> **Nhánh Git đề xuất:** `feat/nutrition-danang-catalog` (tạo từ `develop`)

---

## 1. Mở rộng Kho món ăn Việt Nam (+18 món Đà Nẵng & sinh viên VKU)

Tổng số món ăn trong `VietnameseFoodCatalog` đã tăng từ **45 món** lên **63 món**, bổ sung danh mục lọc nhanh **`Đặc sản Đà Nẵng`** ngay trên thanh chọn món và nâng cấp tìm kiếm đa từ khóa không dấu (ví dụ: tìm `com ga hoi an`, `banh trang thit heo`, `mi quang da nang`, `trung vit lon`).

| STT | ID | Tên món ăn | Danh mục | Khẩu phần | Calo (kcal) | Đạm (g) | Carb (g) | Béo (g) |
| :-: | :--- | :--- | :--- | :--- | :-: | :-: | :-: | :-: |
| 1 | `mi_quang_ech` | Mì Quảng ếch | Đặc sản Đà Nẵng | 1 tô (480g) | 520 | 30.0 | 58.0 | 18.0 |
| 2 | `mi_quang_tom_thit` | Mì Quảng tôm thịt trứng cút | Đặc sản Đà Nẵng | 1 tô (460g) | 540 | 29.0 | 60.0 | 20.0 |
| 3 | `banh_trang_cuon_thit_heo` | Bánh tráng cuốn thịt heo hai đầu da | Đặc sản Đà Nẵng | 1 phần (360g) | 560 | 28.0 | 52.0 | 26.0 |
| 4 | `bun_cha_ca_da_nang` | Bún chả cá Đà Nẵng | Đặc sản Đà Nẵng | 1 tô (500g) | 430 | 26.0 | 56.0 | 11.0 |
| 5 | `bun_mam_nem` | Bún mắm nêm thịt quay / tai heo | Đặc sản Đà Nẵng | 1 tô (420g) | 510 | 24.0 | 60.0 | 19.0 |
| 6 | `cao_lau_hoi_an` | Cao lầu Hội An | Đặc sản Đà Nẵng | 1 tô (430g) | 490 | 23.0 | 62.0 | 16.0 |
| 7 | `banh_xeo_nem_lui` | Bánh xèo & nem lụi miền Trung | Đặc sản Đà Nẵng | 1 phần (320g) | 610 | 22.0 | 56.0 | 33.0 |
| 8 | `banh_beo_nam_loc` | Bánh bèo, bánh nậm, bánh lọc | Đặc sản Đà Nẵng | 1 đĩa thập cẩm (260g) | 340 | 11.0 | 54.0 | 9.0 |
| 9 | `com_ga_quay_da_nang` | Cơm gà quay da giòn Đà Nẵng | Đặc sản Đà Nẵng | 1 đĩa (430g) | 670 | 33.0 | 74.0 | 27.0 |
| 10 | `banh_canh_ruong` | Bánh canh ruộng cá nướng | Đặc sản Đà Nẵng | 1 tô (450g) | 410 | 20.0 | 60.0 | 10.0 |
| 11 | `banh_dap_hen_xao` | Bánh đập hến xào | Đặc sản Đà Nẵng | 1 phần (250g) | 360 | 16.0 | 48.0 | 11.5 |
| 12 | `ram_cuon_cai` | Ram cuốn cải Đà Nẵng | Đặc sản Đà Nẵng | 1 phần (240g) | 390 | 13.0 | 42.0 | 19.0 |
| 13 | `com_binh_dan_vku` | Cơm bình dân sinh viên VKU (thịt kho & rau) | Cơm & Bún/Phở | 1 phần (440g) | 620 | 28.0 | 82.0 | 20.0 |
| 14 | `trung_vit_lon` | Trứng vịt lộn ăn kèm rau răm | Đạm & Thịt/Trứng | 1 quả (70g) | 182 | 13.6 | 4.0 | 12.4 |
| 15 | `banh_mi_cha_bo_da_nang` | Bánh mì chả bò Đà Nẵng | Bánh mì & Sáng | 1 ổ (185g) | 440 | 20.0 | 52.0 | 17.0 |
| 16 | `sua_dau_nanh_nong` | Sữa đậu nành nóng (ly sinh viên) | Đồ uống & Sữa | 1 ly 300ml | 140 | 8.5 | 15.0 | 5.0 |
| 17 | `kem_bo_da_nang` | Kem bơ Đà Nẵng (Chợ Bắc Mỹ An) | Ăn vặt | 1 ly (220g) | 330 | 5.0 | 38.0 | 17.5 |
| 18 | `che_thai_sau_rieng` | Chè Thái sầu riêng Liên Đà Nẵng | Ăn vặt | 1 ly (280g) | 380 | 5.5 | 58.0 | 14.0 |

*(Ngoài ra trong kho đã có sẵn `mi_quang` — Mì Quảng gà trứng, `com_ga_xe` — Cơm gà xé Hội An, `sua_dau_nanh` — Sữa đậu nành ít đường.)*

---

## 2. Kết quả kiểm thử tra cứu Mã vạch (Barcode) trên 5 sản phẩm Việt Nam

Kiểm thử trực tiếp lớp `OpenFoodFactsDataSource.fetchByBarcode()` với API Open Food Facts v2 trên 5 sản phẩm đóng gói Việt Nam (đầu mã `893`):

| STT | Mã vạch (EAN-13) | Loại sản phẩm | Tên trả về từ API | Calo / 100g(ml) | Đạm (g) | Carb (g) | Béo (g) | Kết quả |
| :-: | :--- | :--- | :--- | :-: | :-: | :-: | :-: | :-: |
| 1 | `8935217400058` | Sữa tươi | Sữa TH true milk không đường 180ml | 60 kcal | 3.0 | 4.6 | 3.3 | PASS |
| 2 | `8934563138165` | Mì gói | Hao Hao Mi Tom Chua Cay (hot Sour Shrimp Flavor Noodle) | 455 kcal | 10.4 | 63.6 | 18.2 | PASS |
| 3 | `8936036026375` | Bánh ngọt / quy | Custas Tiramisu (Orion) | 469 kcal | 4.3 | 51.2 | 25.6 | PASS |
| 4 | `8934804025766` | Sữa lúa mạch | Milo (Nestlé) | 61 kcal | 1.4 | 9.4 | 1.9 | PASS |
| 5 | `8934588183133` | Nước điện giải | Revive Chanh Muối | 22 kcal | 0.0 | 5.5 | 0.0 | PASS |

### Tinh chỉnh `OpenFoodFactsDataSource` sau khi kiểm thử thực tế
- Ưu tiên lấy `product_name_vi` (ví dụ: `8934588183133` có `product_name` rỗng nhưng `product_name_vi` là `"Revive Chanh Muối"`, và `8935217400058` có tên tiếng Việt rõ ràng).
- Decode response bằng `utf8.decode(res.bodyBytes)` để tránh lỗi font tiếng Việt.
- Hỗ trợ quy đổi dự phòng từ `energy_100g` / `energy-kj_100g` (kJ → kcal) nếu thiếu `energy-kcal_100g`.
- Làm tròn chuẩn 1 chữ số thập phân cho Đạm/Carb/Béo.

---

## 3. Tinh chỉnh `NutritionLabelParser` cho nhãn tiếng Việt (ML Kit OCR)

Các định dạng nhãn thực tế tại Việt Nam trước đây chưa nhận diện chuẩn đã được xử lý và kiểm thử tự động:

1. **Nhãn song ngữ Việt/Anh & số thập phân dấu phẩy**: `Năng lượng / Energy (kcal/100ml): 73,2 kcal` — sửa lỗi regex bắt nhầm `100` (từ `/100ml`) hoặc bắt nhầm phần thập phân `2` thay vì `73.2`.
2. **Thuật ngữ chuẩn Thông tư 29/2023/TT-BYT & bao bì VN**: hỗ trợ đầy đủ `Hydrat cacbon`, `Carbohydrat`, `Cacbonhydrat`, `Chất bột đường`, `Đường bột`, `Tổng chất béo`, `Chất béo tổng`.
3. **Tránh nhầm lẫn chất béo bão hòa & câu quảng cáo**: loại trừ `Chất béo bão hòa / Saturated Fat / Trans Fat` khi lấy chất béo tổng; loại trừ cụm `Đảm bảo 100%` khỏi từ khóa `đạm / dam`.
4. **Hỗ trợ đơn vị kJ và văn bản OCR mất dấu**: tự quy đổi `kJ → kcal` (`kJ / 4.184`) khi nhãn chỉ ghi kJ và chuẩn hóa bỏ dấu để đọc chuẩn đầu ra Latin OCR của Google ML Kit.

---

## 4. Ảnh minh chứng giao diện & luồng hoạt động

Các ảnh minh chứng được render trực tiếp từ Widget thật của ứng dụng trong `docs/evidence/issue3/`:

- `docs/evidence/issue3/issue3_1_nutrition_danang.png` — Trang **Dinh dưỡng & Calo Pro** với các món đặc sản Đà Nẵng đã log (Mì Quảng ếch, Bánh tráng cuốn thịt heo, Trứng vịt lộn).
- `docs/evidence/issue3/issue3_2_catalog_danang.png` — **Kho món ăn Việt Nam** lọc theo danh mục **Đặc sản Đà Nẵng**.
- `docs/evidence/issue3/issue3_3_portion_scaler.png` — Điều chỉnh khẩu phần **1.5× Bún chả cá Đà Nẵng** (645 kcal).
- `docs/evidence/issue3/issue3_4_barcode_confirm.png` — Hộp thoại **Xác nhận sản phẩm mã vạch** (`8935217400058` — Sữa TH true milk không đường 180ml).
- `docs/evidence/issue3/issue3_5_ocr_confirm.png` — Hộp thoại **Xác nhận kết quả quét nhãn OCR** (nhãn song ngữ Vinamilk 73 kcal).

---

## 5. Kết quả kiểm định tự động

- `flutter test`: **35/35 tests passed (100%)** (bao gồm 4 bộ test mới cho đặc sản Đà Nẵng, nhãn OCR tiếng Việt và Open Food Facts).
- `flutter analyze`: **0 lỗi, 0 cảnh báo**.
