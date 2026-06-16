import { serve } from 'https://deno.land/std@0.168.0/http/server.ts'
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const serviceAccount = JSON.parse(Deno.env.get('FIREBASE_SERVICE_ACCOUNT')!)
const supabaseUrl = Deno.env.get('SB_URL')!
const supabaseKey = Deno.env.get('SB_SERVICE_ROLE_KEY')!

async function getAccessToken(): Promise<string> {
  const now = Math.floor(Date.now() / 1000)
  const payload = {
    iss: serviceAccount.client_email,
    sub: serviceAccount.client_email,
    aud: 'https://oauth2.googleapis.com/token',
    iat: now,
    exp: now + 3600,
    scope: 'https://www.googleapis.com/auth/firebase.messaging',
  }
  const header = { alg: 'RS256', typ: 'JWT' }
  const encoder = new TextEncoder()
  const headerB64 = btoa(JSON.stringify(header)).replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_')
  const payloadB64 = btoa(JSON.stringify(payload)).replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_')
  const signingInput = `${headerB64}.${payloadB64}`
  const privateKey = await crypto.subtle.importKey(
    'pkcs8', pemToArrayBuffer(serviceAccount.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign'])
  const signature = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', privateKey, encoder.encode(signingInput))
  const signatureB64 = btoa(String.fromCharCode(...new Uint8Array(signature)))
    .replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_')
  const jwt = `${signingInput}.${signatureB64}`
  const tokenResponse = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: `grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer&assertion=${jwt}`,
  })
  const tokenData = await tokenResponse.json()
  return tokenData.access_token
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const base64 = pem.replace(/-----BEGIN PRIVATE KEY-----/, '').replace(/-----END PRIVATE KEY-----/, '').replace(/\n/g, '')
  const binary = atob(base64)
  const buffer = new ArrayBuffer(binary.length)
  const view = new Uint8Array(buffer)
  for (let i = 0; i < binary.length; i++) view[i] = binary.charCodeAt(i)
  return buffer
}

serve(async (req) => {
  try {
    const supabase = createClient(supabaseUrl, supabaseKey)

    // --- Authorization: only admins may send notifications ---
    // Every legitimate caller (claim/listing approval, announcements) is an admin
    // action. Verify the caller's JWT and role before doing anything, so this
    // function can't be used to spam/spoof notifications.
    const jwt = (req.headers.get('Authorization') ?? '').replace('Bearer ', '').trim()
    const { data: userData, error: userErr } = await supabase.auth.getUser(jwt)
    if (userErr || !userData?.user) {
      return new Response(JSON.stringify({ error: 'unauthorized' }),
        { status: 401, headers: { 'Content-Type': 'application/json' } })
    }
    const { data: caller } = await supabase
      .from('profiles').select('role').eq('id', userData.user.id).single()
    if (!caller || caller.role !== 'admin') {
      return new Response(JSON.stringify({ error: 'forbidden: admin only' }),
        { status: 403, headers: { 'Content-Type': 'application/json' } })
    }

    const { tokens, title, body, type, userIds, placeId, eventId } = await req.json()

    // Save to notifications table
    if (userIds && userIds.length > 0) {
      const notifs = userIds.map((uid: string) => ({
        user_id: uid,
        title,
        body,
        type: type ?? 'new_place',
        place_id: placeId ?? null,
        event_id: eventId ?? null,
      }))
      const { error: insertError } = await supabase.from('notifications').insert(notifs)
      // Fail loudly: a rejected insert (e.g. unknown enum `type`) must NOT look like
      // success. Returning here also skips the push so the two stay consistent.
      if (insertError) {
        return new Response(
          JSON.stringify({ error: `notifications insert failed: ${insertError.message}` }),
          { status: 500, headers: { 'Content-Type': 'application/json' } },
        )
      }
    }

    // Send FCM push notifications
    if (tokens && tokens.length > 0) {
      const accessToken = await getAccessToken()
      const projectId = serviceAccount.project_id
      await Promise.all(tokens.map(async (token: string) => {
        await fetch(
          `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
          {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
              'Authorization': `Bearer ${accessToken}`,
            },
            body: JSON.stringify({
              message: {
                token,
                notification: { title, body },
              },
            }),
          }
        )
      }))
    }

    return new Response(JSON.stringify({ success: true }), {
      headers: { 'Content-Type': 'application/json' },
    })
  } catch (e) {
    return new Response(JSON.stringify({ error: String(e) }), {
      status: 500, headers: { 'Content-Type': 'application/json' },
    })
  }
})