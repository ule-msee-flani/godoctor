// livekit-token: a short-lived pass into a consultation's video call.
//
// The room is named after the consultation. Only its patient, its doctor
// and family members who joined the session (audio only) get a pass, and
// only while the consultation is live.
//
// Secrets (Dashboard -> Edge Functions -> Secrets):
//   LIVEKIT_URL         wss://<project>.livekit.cloud
//   LIVEKIT_API_KEY     the LiveKit project's API key
//   LIVEKIT_API_SECRET  its secret: only ever here, never in the app or repo
//
// Without them the function answers 503 not_configured and the app keeps
// its preview call screen.

import { createClient } from 'npm:@supabase/supabase-js@2';

const URL = Deno.env.get('SUPABASE_URL')!;
const ANON = Deno.env.get('SUPABASE_ANON_KEY')!;
const SERVICE = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const LIVEKIT_URL = Deno.env.get('LIVEKIT_URL') ?? '';
const LIVEKIT_KEY = Deno.env.get('LIVEKIT_API_KEY') ?? '';
const LIVEKIT_SECRET = Deno.env.get('LIVEKIT_API_SECRET') ?? '';

/** How long the pass works for joining. Once in, LiveKit renews it itself. */
const TTL_SECONDS = 2 * 60 * 60;

/** Consultation states in which the call can run. */
const LIVE = ['matched', 'in_progress'];

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, 'Content-Type': 'application/json' },
  });

const encoder = new TextEncoder();

const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes))
    .replace(/\+/g, '-')
    .replace(/\//g, '_')
    .replace(/=+$/, '');

/** A LiveKit access token: a JWT signed with HS256 and the API secret. */
async function sign(claims: Record<string, unknown>): Promise<string> {
  const header = base64url(encoder.encode(JSON.stringify({ alg: 'HS256', typ: 'JWT' })));
  const body = base64url(encoder.encode(JSON.stringify(claims)));
  const key = await crypto.subtle.importKey(
    'raw',
    encoder.encode(LIVEKIT_SECRET),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign('HMAC', key, encoder.encode(`${header}.${body}`));
  return `${header}.${body}.${base64url(new Uint8Array(signature))}`;
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  if (req.method !== 'POST') return json(405, { error: 'POST only' });
  if (!LIVEKIT_URL || !LIVEKIT_KEY || !LIVEKIT_SECRET) {
    return json(503, { error: 'not_configured' });
  }

  const token = (req.headers.get('Authorization') ?? '').replace(/^Bearer\s+/i, '');
  if (!token) return json(401, { error: 'Sign in first.' });
  const asCaller = createClient(URL, ANON, {
    global: { headers: { Authorization: `Bearer ${token}` } },
    auth: { persistSession: false },
  });
  const { data: who, error: whoError } = await asCaller.auth.getUser(token);
  if (whoError || !who.user) return json(401, { error: 'Your session has ended. Sign in again.' });
  const me = who.user.id;

  let consultationId = '';
  try {
    const body = await req.json();
    consultationId = typeof body?.consultation_id === 'string' ? body.consultation_id : '';
  } catch {
    // Handled below.
  }
  if (!UUID.test(consultationId)) return json(400, { error: 'Invalid request.' });

  const admin = createClient(URL, SERVICE, { auth: { persistSession: false } });
  const { data: c } = await admin
    .from('consultations')
    .select('id, patient_id, doctor_id, status')
    .eq('id', consultationId)
    .maybeSingle();
  if (!c) return json(404, { error: 'This consultation was not found.' });

  let role: 'patient' | 'doctor' | 'family' | null = null;
  if (c.patient_id === me) role = 'patient';
  else if (c.doctor_id === me) role = 'doctor';
  else {
    const { data: guest } = await admin
      .from('consultation_participants')
      .select('status')
      .eq('consultation_id', consultationId)
      .eq('user_id', me)
      .maybeSingle();
    if (guest?.status === 'joined') role = 'family';
  }
  if (!role) return json(403, { error: 'You are not part of this consultation.' });
  if (!LIVE.includes(c.status)) return json(409, { error: 'This consultation is not live.' });

  const { data: profile } = await admin
    .from(role === 'doctor' ? 'doctor_profiles' : 'patient_profiles')
    .select('name')
    .eq('user_id', me)
    .maybeSingle();

  const now = Math.floor(Date.now() / 1000);
  const pass = await sign({
    iss: LIVEKIT_KEY,
    sub: me,
    name: (profile?.name ?? '').slice(0, 80),
    metadata: JSON.stringify({ role }),
    nbf: now - 10,
    exp: now + TTL_SECONDS,
    video: {
      room: consultationId,
      roomJoin: true,
      canSubscribe: true,
      canPublish: true,
      canPublishData: false,
      // Family members listen in and may speak; they don't show video.
      canPublishSources: role === 'family' ? ['microphone'] : ['camera', 'microphone'],
      canUpdateOwnMetadata: false,
    },
  });

  return json(200, { url: LIVEKIT_URL, token: pass, role });
});
