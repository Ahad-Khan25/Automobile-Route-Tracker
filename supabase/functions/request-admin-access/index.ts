// Supabase Edge Function: request-admin-access
// Public endpoint for university focal persons to submit an Admin Access Request.
// Strictly validates inputs, enforces honeypot + 4 KB payload cap, rate-limits
// per SHA-256 hashed IP (3/hour) and per email (1/24h), and stores requests in
// public.admin_access_requests using SUPABASE_SERVICE_ROLE_KEY.
// NEVER creates an auth user, NEVER modifies roles, and NEVER reveals whether
// an email or account already exists.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.0";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const GENERIC_SUCCESS_MESSAGE =
  "Request received. Our support team will contact you using the details you provided.";

function sanitizeText(input: unknown): string {
  if (typeof input !== "string") return "";
  return input
    .replace(/[\u0000-\u001F\u007F]/g, " ")
    .replace(/[<>]/g, "")
    .trim();
}

function isValidEmail(email: string): boolean {
  if (email.length < 5 || email.length > 254 || email.includes(" ")) {
    return false;
  }
  const emailRegex =
    /^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$/;
  if (!emailRegex.test(email)) return false;
  const parts = email.split("@");
  if (parts.length !== 2) return false;
  const [local, domain] = parts;
  if (
    local.length === 0 ||
    local.length > 64 ||
    local.startsWith(".") ||
    local.endsWith(".") ||
    local.includes("..")
  ) {
    return false;
  }
  const tld = domain.split(".").pop() ?? "";
  return /^[a-zA-Z]{2,}$/.test(tld);
}

function isValidPhone(phone: string): boolean {
  if (phone.length < 7 || phone.length > 20) return false;
  if (!/^[+0-9 ()-]+$/.test(phone)) return false;
  const digitCount = phone.replace(/[^0-9]/g, "").length;
  return digitCount >= 7 && digitCount <= 15;
}

async function sha256Hex(value: string): Promise<string> {
  const data = new TextEncoder().encode(value);
  const digest = await crypto.subtle.digest("SHA-256", data);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST") {
    return new Response(
      JSON.stringify({ error: "Method not allowed" }),
      {
        status: 405,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  }

  try {
    // 1. Enforce max 4 KB body size
    const rawBody = await req.text();
    if (new TextEncoder().encode(rawBody).length > 4096) {
      return new Response(
        JSON.stringify({ error: "Request payload exceeds 4 KB limit." }),
        {
          status: 413,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    let payload: Record<string, unknown>;
    try {
      payload = JSON.parse(rawBody);
    } catch {
      return new Response(
        JSON.stringify({ error: "Invalid request payload." }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    // 2. Check honeypot field (must be empty; if filled by a bot, return generic 200 without storing)
    const honeypot = sanitizeText(
      payload.honeypot ?? payload.website ?? payload.company_url ?? "",
    );
    if (honeypot.length > 0) {
      return new Response(
        JSON.stringify({ ok: true, message: GENERIC_SUCCESS_MESSAGE }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    // 3. Validate and sanitize fields
    const universityName = sanitizeText(
      payload.university_name ?? payload.university,
    );
    const focalPersonName = sanitizeText(
      payload.focal_person_name ?? payload.name,
    );
    const designation = sanitizeText(payload.designation);
    const officialEmail = sanitizeText(
      payload.official_email ?? payload.email,
    ).toLowerCase();
    const phone = sanitizeText(payload.phone);
    const message = sanitizeText(payload.message ?? "");

    if (
      universityName.length < 2 ||
      universityName.length > 120 ||
      focalPersonName.length < 2 ||
      focalPersonName.length > 80 ||
      designation.length < 2 ||
      designation.length > 80 ||
      !isValidEmail(officialEmail) ||
      !isValidPhone(phone) ||
      message.length > 500
    ) {
      return new Response(
        JSON.stringify({
          error:
            "Please check the form fields and ensure all required details are valid.",
        }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
    if (!supabaseUrl || !serviceRoleKey) {
      return new Response(
        JSON.stringify({ error: "Service temporarily unavailable." }),
        {
          status: 503,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    // 4. Hash client IP with SHA-256 (never store raw IP)
    const forwardedFor =
      req.headers.get("x-forwarded-for")?.split(",")[0]?.trim() ||
      req.headers.get("cf-connecting-ip") ||
      "unknown-ip";
    const ipHash = await sha256Hex(`campusnav-req:${forwardedFor}`);

    // 5. Rate limit per hashed IP: max 3 requests per hour -> 429
    const oneHourAgo = new Date(Date.now() - 60 * 60 * 1000).toISOString();
    const { count: ipCount } = await supabase
      .from("admin_access_requests")
      .select("id", { count: "exact", head: true })
      .eq("ip_hash", ipHash)
      .gte("created_at", oneHourAgo);

    if ((ipCount ?? 0) >= 3) {
      return new Response(
        JSON.stringify({
          error: "Too many requests from this network. Please try again later.",
        }),
        {
          status: 429,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    // 6. Rate limit per email: 1 per 24h -> return identical generic message (prevent account enumeration)
    const oneDayAgo = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
    const { count: emailCount } = await supabase
      .from("admin_access_requests")
      .select("id", { count: "exact", head: true })
      .ilike("official_email", officialEmail)
      .gte("created_at", oneDayAgo);

    if ((emailCount ?? 0) >= 1) {
      return new Response(
        JSON.stringify({ ok: true, message: GENERIC_SUCCESS_MESSAGE }),
        {
          status: 200,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    // 7. Insert request (never creates an auth user or modifies roles)
    const { error: insertErr } = await supabase
      .from("admin_access_requests")
      .insert({
        university_name: universityName,
        focal_person_name: focalPersonName,
        designation,
        official_email: officialEmail,
        phone,
        message: message.length > 0 ? message : null,
        status: "new",
        ip_hash: ipHash,
      });

    if (insertErr) {
      return new Response(
        JSON.stringify({
          error: "Could not submit request right now. Please try again later.",
        }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }

    return new Response(
      JSON.stringify({ ok: true, message: GENERIC_SUCCESS_MESSAGE }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  } catch {
    return new Response(
      JSON.stringify({
        error: "Could not submit request right now. Please try again later.",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  }
});
