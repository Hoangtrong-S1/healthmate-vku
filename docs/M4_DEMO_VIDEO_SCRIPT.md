# Kịch bản Video Demo M4 — HealthMate VKU (3–5 phút)

**Thời lượng mục tiêu:** 4:30 · **Tỉ lệ:** 16:9, 1080p · **Định dạng nộp:** MP4 (H.264) + link YouTube *Không công khai*.

Luồng bắt buộc (Issue #7): **Đăng nhập → Dashboard → Chụp ảnh AI & Calo Pro → Gym Pro (Rest Timer + PR) → AI Coach Pro (nút 1 chạm) → Tắt Wi-Fi test Offline Sync.**

---

## 1. Chuẩn bị trước khi quay

**Thiết bị & phần mềm**
- [ ] Điện thoại Android thật, cài **bản release** (`flutter build apk --release --dart-define-from-file=.env`), đã cấu hình Supabase + khóa AI.
- [ ] Quay màn hình: `scrcpy --record demo.mp4` (khuyên dùng, nét và có thể ghép khung điện thoại) hoặc trình ghi màn hình có sẵn trên Android.
- [ ] Bật *Không làm phiền*, pin > 50%, ẩn thông báo, giờ hệ thống hợp lý (sáng/trưa).
- [ ] Ngôn ngữ máy: Tiếng Việt; cỡ chữ mặc định.

**Dữ liệu mẫu** (để màn hình không trống)
- [ ] Tài khoản demo: `demo.healthmate@vku.udn.vn` *(nhóm tạo trước, không dùng tài khoản cá nhân)*.
- [ ] Đã có log nước 3–4 ngày trước đủ mục tiêu → thẻ **🔥 Chuỗi 3 ngày** hiện sẵn.
- [ ] Đã có 2–3 buổi Gym trước đó với bài *Đẩy ngực tạ đòn (Barbell Bench Press)* → hôm nay nâng tạ cao hơn sẽ hiện **PR**.
- [ ] Chuẩn bị 1 đĩa thức ăn thật (cơm tấm / bánh mì / phở) có ánh sáng tốt để chụp.
- [ ] Hồ sơ Light Mode lúc bắt đầu.

**Âm thanh**
- [ ] Thu lời dẫn riêng bằng micro (phòng yên tĩnh), ghép sau; nhạc nền không lời, âm lượng ≤ 15%.

---

## 2. Kịch bản chi tiết

| # | Thời gian | Cảnh / Thao tác trên màn hình | Lời dẫn (voice-over) | Chữ trên màn hình |
|---|---|---|---|---|
| 0 | 0:00–0:15 | Logo HealthMate VKU trên nền teal → chạm icon app trên màn hình chính → **Splash** | "Xin chào thầy cô và các bạn. Đây là HealthMate VKU — trợ lý sức khỏe cho sinh viên, xây dựng bằng Flutter, hoạt động cả khi không có mạng." | *HealthMate VKU — Flutter · Supabase · AI* |
| 1 | 0:15–0:40 | **Đăng nhập**: nhập email/mật khẩu demo → *Đăng nhập*. (Clip phụ chèn nhanh: bản người dùng mới đi qua **Onboarding 3 bước**, nhập cân nặng mục tiêu quá thấp → báo lỗi BMI → sửa → *Bắt đầu ngay*) | "Người dùng đăng nhập bằng Supabase Auth hoặc dùng chế độ Offline. Lần đầu sử dụng, app hỏi 3 bước để cá nhân hóa mục tiêu, và không cho đặt mục tiêu cân nặng thiếu cân." | *Supabase Auth · Onboarding 3 bước có kiểm tra dữ liệu* |
| 2 | 0:40–1:10 | **Dashboard**: lia qua thẻ **🔥 Chuỗi 3 ngày**, thẻ nước → bấm **+250 ml** → thanh tiến độ tăng; chạm thẻ Giấc ngủ → ghi 7.5h; kéo xuống biểu đồ 7 ngày | "Dashboard gom nước, giấc ngủ, dinh dưỡng và vận động trên một màn hình. Thẻ chuỗi ngày khuyến khích duy trì thói quen; mỗi lần ghi đều lưu ngay vào SQLite trên máy." | *Offline-First: lưu SQLite trước* |
| 3 | 1:10–1:50 | Tab **Ăn uống** → *Chụp ảnh phân tích món ăn AI* → chụp đĩa cơm thật → AI trả về tên món + calo/macro → *Thêm vào bữa trưa* → thẻ **Net Calories** cập nhật (mục tiêu − đã nạp + tập luyện) | "Chụp một tấm ảnh, AI Vision nhận diện món ăn Việt và ước lượng calo, protein, carb, fat. Calo Pro tính ngân sách năng lượng còn lại dựa trên BMR và TDEE theo công thức Mifflin-St Jeor." | *AI Vision (Edge Function) · BMR/TDEE Mifflin-St Jeor* |
| 4 | 1:50–2:40 | Tab **Tập luyện** → chọn giáo án *Push Day — Ngực · Vai · Tay sau* → ghi set *Đẩy ngực tạ đòn (Barbell Bench Press)* (tạ cao hơn lần trước) → hoàn thành set → **Rest Timer** đếm ngược → kết thúc buổi → thông báo **🏆 Kỷ lục cá nhân mới (PR)!** + 1RM ước tính; mở nhanh biểu đồ tiến bộ 1RM | "Gym Pro có thư viện hơn 30 bài tập và 6 giáo án mẫu. Sau mỗi set, Rest Timer tự đếm ngược. Khi nâng nặng hơn kỷ lục cũ, app tự phát hiện PR và ước tính 1RM bằng công thức Epley." | *Rest Timer · PR · 1RM (Epley)* |
| 5 | 2:40–3:20 | Tab **AI Coach** → banner **Điểm Sức khỏe** → bấm nút hỏi nhanh *"Chấm điểm sức khỏe hôm nay"* → câu trả lời có nút hành động **"+250 ml nước ngay"** → bấm nút | "AI Coach Pro phân tích dữ liệu thật của chính người dùng — không bịa số liệu, không chẩn đoán bệnh. Chỉ một chạm là có lời khuyên kèm hành động thực hiện ngay." | *AI Coach Pro · dựa trên dữ liệu thật* |
| 6 | 3:20–4:05 | Kéo thanh thông báo → **tắt Wi-Fi & dữ liệu di động** → thêm 250 ml nước + 1 món ăn → chip Dashboard hiện **"2 chờ đồng bộ"** → hỏi AI Coach vẫn trả lời (*HealthMate Expert AI (Offline)*) → **bật Wi-Fi** → chip chuyển **"Đã đồng bộ"** → (tùy chọn) mở Supabase Table Editor thấy bản ghi mới | "Giờ chúng em tắt toàn bộ mạng. App vẫn ghi dữ liệu bình thường, các bản ghi được xếp vào hàng đợi đồng bộ. Ngay khi có mạng trở lại, Sync Engine tự đẩy lên Supabase — dữ liệu không bao giờ bị mất." | *Sync Queue: SQLite → Supabase (RLS)* |
| 7 | 4:05–4:20 | Tab **Hồ sơ** → bật **Dark Mode** (lia nhanh Dashboard tối) → *Xem / Sao chép báo cáo sức khỏe 7 ngày* → đổi JSON/CSV → *Sao chép* | "Giao diện Sáng/Tối, và người dùng có thể xuất báo cáo 7 ngày dạng JSON, CSV hoặc văn bản để sao lưu hay gửi chuyên gia tư vấn." | *Dark Mode · Xuất báo cáo 7 ngày* |
| 8 | 4:20–4:30 | Màn hình kết: logo + ảnh terminal `63 tests passed` + link GitHub + tên 4 thành viên | "HealthMate VKU — Clean Architecture, kiểm thử tự động đầy đủ. Cảm ơn thầy cô đã theo dõi." | *GitHub: Hoangtrong-S1/healthmate-vku* |

---

## 3. Danh sách clip ngắn cần quay (Issue #16)

Quay riêng từng clip 10–30 giây, đặt tên theo bảng để người dựng ghép nhanh. Lưu chung thư mục nhóm (Drive), **không commit video vào Git**.

| File | Nội dung | Dùng ở cảnh |
|---|---|---|
| `c01_icon_splash.mp4` | Chạm icon → Splash (Light), rồi lặp lại khi máy ở Dark Mode | 0 |
| `c02_login.mp4` | Đăng nhập tài khoản demo; thử email sai để thấy thông báo lỗi | 1 |
| `c03_onboarding.mp4` | Người dùng mới: bỏ trống tên → lỗi; đặt mục tiêu 35 kg → lỗi BMI; sửa → *Bắt đầu ngay* → vào thẳng Dashboard | 1 |
| `c04_dashboard_streak.mp4` | Thẻ 🔥 Chuỗi ngày, +250 ml, ghi giấc ngủ, biểu đồ 7 ngày | 2 |
| `c05_cup_size.mp4` | Hồ sơ → đổi cốc 350 ml → Dashboard hiện +350/+700 ml | 2 (chèn nhanh) |
| `c06_food_photo_ai.mp4` | Chụp ảnh món → kết quả AI → thêm bữa → Net Calories | 3 |
| `c07_gym_rest_pr.mp4` | Set Bench Press → Rest Timer → kết thúc → PR | 4 |
| `c08_ai_coach.mp4` | Nút hỏi nhanh → câu trả lời → nút hành động | 5 |
| `c09_offline_sync.mp4` | Tắt mạng → ghi dữ liệu → chờ đồng bộ → bật mạng → đã đồng bộ | 6 |
| `c10_profile_export.mp4` | Dark Mode + Xuất báo cáo 7 ngày (JSON/CSV/Văn bản) + Sao chép | 7 |

---

## 4. Lưu ý dựng & nộp

- Tổng thời lượng **3–5 phút**; cắt bỏ thời gian chờ mạng/loading (giữ lại khoảnh khắc chip đổi trạng thái ở cảnh 6 vì đó là bằng chứng Offline Sync).
- Phụ đề tiếng Việt theo lời dẫn; zoom vào vùng thao tác nhỏ (nút +250 ml, chip đồng bộ, huy hiệu PR).
- Không để lộ khóa API, email/số điện thoại cá nhân, thông báo riêng tư trên màn hình.
- Xuất MP4 1080p, ≤ 200 MB; đặt tên `HealthMate_VKU_M4_Demo_<TenNhom>.mp4`.
- Kiểm tra lần cuối: xem lại toàn bộ video có âm thanh, đủ 6 luồng bắt buộc theo thứ tự.
