// =============================================================================
// Supabase Edge Function: route-geometry (P1 Cached Road Polyline Provider)
// Connects ordered stops via OSRM / OpenRouteService road geometry when available,
// falling back cleanly to stop-to-stop polyline coordinates.
// =============================================================================

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
};

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const body = await req.json();
    const stops: Array<{ lat: number; lng: number }> = Array.isArray(body.stops)
      ? body.stops
      : [];

    if (stops.length < 2) {
      return new Response(
        JSON.stringify({ error: 'At least 2 stops are required' }),
        { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const coordsParam = stops
      .map((s) => `${Number(s.lng).toFixed(6)},${Number(s.lat).toFixed(6)}`)
      .join(';');

    try {
      const osrmUrl = `https://router.project-osrm.org/route/v1/driving/${coordsParam}?overview=full&geometries=geojson`;
      const resp = await fetch(osrmUrl, {
        headers: { 'User-Agent': 'UniBus/1.0' },
      });
      if (resp.ok) {
        const data = await resp.json();
        const coords = data?.routes?.[0]?.geometry?.coordinates;
        if (Array.isArray(coords) && coords.length >= 2) {
          const outbound = coords.map((c: [number, number]) => [c[1], c[0]]);
          const inbound = [...outbound].reverse();
          return new Response(
            JSON.stringify({
              ok: true,
              source: 'routed',
              geometry_outbound: outbound,
              geometry_inbound: inbound,
            }),
            { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
          );
        }
      }
    } catch (_) {
      // Fallback to straight stop-to-stop geometry
    }

    const straightOutbound = stops.map((s) => [Number(s.lat), Number(s.lng)]);
    const straightInbound = [...straightOutbound].reverse();
    return new Response(
      JSON.stringify({
        ok: true,
        source: 'straight',
        geometry_outbound: straightOutbound,
        geometry_inbound: straightInbound,
      }),
      { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
    );
  }
});
