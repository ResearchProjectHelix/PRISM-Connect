import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2";

type WebhookPayload = {
  type?: string;
  table?: string;
  record?: Record<string, unknown>;
};

const allowedPushDomains = [
  "fcm.googleapis.com",
  "push.apple.com",
  "push.services.mozilla.com",
  "notify.windows.com",
  "wns.windows.com",
];

function safePushEndpoint(value: string): boolean {
  try {
    const url = new URL(value);
    return url.protocol === "https:" && allowedPushDomains.some(
      (domain) => url.hostname === domain || url.hostname.endsWith(`.${domain}`),
    );
  } catch {
    return false;
  }
}

function secretMatches(received: string | null, expected: string): boolean {
  if (!received || received.length !== expected.length) return false;
  let mismatch = 0;
  for (let index = 0; index < expected.length; index += 1) {
    mismatch |= received.charCodeAt(index) ^ expected.charCodeAt(index);
  }
  return mismatch === 0;
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return new Response("Method not allowed", { status: 405 });

  const webhookSecret = Deno.env.get("PUSH_WEBHOOK_SECRET");
  if (!webhookSecret || !secretMatches(request.headers.get("x-prism-push-secret"), webhookSecret)) {
    return new Response("Unauthorized", { status: 401 });
  }

  const supabaseURL = Deno.env.get("SUPABASE_URL");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const vapidPublicKey = Deno.env.get("VAPID_PUBLIC_KEY");
  const vapidPrivateKey = Deno.env.get("VAPID_PRIVATE_KEY");
  const vapidSubject = Deno.env.get("VAPID_SUBJECT");
  if (!supabaseURL || !serviceRoleKey || !vapidPublicKey || !vapidPrivateKey || !vapidSubject) {
    return Response.json({ error: "Push delivery is not configured." }, { status: 503 });
  }

  let payload: WebhookPayload;
  try {
    payload = await request.json();
  } catch {
    return Response.json({ error: "Invalid webhook payload." }, { status: 400 });
  }

  if (payload.type !== "INSERT" || !payload.record) return Response.json({ ignored: true });
  const record = payload.record;
  const patientID = typeof record.patient_id === "string" ? record.patient_id : null;
  const isImagingUpload = payload.table === "documents" && record.category === "Imaging";
  const isBloodResult = payload.table === "blood_tests";
  if (!patientID || (!isImagingUpload && !isBloodResult)) return Response.json({ ignored: true });

  const admin = createClient(supabaseURL, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: patient, error: patientError } = await admin
    .from("patients").select("hospital_id").eq("id", patientID).maybeSingle();
  if (patientError) return Response.json({ error: "Could not resolve notification recipients." }, { status: 500 });
  if (!patient?.hospital_id) return Response.json({ sent: 0 });

  const { data: sharedRows, error: sharedError } = await admin
    .from("patient_shared_access").select("granted_to_org_id").eq("patient_id", patientID);
  if (sharedError) return Response.json({ error: "Could not resolve notification recipients." }, { status: 500 });
  const organizationIDs = [...new Set([
    patient.hospital_id,
    ...(sharedRows ?? []).map((row) => row.granted_to_org_id).filter((value): value is string => typeof value === "string"),
  ])];

  const { data: profiles, error: profilesError } = await admin
    .from("user_profiles").select("id").in("organization_id", organizationIDs).eq("is_active", true);
  if (profilesError) return Response.json({ error: "Could not resolve notification recipients." }, { status: 500 });
  const userIDs = [...new Set((profiles ?? []).map((profile) => profile.id))];
  if (userIDs.length === 0) return Response.json({ sent: 0 });

  const { data: subscriptions, error: subscriptionsError } = await admin
    .from("push_subscriptions").select("endpoint,p256dh,auth_key").in("user_id", userIDs);
  if (subscriptionsError) return Response.json({ error: "Could not load notification subscriptions." }, { status: 500 });
  if (!subscriptions?.length) return Response.json({ sent: 0 });

  webpush.setVapidDetails(vapidSubject, vapidPublicKey, vapidPrivateKey);
  const notification = JSON.stringify({
    title: "PRISM Connect",
    body: "New activity is available. Sign in to review PRISM Connect.",
    url: "/patients",
  });
  let sent = 0;
  await Promise.all(subscriptions.map(async (subscription) => {
    if (!safePushEndpoint(subscription.endpoint)) return;
    try {
      await webpush.sendNotification({
        endpoint: subscription.endpoint,
        keys: { p256dh: subscription.p256dh, auth: subscription.auth_key },
      }, notification, { TTL: 3600 });
      sent += 1;
    } catch (error) {
      const status = typeof error === "object" && error !== null && "statusCode" in error
        ? Number(error.statusCode)
        : 0;
      if (status === 404 || status === 410) {
        await admin.from("push_subscriptions").delete().eq("endpoint", subscription.endpoint);
      }
    }
  }));

  return Response.json({ sent });
});
