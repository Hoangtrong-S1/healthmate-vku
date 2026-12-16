// HealthMate VKU Capstone — Supabase Edge Function: AI Food Photo Analyzer (Vision)
// Supports:
//   - Google AI Studio key (`AIza...`) via generativelanguage.googleapis.com
//   - Vertex AI Express key (`AQ....`) via aiplatform.googleapis.com
//   - Groq Free API key (`gsk_...`) via api.groq.com (Llama 4 Scout Vision)
// Deploy: supabase functions deploy analyze-food
// Secret: supabase secrets set GEMINI_API_KEY=<your_key>

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const PROMPT = `Phân tích bức ảnh món ăn này (ưu tiên nhận diện chính xác ẩm thực Việt Nam và quốc tế).
Trả về DUY NHẤT một JSON object hợp lệ (không markdown, không giải thích thừa) theo định dạng:
{
  "name": "Tên món ăn bằng tiếng Việt ngắn gọn",
  "portion": "Khẩu phần ước tính (vd: 1 tô vừa ~450g)",
  "calories": 480,
  "protein_g": 28,
  "carbs_g": 56,
  "fat_g": 14,
  "confidence": 0.85,
  "notes": "1 câu nhận xét dinh dưỡng ngắn gọn"
}
Nếu ảnh không chứa thực phẩm/đồ uống, trả về {"error": "not_food"}.`;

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
    const imageBase64 = String(body?.image_base64 ?? "").trim();
    const mimeType = String(body?.mime_type ?? "image/jpeg").trim();

    if (!imageBase64 || imageBase64.length > 6_000_000) {
      return new Response(
        JSON.stringify({ error: "Invalid or oversized image payload." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // Route 1: Groq Vision (`gsk_...`)
    if (apiKey.startsWith("gsk_")) {
      const visionModel =
        Deno.env.get("GROQ_VISION_MODEL") ?? "meta-llama/llama-4-scout-17b-16e-instruct";
      const aiRes = await fetch("https://api.groq.com/openai/v1/chat/completions", {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${apiKey}`,
        },
        body: JSON.stringify({
          model: visionModel,
          temperature: 0.2,
          max_tokens: 350,
          response_format: { type: "json_object" },
          messages: [
            {
              role: "user",
              content: [
                { type: "text", text: PROMPT },
                {
                  type: "image_url",
                  image_url: { url: `data:${mimeType};base64,${imageBase64}` },
                },
              ],
            },
          ],
        }),
      });

      if (!aiRes.ok) {
        const detail = await aiRes.text();
        return new Response(
          JSON.stringify({ error: "Groq Vision upstream error", detail }),
          { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
        );
      }

      const payload = await aiRes.json();
      const rawText = payload?.choices?.[0]?.message?.content ?? "{}";
      const cleaned = rawText.replace(/```json|```/g, "").trim();
      const parsed = JSON.parse(cleaned);
      return new Response(
        JSON.stringify({ ...parsed, provider: "gemini_vision" }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // Route 2: Gemini Developer API (`AIza...`) or Vertex AI Express (`AQ....`)
    const model = Deno.env.get("GEMINI_MODEL") ?? "gemini-2.5-flash";
    const endpoint = apiKey.startsWith("AQ.")
      ? `https://aiplatform.googleapis.com/v1/publishers/google/models/${model}:generateContent?key=${encodeURIComponent(apiKey)}`
      : `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${encodeURIComponent(apiKey)}`;

    const aiRes = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        contents: [
          {
            role: "user",
            parts: [
              { text: PROMPT },
              { inlineData: { mimeType, data: imageBase64 } },
            ],
          },
        ],
        generationConfig: {
          temperature: 0.2,
          responseMimeType: "application/json",
          maxOutputTokens: 350,
        },
      }),
    });

    if (!aiRes.ok) {
      const detail = await aiRes.text();
      return new Response(
        JSON.stringify({ error: "Gemini Vision upstream error", detail }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const payload = await aiRes.json();
    const rawText = payload?.candidates?.[0]?.content?.parts?.[0]?.text ?? "{}";
    const cleaned = rawText.replace(/```json|```/g, "").trim();
    const parsed = JSON.parse(cleaned);

    return new Response(
      JSON.stringify({ ...parsed, provider: "gemini_vision" }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
