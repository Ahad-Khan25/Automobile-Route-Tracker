// =============================================================================
// Supabase Edge Function: admin-manage-driver
// Strict Admin-Only Driver Account & Credential Lifecycle Controller.
//
// Security guarantees:
// 1. Verifies caller's JWT and confirms caller is an active `admin` in `public.profiles`.
// 2. Scopes all operations strictly to the admin's own `org_id` (cross-org denied).
// 3. Uses service_role ONLY inside this Edge Function to create/update synthetic
//    auth identities (`<login_id>@drivers.unibus.invalid`, email_confirm: true,
//    app_metadata: { role: 'driver', org_id }).
// 4. After every admin password set/reset, calls `public.sync_driver_credential_snapshot`
//    so `drivers.credential_hash_snapshot` equals `auth.users.encrypted_password`.
//    If a driver ever calls `supabase.auth.updateUser({ password })` on their own,
//    `public.driver_credentials_valid()` immediately returns FALSE and locks them out.
// 5. Writes an audit entry to `public.admin_provisioning_log` (never logging plaintext
//    passwords).
// =============================================================================

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
};

const LOGIN_ID_REGEX = /^[a-z0-9][a-z0-9._-]{3,29}$/;
const PHONE_E164_REGEX = /^\+[1-9][0-9]{6,14}$/;
const SYNTHETIC_DOMAIN = 'drivers.unibus.invalid';

function generateCsprngPassword(): string {
  const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  const lower = 'abcdefghijkmnopqrstuvwxyz';
  const digits = '23456789';
  const bytes = new Uint32Array(10);
  crypto.getRandomValues(bytes);
  return [
    upper[bytes[0] % upper.length],
    upper[bytes[1] % upper.length],
    lower[bytes[2] % lower.length],
    lower[bytes[3] % lower.length],
    lower[bytes[4] % lower.length],
    digits[bytes[5] % digits.length],
    digits[bytes[6] % digits.length],
    digits[bytes[7] % digits.length],
    '!',
    upper[bytes[8] % upper.length],
  ].join('');
}

Deno.serve(async (req: Request) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }

  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const supabaseAnonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

    if (!supabaseUrl || !serviceRoleKey) {
      return new Response(
        JSON.stringify({ error: 'Server configuration missing' }),
        { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const authHeader = req.headers.get('Authorization');
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: 'Missing Authorization header' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    // 1. Verify caller identity via user-scoped client
    const userClient = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });
    const {
      data: { user: callerUser },
      error: callerErr,
    } = await userClient.auth.getUser();

    if (callerErr || !callerUser) {
      return new Response(
        JSON.stringify({ error: 'Unauthorized' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const { data: callerProfile, error: profileErr } = await adminClient
      .from('profiles')
      .select('id, org_id, role, is_active, must_change_password')
      .eq('id', callerUser.id)
      .single();

    if (
      profileErr ||
      !callerProfile ||
      callerProfile.role !== 'admin' ||
      !callerProfile.is_active ||
      callerProfile.must_change_password ||
      !callerProfile.org_id
    ) {
      return new Response(
        JSON.stringify({ error: 'Forbidden: active university admin required' }),
        { status: 403, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    const adminOrgId: string = callerProfile.org_id;
    const body = await req.json();
    const action = String(body.action ?? '').trim();

    if (action === 'create') {
      const loginId = String(body.login_id ?? '').trim().toLowerCase();
      const fullName = String(body.full_name ?? '').trim();
      const contactPhone = String(body.contact_phone ?? '').trim();
      const licenseNo = body.license_no ? String(body.license_no).trim() : null;
      const customPassword = body.password ? String(body.password).trim() : '';
      const assignBusId = body.assign_bus_id ? String(body.assign_bus_id).trim() : null;

      if (!LOGIN_ID_REGEX.test(loginId)) {
        return new Response(
          JSON.stringify({ error: 'Invalid login_id format (4-30 lowercase alphanumeric/._-)' }),
          { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
        );
      }
      if (!PHONE_E164_REGEX.test(contactPhone)) {
        return new Response(
          JSON.stringify({ error: 'contact_phone must be in E.164 format (+923...)' }),
          { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
        );
      }

      const assignedPassword =
        customPassword.length >= 8 ? customPassword : generateCsprngPassword();
      const syntheticEmail = `${loginId}@${SYNTHETIC_DOMAIN}`;

      const { data: createdAuth, error: createAuthErr } =
        await adminClient.auth.admin.createUser({
          email: syntheticEmail,
          password: assignedPassword,
          email_confirm: true,
          user_metadata: { full_name: fullName },
          app_metadata: { role: 'driver', org_id: adminOrgId },
        });

      if (createAuthErr || !createdAuth?.user) {
        return new Response(
          JSON.stringify({ error: createAuthErr?.message ?? 'Could not create driver user' }),
          { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
        );
      }

      const driverUserId = createdAuth.user.id;

      // Update profile row with role='driver' and org_id
      await adminClient
        .from('profiles')
        .upsert({
          id: driverUserId,
          org_id: adminOrgId,
          role: 'driver',
          full_name: fullName,
          phone: contactPhone,
          is_active: true,
        });

      // Insert drivers row
      const { error: drvErr } = await adminClient.from('drivers').insert({
        profile_id: driverUserId,
        org_id: adminOrgId,
        login_id: loginId,
        contact_phone: contactPhone,
        license_no: licenseNo,
        is_active: true,
        created_by: callerUser.id,
      });

      if (drvErr) {
        return new Response(
          JSON.stringify({ error: drvErr.message }),
          { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
        );
      }

      // Snapshot encrypted_password hash so driver_credentials_valid() passes
      await adminClient.rpc('sync_driver_credential_snapshot', {
        p_driver_id: driverUserId,
      });

      if (assignBusId) {
        await adminClient
          .from('buses')
          .update({ assigned_driver_id: driverUserId })
          .eq('id', assignBusId)
          .eq('org_id', adminOrgId);
      }

      await adminClient.from('admin_provisioning_log').insert({
        action: 'create_driver',
        target_user_id: driverUserId,
        target_email: syntheticEmail,
        org_id: adminOrgId,
        operator: callerUser.id,
        metadata: { login_id: loginId, assign_bus_id: assignBusId },
      });

      return new Response(
        JSON.stringify({
          ok: true,
          profile_id: driverUserId,
          login_id: loginId,
          assigned_password: assignedPassword,
        }),
        { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    // For update / reset_password / disable / force_logout, verify target driver belongs to adminOrgId
    const targetDriverId = String(body.profile_id ?? '').trim();
    const { data: targetDriver, error: targetErr } = await adminClient
      .from('drivers')
      .select('profile_id, org_id, login_id')
      .eq('profile_id', targetDriverId)
      .single();

    if (targetErr || !targetDriver || targetDriver.org_id !== adminOrgId) {
      return new Response(
        JSON.stringify({ error: 'Driver not found in your organization' }),
        { status: 404, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    if (action === 'reset_password') {
      const customPassword = body.password ? String(body.password).trim() : '';
      const newPassword =
        customPassword.length >= 8 ? customPassword : generateCsprngPassword();

      const { error: updErr } = await adminClient.auth.admin.updateUserById(
        targetDriverId,
        { password: newPassword },
      );
      if (updErr) {
        return new Response(
          JSON.stringify({ error: updErr.message }),
          { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
        );
      }

      await adminClient.rpc('sync_driver_credential_snapshot', {
        p_driver_id: targetDriverId,
      });

      await adminClient.from('admin_provisioning_log').insert({
        action: 'reset_driver_password',
        target_user_id: targetDriverId,
        org_id: adminOrgId,
        operator: callerUser.id,
      });

      return new Response(
        JSON.stringify({ ok: true, assigned_password: newPassword }),
        { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    if (action === 'toggle_active') {
      const isActive = Boolean(body.is_active);
      await adminClient
        .from('drivers')
        .update({ is_active: isActive })
        .eq('profile_id', targetDriverId)
        .eq('org_id', adminOrgId);
      await adminClient
        .from('profiles')
        .update({ is_active: isActive })
        .eq('id', targetDriverId)
        .eq('org_id', adminOrgId);

      await adminClient.from('admin_provisioning_log').insert({
        action: isActive ? 'enable_driver' : 'disable_driver',
        target_user_id: targetDriverId,
        org_id: adminOrgId,
        operator: callerUser.id,
      });

      return new Response(
        JSON.stringify({ ok: true, is_active: isActive }),
        { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
      );
    }

    return new Response(
      JSON.stringify({ error: `Unsupported action: ${action}` }),
      { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
    );
  } catch (err) {
    return new Response(
      JSON.stringify({ error: String(err) }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } },
    );
  }
});
