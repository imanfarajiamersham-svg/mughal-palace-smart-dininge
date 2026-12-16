# Mughal Palace Smart Dining — First working prototype

A mobile-first React/Vite prototype for Mughal Palace Amersham. Includes customer-facing Home, Menu, AI assistant demo, Join, Rewards, Account and a local Admin demo.

## Run locally

Requirements: Node.js 20+ and npm.

```bash
npm install
npm run dev
```

Open the local URL printed by Vite (normally http://localhost:5173).

To build the static frontend:

```bash
npm run build
npm run preview
```

## Demo behaviour and limitations

- The demo uses browser `localStorage`; it is not a real multi-user database.
- Demo contact verification code is `123456`. No email or SMS is sent.
- The AI assistant uses fixed demonstration responses. It is not connected to OpenAI.
- The loyalty screen can simulate staff-verified stamps locally. It does not verify a real till receipt and must not be used to award live rewards.
- The admin screen is not production-authenticated. Do not put real customer information into it.
- Sample dish names, descriptions and prices are seeded from publicly indexed menu information, not a restaurant-approved current export. Confirm all menu content and prices with Mughal Palace before launch.
- Food images are represented by designed placeholder artwork. Add restaurant-owned/approved food photographs before launch.

## Confirmed business rules

1. Each qualifying main course purchased earns one stamp.
2. Nine stamps unlock one free qualifying main course.
3. Reward voucher expires 90 days after issue.
4. Reward value is capped at a maximum amount set by the owner in the production loyalty rules.
5. Customer signs in using either verified email magic link or verified mobile OTP.
6. Stamps are awarded only after staff/POS verification, never for scanning a QR code.

## Before production

1. Create a Supabase project and review `supabase/migrations/001_initial_schema.sql` with the backend developer.
2. Add tested RLS policies for customer ownership and staff roles. The migration intentionally does not add customer/staff write policies or reward transaction functions.
3. Implement email magic-link and phone OTP with Supabase Auth; verify both flows and prevent duplicate accounts.
4. Implement server-side, atomic purchase verification and stamp awarding. Require unique receipt/POS transaction references and reversal support.
5. Implement voucher issue/redemption in a database transaction; enforce unique voucher redemption and expiry server-side.
6. Set the owner-approved reward maximum value in pence and define the eligible main-course menu category/items.
7. Import the current approved menu export from Flipdish/restaurant records. Do not treat third-party menu prices as authoritative.
8. Verify all ingredients, allergen declarations, dietary claims, and AI knowledge with the restaurant manager/chef.
9. Connect OpenAI through a server-only API route with retrieval restricted to approved, current menu data. AI must not guess allergen safety.
10. Add email/SMS provider, privacy notices, consent records, retention/deletion workflows, monitoring, backups and production logging.
11. Configure the custom domain and HTTPS, test on iOS Safari/Android Chrome, and complete acceptance tests.

## Suggested deployment

- Frontend: Vercel or equivalent static hosting.
- Backend/database/auth/storage: Supabase.
- AI: OpenAI API called from a server-side endpoint.
- Domain: `app.mughalpalaceamersham.co.uk` (subject to DNS access).

## Production security requirements

- Never put `SUPABASE_SERVICE_ROLE_KEY`, `OPENAI_API_KEY`, email or SMS secrets in browser code.
- Enforce RLS on all customer data.
- Use server-side authorization for staff/admin actions.
- Make loyalty ledger entries immutable; correct mistakes with reversals.
- Use idempotency/unique constraints for purchase verification and voucher redemption.
- Do not launch the AI until menu/allergen content has been approved.
