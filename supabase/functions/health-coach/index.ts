// HealthMate VKU Capstone — Supabase Edge Function: AI Health & Fitness Coach Pro
// Auto-routes by API key prefix stored in Supabase Secret `GEMINI_API_KEY`:
//   - `sk-or-...` : OpenRouter Free (Gemma 4 31B / Gemma 4 26B / openrouter/free)
//   - `gsk_...`   : Groq Free (Llama 3.3 70B)
//   - `AQ....`    : Google Vertex AI Express Mode (Gemini 2.5 Flash)
//   - `AIza...`   : Google AI Studio (Gemini 2.5 Flash)
// Deploy: Supabase Dashboard -> Edge Functions -> health-coach (or `supabase functions deploy health-coach`)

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
2. Dựa hoàn toàn trên số liệu thật trong healthSnapshot (Calo, Macro, Volume Gym, nhóm cơ thiếu tập, PR, xu hướng 7 ngày); trích dẫn con số cụ thể của người dùng, không tự bịa số liệu.
3. Không chẩn đoán bệnh hay kê đơn thuốc thay bác sĩ.
4. Trình bày gọn gàng bằng **100% tiếng Việt tự nhiên** (không dịch nửa Anh nửa Việt cho tên món ăn), dùng **in đậm** cho ý chính và gạch đầu dòng (tối đa 7 dòng), luôn kết thúc trọn vẹn câu với 1 hành động cụ thể người dùng làm được ngay.
5. Ở dòng cuối cùng (không giải thích thêm), gắn đúng 1 thẻ JSON gợi ý 2 câu hỏi nối tiếp sát ngữ cảnh theo mẫu:
[[ACTIONS:{"followUps":["Câu hỏi nối tiếp 1","Câu hỏi nối tiếp 2"]}]]`;
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const apiKey = (Deno.env.get("GEMINI_API_KEY") ?? "").trim();

    if (!supabaseUrl || !supabaseAnonKey || !apiKey) {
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

    const systemPrompt = buildSystemPrompt(mode);
    const userMessageText =
      `Dữ liệu sức khỏe mới nhất (JSON):\n${JSON.stringify(snapshot)}\n\nCâu hỏi: ${prompt}`;

    // Route 1: OpenRouter (`sk-or-...`) or Groq (`gsk_...`) OpenAI-compatible API
    if (apiKey.startsWith("sk-or-") || apiKey.startsWith("gsk_")) {
      const isOpenRouter = apiKey.startsWith("sk-or-");
      const url = isOpenRouter
        ? "https://openrouter.ai/api/v1/chat/completions"
        : "https://api.groq.com/openai/v1/chat/completions";

      const messages = [
        { role: "system", content: systemPrompt },
        ...rawHistory
          .filter((h: Record<string, unknown>) => typeof h?.text === "string" && h.text.trim().length > 0)
          .map((h: Record<string, unknown>) => ({
            role: h.role === "model" ? "assistant" : "user",
            content: String(h.text).slice(0, 600),
          })),
        { role: "user", content: userMessageText },
      ];

      const headers: Record<string, string> = {
        "Content-Type": "application/json",
        Authorization: `Bearer ${apiKey}`,
      };
      if (isOpenRouter) {
        headers["HTTP-Referer"] = "https://healthmate-vku.app";
        headers["X-Title"] = "HealthMate VKU";
      }

      const reqBody = isOpenRouter
        ? {
            model: "google/gemma-4-31b-it:free",
            models: [
              "google/gemma-4-31b-it:free",
              "z-ai/glm-5.3:free",
              "nvidia/nemotron-3-ultra-550b-a55b:free",
              "openrouter/free",
            ],
            messages,
            temperature: 0.45,
            max_tokens: 2000,
          }
        : {
            model: Deno.env.get("GROQ_MODEL") ?? "llama-3.3-70b-versatile",
            messages,
            temperature: 0.45,
            max_tokens: 1200,
          };

      const aiRes = await fetch(url, {
        method: "POST",
        headers,
        body: JSON.stringify(reqBody),
      });

      if (!aiRes.ok) {
        const detail = await aiRes.text();
        return new Response(
          JSON.stringify({ error: "Cloud AI upstream error", detail }),
          { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }

      const payload = await aiRes.json();
      const reply =
        payload?.choices?.[0]?.message?.content?.trim() ??
        "Mình chưa phân tích được câu hỏi này, bạn thử hỏi cụ thể hơn về Gym, dinh dưỡng hoặc giấc ngủ nhé.";

      return new Response(
        JSON.stringify({ reply, provider: "gemini", mode }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // Route 2: Gemini Developer API (`AIza...`) or Vertex AI Express (`AQ....`)
    const contents = [
      ...rawHistory
        .filter((h: Record<string, unknown>) => typeof h?.text === "string" && h.text.trim().length > 0)
        .map((h: Record<string, unknown>) => ({
          role: h.role === "model" ? "model" : "user",
          parts: [{ text: String(h.text).slice(0, 600) }],
        })),
      {
        role: "user",
        parts: [{ text: userMessageText }],
      },
    ];

    const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-2.5-flash";
    const endpoint = apiKey.startsWith("AQ.")
      ? `https://aiplatform.googleapis.com/v1/publishers/google/models/${model}:generateContent?key=${encodeURIComponent(apiKey)}`
      : `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(apiKey)}`;

    const aiRes = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: systemPrompt }] },
        contents,
        generationConfig: { temperature: 0.45, maxOutputTokens: 1024 },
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
