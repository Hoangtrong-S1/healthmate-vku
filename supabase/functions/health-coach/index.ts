// HealthMate VKU Capstone — Supabase Edge Function: AI Health & Fitness Coach Pro 3.1
// Supports Multimodal Chat (text + optional food/workout image), 12-turn context memory,
// structured tool-calling actions (`[[ACTIONS:{...}]]`), per-model timeouts, and multi-model retry.
// Auto-routes by API key prefix stored in Supabase Secret `GEMINI_API_KEY`:
//   - `sk-or-...` : OpenRouter Free (Gemma 4 -> Gemma 3 -> Llama 3.3 / Qwen VL -> openrouter/free)
//   - `gsk_...`   : Groq Free (Llama 3.3 70B text / Llama 4 Scout vision)
//   - `AQ....`    : Google Vertex AI Express Mode (Gemini 2.5 Flash)
//   - `AIza...`   : Google AI Studio (Gemini 2.5 Flash)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

const MODE_INSTRUCTIONS: Record<string, string> = {
  general:
    "Vai trò: Trợ lý Sức khỏe Toàn diện — phân tích dữ liệu thật, cân bằng nước uống, giấc ngủ, dinh dưỡng và tập luyện cho sinh viên.",
  gym:
    "Vai trò: Huấn luyện viên Cá nhân (PT Gym) chuyên nghiệp — tư vấn chia lịch PPL/Upper-Lower, Progressive Overload, 1RM, kỹ thuật từng bài tập an toàn và cân bằng nhóm cơ.",
  nutrition:
    "Vai trò: Chuyên gia Dinh dưỡng Thể hình — kiểm soát Calo, Macro (Protein/Carb/Fat), so sánh món ăn và gợi ý thực đơn Việt Nam bình dân, dễ kiếm cho sinh viên.",
  recovery:
    "Vai trò: Chuyên gia Giấc ngủ & Phục hồi — cải thiện chất lượng giấc ngủ, giảm đau mỏi cơ DOMS, giãn cơ và bù nước hợp lý.",
};

function buildSystemPrompt(mode: string): string {
  const persona = MODE_INSTRUCTIONS[mode] ?? MODE_INSTRUCTIONS.general;
  return `Bạn là HealthMate Coach Pro — trợ lý sức khỏe thông minh dành cho sinh viên Việt Nam.
${persona}
Quy tắc bắt buộc:
1. Trả lời TRỰC TIẾP, ĐÚNG TRỌNG TÂM câu hỏi cụ thể của người dùng (kể cả so sánh món ăn, hỏi kỹ thuật bài tập, hỏi đáp ảnh chụp hay câu hỏi tự do về sức khỏe). KHÔNG trả lời lạc đề bằng mẫu gợi ý bữa ăn chung chung nếu người dùng không hỏi bữa ăn.
2. Chỉ trả lời chủ đề sức khỏe, dinh dưỡng, giấc ngủ, gym và thói quen lành mạnh. Không chẩn đoán bệnh hay kê đơn thuốc thay bác sĩ.
3. Khi cần số liệu cá nhân, dựa hoàn toàn trên healthSnapshot thật (Calo, Macro, Volume Gym, nhóm cơ thiếu tập, PR, xu hướng 7 ngày); không tự bịa số liệu.
4. Trình bày gọn gàng bằng **100% tiếng Việt tự nhiên**, dùng **in đậm** cho ý chính và gạch đầu dòng ngắn gọn (tối đa 8 dòng), kết thúc trọn vẹn câu với 1 gợi ý hành động thiết thực.
5. Ở dòng cuối cùng (không giải thích thêm), gắn đúng 1 thẻ JSON chứa tối đa 2 câu hỏi nối tiếp sát ngữ cảnh và (nếu hữu ích) 1-2 nút hành động thực thi được theo mẫu:
[[ACTIONS:{"followUps":["Câu hỏi nối tiếp 1","Câu hỏi nối tiếp 2"],"actions":[{"type":"addCustomMeal","label":"Lưu Cơm gà xé (480 kcal)","payload":"{\\"name\\":\\"Cơm gà xé\\",\\"calories\\":480,\\"proteinG\\":34,\\"carbsG\\":58,\\"fatG\\":10}"}]}]]
Các type hợp lệ cho "actions":
- "addWater": payload là số ml (vd "250")
- "addCustomMeal": payload là chuỗi JSON {"name","calories","proteinG","carbsG","fatG"}
- "logSleep": payload là "số_giờ|chất_lượng_1_5" (vd "7.5|4")
- "logWeight": payload là số kg (vd "64.5")
- "startGymTemplate": payload là 1 trong các id: "ppl_push","ppl_pull","ppl_legs","upper_body","lower_body","full_body_3d","home_dumbbell"
Chỉ thêm "actions" khi người dùng muốn ghi log, cần thêm món/nước, hoặc bắt đầu buổi tập — nếu chỉ hỏi kiến thức thì để "actions":[].`;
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
    const prompt = String(body?.prompt ?? "").trim().slice(0, 1000);
    const mode = String(body?.mode ?? "general");
    const snapshot = body?.snapshot ?? {};
    const rawHistory = Array.isArray(body?.history) ? body.history.slice(-12) : [];
    const imageBase64 = String(body?.image_base64 ?? "").trim();
    const mimeType = String(body?.mime_type ?? "image/jpeg").trim();
    const hasImage = imageBase64.length > 0 && imageBase64.length <= 6_000_000;

    if (!prompt && !hasImage) {
      return new Response(
        JSON.stringify({ error: "Prompt or image is required." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const systemPrompt = buildSystemPrompt(mode);
    const effectivePrompt =
      prompt ||
      "Phân tích dinh dưỡng ảnh món ăn này và cho lời khuyên theo mục tiêu hôm nay của tôi.";
    const userMessageText =
      `Dữ liệu sức khỏe mới nhất (JSON):\n${JSON.stringify(snapshot)}\n\nCâu hỏi: ${effectivePrompt}`;

    // Route 1: OpenRouter (`sk-or-...`) or Groq (`gsk_...`) OpenAI-compatible API
    if (apiKey.startsWith("sk-or-") || apiKey.startsWith("gsk_")) {
      const isOpenRouter = apiKey.startsWith("sk-or-");
      const url = isOpenRouter
        ? "https://openrouter.ai/api/v1/chat/completions"
        : "https://api.groq.com/openai/v1/chat/completions";

      const userContent = hasImage
        ? [
            { type: "text", text: userMessageText },
            {
              type: "image_url",
              image_url: { url: `data:${mimeType};base64,${imageBase64}` },
            },
          ]
        : userMessageText;

      const messages = [
        { role: "system", content: systemPrompt },
        ...rawHistory
          .filter((h: Record<string, unknown>) => typeof h?.text === "string" && h.text.trim().length > 0)
          .map((h: Record<string, unknown>) => ({
            role: h.role === "model" ? "assistant" : "user",
            content: String(h.text).slice(0, 600),
          })),
        { role: "user", content: userContent },
      ];

      const headers: Record<string, string> = {
        "Content-Type": "application/json",
        Authorization: `Bearer ${apiKey}`,
      };
      if (isOpenRouter) {
        headers["HTTP-Referer"] = "https://healthmate-vku.app";
        headers["X-Title"] = "HealthMate VKU";
      }

      const modelCandidates = isOpenRouter
        ? (hasImage
            ? [
                { id: "google/gemma-4-31b-it:free", disableReasoning: true },
                { id: "nvidia/nemotron-3.5-super-vl:free", disableReasoning: false },
                { id: "google/gemma-4-26b-a4b-it:free", disableReasoning: true },
                { id: "nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free", disableReasoning: false },
                { id: "openrouter/free", disableReasoning: false },
              ]
            : [
                { id: "z-ai/glm-5.3:free", disableReasoning: false },
                { id: "nvidia/nemotron-3.5-lightning:free", disableReasoning: false },
                { id: "google/gemma-4-31b-it:free", disableReasoning: true },
                { id: "google/gemma-4-26b-a4b-it:free", disableReasoning: true },
                { id: "prime-intellect/intellect-4:free", disableReasoning: false },
                { id: "openrouter/free", disableReasoning: false },
              ])
        : [
            {
              id: hasImage
                ? (Deno.env.get("GROQ_VISION_MODEL") ?? "meta-llama/llama-4-scout-17b-16e-instruct")
                : (Deno.env.get("GROQ_MODEL") ?? "llama-3.3-70b-versatile"),
              disableReasoning: false,
            },
          ];

      let lastErr = "No chat model returned content";
      for (const candidate of modelCandidates) {
        const reqBody: Record<string, unknown> = isOpenRouter
          ? {
              model: candidate.id,
              messages,
              temperature: 0.4,
              max_tokens: 1800,
              ...(candidate.disableReasoning
                ? { reasoning: { effort: "none", exclude: true } }
                : {}),
            }
          : {
              model: candidate.id,
              messages,
              temperature: 0.4,
              max_tokens: 1400,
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
            console.error("[health-coach] candidate failed:", lastErr);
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
          const reply = (typeof msg?.content === "string" ? msg.content : "").trim();
          if (reply.length > 0) {
            return new Response(
              JSON.stringify({ reply, provider: "gemini", mode, model: payload?.model ?? candidate.id }),
              { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
            );
          }
          lastErr = `${candidate.id}: empty completion (finish=${payload?.choices?.[0]?.finish_reason ?? "?"})`;
        } catch (err) {
          lastErr = `${candidate.id}: ${String(err)}`;
        }
      }

      return new Response(
        JSON.stringify({ error: "Cloud AI upstream error", detail: lastErr }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    // Route 2: Gemini Developer API (`AIza...`) or Vertex AI Express (`AQ....`)
    const userParts: Array<Record<string, unknown>> = [{ text: userMessageText }];
    if (hasImage) {
      userParts.push({ inlineData: { mimeType, data: imageBase64 } });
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
        parts: userParts,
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
        generationConfig: { temperature: 0.4, maxOutputTokens: 1400 },
      }),
      signal: AbortSignal.timeout(20_000),
    });

    if (!aiRes.ok) {
      const detail = await aiRes.text();
      return new Response(
        JSON.stringify({ error: "Gemini upstream error", detail }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    const payload = await aiRes.json();
    const reply = (payload?.candidates?.[0]?.content?.parts?.[0]?.text ?? "").trim();
    if (!reply) {
      return new Response(
        JSON.stringify({ error: "Empty Gemini completion" }),
        { status: 502, headers: { ...corsHeaders, "Content-Type": "application/json" } },
      );
    }

    return new Response(
      JSON.stringify({ reply, provider: "gemini", mode, model }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } },
    );
  }
});
