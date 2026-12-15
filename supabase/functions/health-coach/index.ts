// HealthMate VKU Capstone — Supabase Edge Function: AI Health Coach (Gemini API)
// Deploy: supabase functions deploy health-coach
// Secret: supabase secrets set GEMINI_API_KEY=<your_key>

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const SYSTEM_PROMPT = `Bạn là HealthMate Coach — trợ lý sức khỏe thân thiện dành cho sinh viên.
Quy tắc bắt buộc:
1. Chỉ trả lời các chủ đề về sức khỏe, dinh dưỡng, giấc ngủ, vận động và thói quen lành mạnh.
2. Dựa trên số liệu trong healthSnapshot của người dùng; không tự bịa số liệu mới.
3. Không chẩn đoán bệnh y khoa thay bác sĩ. Trả lời ngắn gọn (tối đa 5 câu hoặc 3 gạch đầu dòng) bằng tiếng Việt rõ ràng.`;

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
    const snapshot = body?.snapshot ?? {};

    if (!prompt) {
      return new Response(
        JSON.stringify({ error: "Prompt is required." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-2.5-flash";
    const endpoint =
      `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${geminiKey}`;

    const aiRes = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        systemInstruction: { parts: [{ text: SYSTEM_PROMPT }] },
        contents: [
          {
            role: "user",
            parts: [
              {
                text: `Dữ liệu hôm nay của người dùng (JSON):\n${JSON.stringify(snapshot)}\n\nCâu hỏi: ${prompt}`,
              },
            ],
          },
        ],
        generationConfig: { temperature: 0.4, maxOutputTokens: 400 },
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
      "Mình chưa phân tích được câu hỏi này, bạn thử hỏi cụ thể hơn về nước uống, giấc ngủ hoặc bữa ăn hôm nay nhé.";

    return new Response(
      JSON.stringify({ reply, provider: "gemini" }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
