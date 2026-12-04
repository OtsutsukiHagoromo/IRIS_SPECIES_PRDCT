# Trip Split

A shared expense tab for a group trip (like Splitwise), as a single static web page.
Everyone opens the same link on their own phone, picks their name, and adds expenses.

- Split **equally**, by **shares** (2:3, 2:2:1 …), by **exact amounts** or by **%**; several payers per expense.
- Several currencies (e.g. INR + THB); balances are kept per currency, with an optional
  "All in INR" view using rates you set.
- **Settle up** shows the fewest payments; "Mark paid" records them.
- **Activity** log of every add / edit / delete, and a **Deleted** tab to restore anything.

## How money is kept safe

- All amounts are stored as whole paise/satang (integers) – no floating-point rounding.
- Splits use the same integer algorithm in the browser and in the database; the page
  compares its balances with the server's and shows "balances verified by server ✓".
- The database validates every expense (payers and exact amounts must add up, % must be 100,
  only known people and currencies).
- Each expense has a version. If two people edit the same expense at once, the second save is
  refused and shown under "Needs your attention" – nothing is silently overwritten.
- Changes are written to the phone first and synced in order; if the connection drops they
  sync automatically later, and a retried save is never applied twice.
- Deleting is a soft delete; every change is in the audit log.

## Pieces

- `index.html` – the whole app (no build step). Host it on any static host (deployed on Vercel).
- `supabase/001_trip_split.sql` – database schema and functions, in a private `trip_split`
  schema. The page only calls the `public.ts_*` functions, each of which needs the trip's
  secret key (the part after `#` in the trip link).

Anyone with a trip's link can view and edit that trip, so share it only with the group.
Opening the page without a `#key` lets you start a new trip.
