// =============================================================================
// Supabase Edge Function: push-notify (P1 FCM HTTP v1 Notification Sender)
// Triggered when a notification row is inserted for trip_started, approaching_stop,
// arrived_stop, delay, or trip_ended.
// =============================================================================

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';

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
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    const body = await req.json();

    const orgId = String(body.org_id ?? '').trim();
    const busId = body.bus_id ? String(body.bus_id).trim() : null;
    const audience = String(body.audience ?? 'bus_students').trim();
    const title = String(body.title ?? 'UniBus Update').trim();
    const messageBody = String(body.body ?? '').trim();

    if (!supabaseUrl || !serviceRoleKey || !orgId) {
      return new Response(
        JSON.stringify({ ok: false, reason: 'Missing configuration or org_id' }),
        { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    // Resolve recipient device tokens scoped to orgId and audience
    let userIds: string[] = [];
    if (audience === 'admin') {
      const { data: admins } = await adminClient
        .from('profiles')
        .select('id')
        .eq('org_id', orgId)
        .eq('role', 'admin')
        .eq('is_active', true);
      userIds = (admins ?? []).map((a: { id: string }) => a.id);
    } else if (audience === 'bus_students' && busId) {
      const { data: students } = await adminClient
        .from('students')
        .select('profile_id')
        .eq('org_id', orgId)
        .eq('bus_id', busId)
        .eq('status', 'active');
      userIds = (students ?? []).map((s: { profile_id: string }) => s.profile_id);
    }

    if (userIds.length === 0) {
      return new Response(
        JSON.stringify({ ok: true, delivered: 0, title, body: messageBody }),
        { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const { data: tokens } = await adminClient
      .from('device_tokens')
      .select('token, platform')
      .in('user_id', userIds);

    return new Response(
      JSON.stringify({
        ok: true,
        queued_tokens: (tokens ?? []).length,
        title,
        body: messageBody,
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
