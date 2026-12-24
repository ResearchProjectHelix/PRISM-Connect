# PRISM Connect web push setup

This adds real web-push delivery for imaging uploads and new blood results. Push text is generic and contains no patient name, MRN, result, or scan details. The Edge Function resolves active profiles for the patient's organisation and organisations granted shared access, then sends only to their saved subscriptions.

## Configure a VAPID key pair

From `artifacts/mobile-web`, run `npx web-push generate-vapid-keys`. Keep the private key out of the web app and Git. Copy `supabase/.env.example` to `supabase/.env.push` and fill in the generated public and private keys, a real operator contact in `VAPID_SUBJECT`, and a long random `PUSH_WEBHOOK_SECRET`.

Set `VITE_VAPID_PUBLIC_KEY` to the public key in the web host's build environment and in `artifacts/mobile-web/.env.local` for local development. Do not copy the private key there. Leave `VITE_PUSH_DELIVERY_ENABLED=false` until the function and database webhooks are set up.

## Deploy the sender

Install the Supabase CLI, sign in, and link this folder to the correct PRISM project. Then deploy the function and its server-only secrets:

```powershell
supabase login
supabase link --project-ref <your-project-ref>
supabase functions deploy prism-push --no-verify-jwt
supabase secrets set --env-file supabase/.env.push
```

The function validates `x-prism-push-secret` itself. Its service-role key is read only inside Supabase Edge Functions; it is never used in the mobile web app. Do not paste private keys or the webhook secret into chat or commit them.

## Create database webhooks

In the linked Supabase project, apply `migrations/202612230001_push_subscriptions.sql` if `public.push_subscriptions` does not already exist. Then create two Database Webhooks, each as an HTTP `POST` to:

```text
https://<your-project-ref>.supabase.co/functions/v1/prism-push
```

Add this header to each webhook:

```text
x-prism-push-secret: <the same PUSH_WEBHOOK_SECRET stored in Supabase Edge Function secrets>
```

Create these webhook events:

- `public.documents` — `INSERT`. The function ignores non-imaging document categories.
- `public.blood_tests` — `INSERT`.

After both are deployed and verified, set `VITE_PUSH_DELIVERY_ENABLED=true` in the web app's build environment and restart `npm run dev` locally. The Alerts page then shows an in-app opt-in prompt after sign-in. The OS permission dialog opens only when the user taps **Enable notifications**, as required by browser and iOS Home Screen web-app rules.

On iPhone, install PRISM Connect on the Home Screen and use iOS/iPadOS 16.4 or later. Native APNs delivery is separate and is not included in this web-push setup.
