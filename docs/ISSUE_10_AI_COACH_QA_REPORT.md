# Báo cáo Kiểm thử & Tối ưu AI Coach Pro (Issue #10)

- **Phụ trách:** `@Hoangtrong-S1`
- **Ngày kiểm thử:** 2026-12-17
- **Edge Functions:** `supabase/functions/health-coach/index.ts`, `supabase/functions/analyze-food/index.ts`
- **Automated Tests:** `test/features/ai_coach/ai_coach_engine_test.dart`

## 1. Các tối ưu đã triển khai
1. **Chống cắt ngang câu trả lời:** Tăng `max_tokens` từ `800` → **`2000`** trên OpenRouter Free (`1200` trên Groq) để đủ ngân sách cho cả token suy luận lẫn câu trả lời tiếng Việt trọn vẹn.
2. **Đa model miễn phí dự phòng (`auto-fallback`):**
   - Chat AI Coach: `google/gemma-4-31b-it:free` → `z-ai/glm-5.3:free` → `nvidia/nemotron-3-ultra-550b-a55b:free` → `openrouter/free`.
   - Vision phân tích món ăn: `google/gemma-4-31b-it:free` → `google/gemma-4-26b-a4b-it:free` → `nvidia/nemotron-3.5-super-vl:free`.
3. **Chuẩn hóa Prompt 100% tiếng Việt tự nhiên:** Ép tránh pha trộn tiếng Anh ở tên món ăn (như *cơm brown*, *grilled chicken*), bắt buộc căn cứ hoàn toàn vào `HealthSnapshot` thật và kết thúc bằng 1 hành động cụ thể.

## 2. Kết quả kiểm thử sống trên Supabase Cloud (`zgkfuruhmafxszrzlhgh.supabase.co`)

| Chế độ (`mode`) | HTTP Status | Thời gian phản hồi | Provider | Kết luận |
| :--- | :---: | :---: | :---: | :---: |
| `general` (Tổng hợp) | **200 OK** | 14.5s | `gemini` (Cloud) | PASS (0 lỗi 500/502) |
| `gym` (PT Gym) | **200 OK** | 9.7s | `gemini` (Cloud) | PASS (0 lỗi 500/502) |
| `nutrition` (Dinh dưỡng) | **200 OK** | 7.8s | `gemini` (Cloud) | PASS (0 lỗi 500/502) |
| `recovery` (Phục hồi) | **200 OK** | 8.0s | `gemini` (Cloud) | PASS (0 lỗi 500/502) |

*(Kiểm tra bảo mật: gọi `/functions/v1/health-coach` và `/functions/v1/analyze-food` khi không có JWT trả về đúng `401 Unauthorized`.)*

## 3. Kết quả kiểm thử 10 kịch bản tự động & Nút hành động 1 chạm
- Kiểm thử toàn bộ **10 kịch bản thực tế** trải đều 4 chế độ (`Tổng hợp`, `PT Gym`, `Dinh dưỡng`, `Phục hồi`) trong `test/features/ai_coach/ai_coach_engine_test.dart`:
  - Xác nhận nút **`+250 ml nước ngay`** (`addWater`), **`+ Thêm món Việt`** (`addFood`), **`Bắt đầu tập Leg/Push/Pull Day`** (`startGymTemplate`), và điều hướng tab (`jumpTab`) hoạt động chính xác.
  - Xác nhận **Guardrail y khoa** từ chối kê đơn thuốc và khuyến nghị gặp bác sĩ khi hỏi triệu chứng lâm sàng.
  - Xác nhận lưu & khôi phục lịch sử hội thoại + chế độ chuyên gia qua `SharedPreferences`.
