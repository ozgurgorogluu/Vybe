import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "https://ozgurgorogluu.github.io",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  try {
    const openAiKey = Deno.env.get("OPENAI_API_KEY");
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!openAiKey || !supabaseUrl || !serviceKey) return json({ error: "Sunucu anahtarları henüz yapılandırılmadı." }, 503);
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) return json({ error: "Oturum gerekli." }, 401);
    const { audio_path } = await req.json();
    if (typeof audio_path !== "string" || !audio_path || audio_path.length > 500) return json({ error: "Geçersiz katalog parçası." }, 400);
    const trackUrl = new URL("/rest/v1/music_tracks", supabaseUrl);
    trackUrl.searchParams.set("select", "id,title,artist,audio_path");
    trackUrl.searchParams.set("audio_path", `eq.${audio_path}`);
    trackUrl.searchParams.set("or", "(is_active.eq.true,is_test.eq.true)");
    const trackResponse = await fetch(trackUrl, { headers: { apikey: serviceKey, Authorization: `Bearer ${serviceKey}` } });
    if (!trackResponse.ok) return json({ error: "Katalog doğrulanamadı." }, 502);
    const tracks = await trackResponse.json();
    const track = Array.isArray(tracks) ? tracks[0] : null;
    if (!track) return json({ error: "Bu parça VYBE kataloğunda bulunamadı." }, 404);
    const encodedPath = String(track.audio_path).split("/").map(encodeURIComponent).join("/");
    const audioUrl = `${supabaseUrl}/storage/v1/object/public/vybe-music/${encodedPath}`;
    const audioResponse = await fetch(audioUrl);
    if (!audioResponse.ok) return json({ error: "Şarkı dosyası alınamadı." }, 502);
    const audioBlob = await audioResponse.blob();
    if (audioBlob.size > 25 * 1024 * 1024) return json({ error: "Deneme için ses dosyası 25 MB sınırını aşıyor." }, 413);
    if (audioBlob.size === 0) return json({ error: "Şarkı dosyası boş." }, 422);
    const form = new FormData();
    form.append("file", audioBlob, encodedPath.split("/").pop() || "vybe-track.mp3");
    form.append("model", "whisper-1");
    form.append("response_format", "verbose_json");
    form.append("timestamp_granularities[]", "word");
    form.append("language", "tr");
    const transcriptionResponse = await fetch("https://api.openai.com/v1/audio/transcriptions", { method: "POST", headers: { Authorization: `Bearer ${openAiKey}` }, body: form });
    const transcription = await transcriptionResponse.json();
    if (!transcriptionResponse.ok) return json({ error: transcription?.error?.message || "Ses analizi başarısız." }, 502);
    return json({ track: { id: track.id, title: track.title, artist: track.artist }, text: transcription.text || "", words: Array.isArray(transcription.words) ? transcription.words : [], segments: Array.isArray(transcription.segments) ? transcription.segments : [] });
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Beklenmeyen sunucu hatası." }, 500);
  }
});
