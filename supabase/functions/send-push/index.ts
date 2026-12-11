// Supabase Edge Function: send-push
// Triggered via a Supabase Database Webhook on INSERT into `public.notifications`.
// Sends background remote push notifications to offline/terminated devices using
// FCM HTTP v1 (requires FCM_PROJECT_ID and FCM_ACCESS_TOKEN or service account).
//
// Deploy:
//   supabase functions deploy send-push
//   supabase secrets set FCM_PROJECT_ID=your-firebase-project-id FCM_SERVER_BEARER=...

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

interface NotificationRecord {
  id: string;
  recipient_id: string;
  type: string;
  title: string;
  body: string;
  reference_id?: string | null;
}

Deno.serve(async (req) => {
  try {
    const payload = await req.json();
    const record: NotificationRecord | undefined = payload?.record;
    if (!record?.recipient_id) {
      return new Response(JSON.stringify({ ok: false, reason: 'Missing record' }), {
        status: 400,
        headers: { 'Content-Type': 'application/json' },
      });
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const fcmProjectId = Deno.env.get('FCM_PROJECT_ID');
    const fcmBearer = Deno.env.get('FCM_SERVER_BEARER');

    const supabase = createClient(supabaseUrl, serviceRoleKey);
    const { data: tokens, error } = await supabase
      .from('device_tokens')
      .select('token, platform')
      .eq('user_id', record.recipient_id);

    if (error) {
      throw error;
    }

    if (!tokens || tokens.length === 0 || !fcmProjectId || !fcmBearer) {
      return new Response(
        JSON.stringify({
          ok: true,
          delivered: 0,
          note: 'No device tokens or FCM credentials configured yet',
        }),
        { headers: { 'Content-Type': 'application/json' } },
      );
    }

    let delivered = 0;
    for (const row of tokens) {
      const res = await fetch(
        `https://fcm.googleapis.com/v1/projects/${fcmProjectId}/messages:send`,
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${fcmBearer}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            message: {
              token: row.token,
              notification: {
                title: record.title,
                body: record.body,
              },
              data: {
                id: record.id,
                type: record.type,
                reference_id: record.reference_id ?? '',
              },
              android: {
                priority: 'high',
                notification: {
                  channel_id: 'teampulse_chat',
                  sound: 'default',
                },
              },
            },
          }),
        },
      );
      if (res.ok) delivered++;
    }

    return new Response(JSON.stringify({ ok: true, delivered }), {
      headers: { 'Content-Type': 'application/json' },
    });
  } catch (err) {
    return new Response(
      JSON.stringify({ ok: false, error: String(err) }),
      { status: 500, headers: { 'Content-Type': 'application/json' } },
    );
  }
});
