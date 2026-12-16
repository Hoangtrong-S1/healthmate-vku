// HealthMate VKU Capstone — Supabase Edge Function: AI Health & Fitness Coach Pro (Gemini API)
// Deploy: supabase functions deploy health-coach
// Secret: supabase secrets set GEMINI_API_KEY=<your_key>

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const MODE_INSTRUCTIONS: Record<string, string> = {
  general:
    "Vai trò: Trợ lý Sức khỏe Toàn diện — cân bằng nước uống, giấc ngủ, dinh dưỡng và tập luyện cho sinh viên.",
  gym:
    "Vai trò: Huấn luyện viên Cá nhân (PT Gym) chuyên nghiệp — tư vấn chia lịch PPL/Upper-Lower, Progressive Overload, 1RM, kỹ thuật an toàn và cân bằng nhóm cơ.",
  nutrition:
    "Vai trò: Chuyên gia Dinh dưỡng Thể hình — tập trung kiểm soát Calo, Macro (Protein/Carb/Fat) và gợi ý món ăn Việt Nam bình dân, dễ kiếm cho sinh viên.",
  recovery:
    "Vai trò: Chuyên gia Giấc ngủ & Phục hồi — tập trung cải thiện chất lượng ngủ, giảm đau mỏi cơ DOMS, giãn cơ và bù nước hợp lý.",
};

function buildSystemPrompt(mode: string): string {
  const persona = MODE_INSTRUCTIONS[mode] ?? MODE_INSTRUCTIONS.general;
  return `Bạn là HealthMate Coach Pro — trợ lý sức khỏe thông minh dành cho sinh viên Việt Nam.
${persona}
Quy tắc bắt buộc:
1. Chỉ trả lời chủ đề sức khỏe, dinh dưỡng, giấc ngủ, gym và thói quen lành mạnh.
2. Dựa hoàn toàn trên số liệu thật trong healthSnapshot (Calo, Macro, Volume Gym, nhóm cơ thiếu tập, PR, xu hướng 7 ngày); không tự bịa số liệu.
3. Không chẩn đoán bệnh hay kê đơn thuốc thay bác sĩ.
4. Trình bày gọn gàng bằng tiếng Việt với **in đậm** cho ý chính và gạch đầu dòng (tối đa 6 dòng), luôn kết thúc bằng 1 hành động cụ thể người dùng có thể làm ngay.`;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const geminiKey = Deno.env.get("GEMINI_API_KEY");

    if (!supabaseUrl || !supabaseAnonKey || !geminiKey) {
      return new Response(
        JSON.stringify({ error: "Missing server configuration." }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const authHeader = req.headers.get("Authorization") ?? "";
    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user } } = await supabase.auth.getUser();
    if (!user) {
      return new Response(
        JSON.stringify({ error: "Unauthorized" }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const body = await req.json();
    const prompt = String(body?.prompt ?? "").trim().slice(0, 800);
    const mode = String(body?.mode ?? "general");
    const snapshot = body?.snapshot ?? {};
    const rawHistory = Array.isArray(body?.history) ? body.history.slice(-6) : [];

    if (!prompt) {
      return new Response(
        JSON.stringify({ error: "Prompt is required." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const contents = [
      ...rawHistory
        .filter((h: Record<string, unknown>) => typeof h?.text === "string" && h.text.trim().length > 0)
        .map((h: Record<string, unknown>) => ({
          role: h.role === "model" ? "model" : "user",
          parts: [{ text: String(h.text).slice(0, 600) }],
        })),
      {
        role: "user",
        parts: [
          {
            text: `Dữ liệu sức khỏe mới nhất (JSON):\n${JSON.stringify(snapshot)}\n\nCâu hỏi: ${prompt}`,
          },
        ],
      },
    ];

    const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-2.5-flash";
    const endpoint =
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${geminiKey}`;

    const aiRes = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: buildSystemPrompt(mode) }] },
        contents,
        generationConfig: { temperature: 0.45, maxOutputTokens: 550 },
      }),
    });

    if (!aiRes.ok) {
      const detail = await aiRes.text();
      return new Response(
        JSON.stringify({ error: "Gemini upstream error", detail }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const payload = await aiRes.json();
    const reply =
      payload?.candidates?.[0]?.content?.parts?.[0]?.text?.trim() ??
      "Mình chưa phân tích được câu hỏi này, bạn thử hỏi cụ thể hơn về Gym, dinh dưỡng hoặc giấc ngủ nhé.";

    return new Response(
      JSON.stringify({ reply, provider: "gemini", mode }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
