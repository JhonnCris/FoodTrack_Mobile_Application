const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (request: Request) => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (request.method !== "POST") {
    return jsonResponse({ error: "POST is required." }, 405);
  }

  const apiKey = Deno.env.get("USDA_API_KEY");
  if (!apiKey) {
    return jsonResponse({ error: "The USDA service is not configured." }, 503);
  }

  let query: unknown;
  try {
    ({ query } = await request.json());
  } catch {
    return jsonResponse({ error: "A JSON search query is required." }, 400);
  }
  if (typeof query !== "string" || query.trim().length < 2 || query.length > 100) {
    return jsonResponse({ error: "Search text must be 2 to 100 characters." }, 400);
  }

  const url = new URL("https://api.nal.usda.gov/fdc/v1/foods/search");
  url.searchParams.set("api_key", apiKey);
  url.searchParams.set("query", query.trim());
  url.searchParams.set("pageSize", "25");

  try {
    const response = await fetch(url, { signal: AbortSignal.timeout(10000) });
    if (!response.ok) {
      return jsonResponse({ error: "USDA FoodData Central search failed." }, 502);
    }
    return jsonResponse(await response.json());
  } catch {
    return jsonResponse({ error: "USDA FoodData Central is unavailable." }, 502);
  }
});
