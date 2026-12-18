// HealthMate VKU Capstone — Supabase Edge Function: AI Food Photo Analyzer 3.0 (Multi-Dish Vision)
// Auto-routes by API key prefix stored in Supabase Secret `GEMINI_API_KEY`:
//   - `sk-or-...` : OpenRouter Free Vision (Gemma 4 31B -> Gemma 4 26B -> Nemotron VL -> openrouter/free)
//   - `gsk_...`   : Groq Free Vision (Llama 4 Scout)
//   - `AQ....`    : Google Vertex AI Express Mode (Gemini 2.5 Flash)
//   - `AIza...`   : Google AI Studio (Gemini 2.5 Flash)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function buildPrompt(question: string): string {
  const questionBlock = question
    ? `\nNgười dùng hỏi thêm về ảnh này: "${question}"\nHãy trả lời trực tiếp câu hỏi này trong trường "answer" (2-3 câu ngắn gọn, thực tế bằng tiếng Việt).`
    : `\nTrường "answer" ghi 1-2 câu đánh giá ngắn gọn về cân đối dinh dưỡng của bữa ăn này.`;

  return `Phân tích bức ảnh này để nhận diện đồ ăn/thức uống (ưu tiên chính xác ẩm thực Việt Nam và quốc tế).
QUAN TRỌNG: Nếu ảnh KHÔNG chứa thực phẩm hay đồ uống (ví dụ: đồ vật, phòng ốc, màn hình, người, tài liệu, cảnh vật), PHẢI trả về đúng JSON:
{"error": "not_food", "detected_object": "Mô tả ngắn vật thể thấy trong ảnh bằng tiếng Việt"}

Nếu ảnh CÓ thực phẩm/đồ uống, trả về DUY NHẤT một JSON object hợp lệ (không markdown, không giải thích thừa):
{
  "name": "Tên tổng quát bữa ăn bằng tiếng Việt ngắn gọn (vd: Cơm sườn bì chả & canh rau)",
  "portion": "Khẩu phần ước tính tổng (vd: 1 đĩa lớn ~480g)",
  "calories": 580,
  "protein_g": 32,
  "carbs_g": 68,
  "fat_g": 18,
  "confidence": 0.88,
  "items": [
    {"name": "Cơm trắng", "portion": "1 chén đầy (~180g)", "calories": 235, "protein_g": 4, "carbs_g": 52, "fat_g": 0.5},
    {"name": "Sườn nướng", "portion": "1 miếng (~120g)", "calories": 265, "protein_g": 24, "carbs_g": 6, "fat_g": 15}
  ],
  "notes": "1 câu nhận xét dinh dưỡng ngắn gọn",
  "answer": "Trả lời ngắn gọn câu hỏi hoặc lời khuyên ăn kèm"
}
Nếu ảnh chỉ có 1 món duy nhất, mảng "items" chứa đúng 1 phần tử tương ứng món đó.${questionBlock}`;
}

function tryExtractJson(raw: string): Record<string, unknown> | null {
  try {
    const cleaned = raw.replace(/```json|```/gi, "").trim();
    const start = cleaned.indexOf("{");
    const end = cleaned.lastIndexOf("}");
    if (start >= 0 && end > start) {
      const obj = JSON.parse(cleaned.slice(start, end + 1));
      if (obj && typeof obj === "object" && !Array.isArray(obj)) {
        return obj as Record<string, unknown>;
      }
    }
    const obj = JSON.parse(cleaned);
    if (obj && typeof obj === "object" && !Array.isArray(obj)) {
      return obj as Record<string, unknown>;
    }
  } catch {
    return null;
  }
  return null;
}

Deno.serve(async (req: Request) => {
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
    const question = String(body?.question ?? "").trim().slice(0, 300);

    if (!imageBase64 || imageBase64.length > 6_000_000) {
      return new Response(
        JSON.stringify({ error: "Invalid or oversized image payload." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const promptText = buildPrompt(question);

    // Route 1: OpenRouter (`sk-or-...`) or Groq (`gsk_...`) Vision
    if (apiKey.startsWith("sk-or-") || apiKey.startsWith("gsk_")) {
      const isOpenRouter = apiKey.startsWith("sk-or-");
      const url = isOpenRouter
        ? "https://openrouter.ai/api/v1/chat/completions"
        : "https://api.groq.com/openai/v1/chat/completions";

      const headers: Record<string, string> = {
        "Content-Type": "application/json",
        Authorization: `Bearer ${apiKey}`,
      };
      if (isOpenRouter) {
        headers["HTTP-Referer"] = "https://healthmate-vku.app";
        headers["X-Title"] = "HealthMate VKU";
      }

      const messages = [
        {
          role: "user",
          content: [
            { type: "text", text: promptText },
            {
              type: "image_url",
              image_url: { url: `data:${mimeType};base64,${imageBase64}` },
            },
          ],
        },
      ];

      const modelCandidates = isOpenRouter
        ? [
            "google/gemma-4-31b-it:free",
            "google/gemma-4-26b-a4b-it:free",
            "nvidia/nemotron-3.5-super-vl:free",
            "openrouter/free",
          ]
        : [
            Deno.env.get("GROQ_VISION_MODEL") ??
              "meta-llama/llama-4-scout-17b-16e-instruct",
          ];

      let lastErr = "No vision model returned valid JSON";
      for (const candidate of modelCandidates) {
        const reqBody = isOpenRouter
          ? {
              model: candidate,
              reasoning: { effort: "none", exclude: true },
              temperature: 0.2,
              max_tokens: 1500,
              messages,
            }
          : {
              model: candidate,
              temperature: 0.2,
              max_tokens: 900,
              response_format: { type: "json_object" },
              messages,
            };

        try {
          const aiRes = await fetch(url, {
            method: "POST",
            headers,
            body: JSON.stringify(reqBody),
          });
          if (!aiRes.ok) {
            lastErr = `${candidate}: HTTP ${aiRes.status} ${(await aiRes.text()).slice(0, 180)}`;
            continue;
          }
          const payload = await aiRes.json();
          const msg = payload?.choices?.[0]?.message;
          const contentText = typeof msg?.content === "string" ? msg.content.trim() : "";
          const reasoningText = typeof msg?.reasoning === "string" ? msg.reasoning.trim() : "";
          const parsed =
            (contentText ? tryExtractJson(contentText) : null) ??
            (reasoningText ? tryExtractJson(reasoningText) : null);

          if (parsed && (typeof parsed.name === "string" && parsed.name.trim().length > 0 || parsed.error === "not_food")) {
            return new Response(
              JSON.stringify({ ...parsed, provider: "gemini_vision", model: payload?.model ?? candidate }),
              { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
            );
          }
          lastErr = `${candidate}: empty/invalid JSON (finish=${payload?.choices?.[0]?.finish_reason ?? "?"})`;
        } catch (err) {
          lastErr = `${candidate}: ${String(err)}`;
        }
      }

      return new Response(
        JSON.stringify({ error: "Cloud Vision upstream error", detail: lastErr }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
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
              { text: promptText },
              { inlineData: { mimeType, data: imageBase64 } },
            ],
          },
        ],
        generationConfig: {
          temperature: 0.2,
          responseMimeType: "application/json",
          maxOutputTokens: 1200,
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
    const rawText = payload?.candidates?.[0]?.content?.parts?.[0]?.text ?? "";
    const parsed = tryExtractJson(rawText);
    if (!parsed || (!parsed.name && parsed.error !== "not_food")) {
      return new Response(
        JSON.stringify({ error: "Invalid Gemini Vision JSON", rawText: rawText.slice(0, 200) }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    return new Response(
      JSON.stringify({ ...parsed, provider: "gemini_vision", model }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
