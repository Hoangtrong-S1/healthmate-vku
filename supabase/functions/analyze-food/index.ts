// HealthMate VKU Capstone — Supabase Edge Function: AI Food Photo & Label Analyzer 3.1
// Auto-routes by API key prefix stored in Supabase Secret `GEMINI_API_KEY`:
//   - `sk-or-...` : OpenRouter Free Vision (multi-model fallback + per-model timeout)
//   - `gsk_...`   : Groq Free Vision (Llama 4 Scout)
//   - `AQ....`    : Google Vertex AI Express Mode (Gemini 2.5 Flash)
//   - `AIza...`   : Google AI Studio (Gemini 2.5 Flash)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function buildPrompt(question: string, scanMode: string): string {
  if (scanMode === "barcode") {
    return `Đọc chính xác mã vạch sản phẩm (dãy số EAN-13 / EAN-8 / UPC in dưới vạch) và nhận diện tên sản phẩm thực phẩm/đồ uống trong ảnh này.
QUAN TRỌNG: Nếu ảnh KHÔNG có mã vạch và cũng KHÔNG có sản phẩm thực phẩm/đồ uống nào, trả về đúng JSON:
{"error": "not_food", "detected_object": "Mô tả ngắn vật thể trong ảnh bằng tiếng Việt"}

Nếu thấy mã vạch hoặc sản phẩm thực phẩm/đồ uống, trả về DUY NHẤT một JSON object hợp lệ (không markdown):
{
  "barcode": "8935217400058",
  "name": "Tên sản phẩm trên bao bì (hoặc Sản phẩm mã 8935217400058)",
  "portion": "1 khẩu phần tiêu chuẩn",
  "calories": 150,
  "protein_g": 5.0,
  "carbs_g": 18.0,
  "fat_g": 5.0,
  "confidence": 0.9,
  "notes": "Đọc từ ảnh mã vạch/bao bì",
  "answer": "Tóm tắt ngắn gọn sản phẩm nhận diện được."
}
Nếu chỉ thấy mã vạch mà không thấy tên sản phẩm, vẫn ghi chính xác dãy số vào trường "barcode" và đặt "name" là "Sản phẩm mã <số>".`;
  }

  if (scanMode === "label") {
    return `Đọc chính xác bảng thành phần dinh dưỡng (Nutrition Facts / Thông tin dinh dưỡng) trên bao bì trong ảnh này.
QUAN TRỌNG: Nếu ảnh KHÔNG có nhãn dinh dưỡng hay thực phẩm/đồ uống, trả về đúng JSON:
{"error": "not_food", "detected_object": "Mô tả ngắn vật thể trong ảnh bằng tiếng Việt"}

Nếu thấy bảng dinh dưỡng hoặc bao bì thực phẩm, trả về DUY NHẤT một JSON object hợp lệ (không markdown):
{
  "name": "Tên sản phẩm trên bao bì (hoặc Thực phẩm quét nhãn)",
  "portion": "Khẩu phần ghi trên nhãn (vd: 100ml, 100g hoặc 1 hộp 180ml)",
  "calories": 150,
  "protein_g": 6.0,
  "carbs_g": 18.0,
  "fat_g": 5.0,
  "confidence": 0.92,
  "notes": "Đọc từ nhãn dinh dưỡng (quy đổi kJ sang kcal nếu nhãn chỉ ghi kJ)",
  "answer": "Tóm tắt ngắn gọn thông số chính trên nhãn."
}`;
  }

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
    const scanMode = String(body?.scan_mode ?? "food").trim();

    if (!imageBase64 || imageBase64.length > 6_000_000) {
      return new Response(
        JSON.stringify({ error: "Invalid or oversized image payload." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const promptText = buildPrompt(question, scanMode);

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
            { id: "google/gemma-4-31b-it:free", disableReasoning: true },
            { id: "google/gemma-4-26b-a4b-it:free", disableReasoning: true },
            { id: "google/gemma-3-27b-it:free", disableReasoning: false },
            { id: "qwen/qwen2.5-vl-72b-instruct:free", disableReasoning: false },
            { id: "meta-llama/llama-3.2-11b-vision-instruct:free", disableReasoning: false },
            { id: "openrouter/free", disableReasoning: false },
          ]
        : [
            {
              id: Deno.env.get("GROQ_VISION_MODEL") ??
                "meta-llama/llama-4-scout-17b-16e-instruct",
              disableReasoning: false,
            },
          ];

      let lastErr = "No vision model returned valid JSON";
      for (const candidate of modelCandidates) {
        const reqBody: Record<string, unknown> = isOpenRouter
          ? {
              model: candidate.id,
              temperature: 0.2,
              max_tokens: 1400,
              messages,
              ...(candidate.disableReasoning
                ? { reasoning: { effort: "none", exclude: true } }
                : {}),
            }
          : {
              model: candidate.id,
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
            signal: AbortSignal.timeout(12_000),
          });
          if (!aiRes.ok) {
            const errBody = (await aiRes.text()).slice(0, 220);
            lastErr = `${candidate.id}: HTTP ${aiRes.status} ${errBody}`;
            console.error("[analyze-food] candidate failed:", lastErr);
            if (aiRes.status === 429 && errBody.includes("free-models-per-day")) {
              return new Response(
                JSON.stringify({
                  error: "rate_limited",
                  detail: "OpenRouter Free đã hết hạn mức ngày (50 lượt/ngày).",
                }),
                { status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" } },
              );
            }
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
              JSON.stringify({ ...parsed, provider: "gemini_vision", model: payload?.model ?? candidate.id }),
              { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
            );
          }
          lastErr = `${candidate.id}: empty/invalid JSON (finish=${payload?.choices?.[0]?.finish_reason ?? "?"})`;
        } catch (err) {
          lastErr = `${candidate.id}: ${String(err)}`;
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
      signal: AbortSignal.timeout(20_000),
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
