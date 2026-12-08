# Out of Scope — Essentials, Business Accounts & Second-hand Marketplace

**Decision (8 December 2026):** the first release covers **tenants, leaseholders, and room advertising** only — leaseholders advertising a room for rent and people posting that they're looking for a room. Everything below was removed from the app before launch and will be integrated later.

---

## Launch scope

| In | Out (this document) |
|---|---|
| Leaseholder and tenant accounts | Business accounts |
| House management (rent, bills, cleaning, chat, …) | Essentials — local services board |
| Room marketplace: *room available* / *room wanted*, applications, inspections, per-listing chat | Second-hand marketplace — buying and selling goods |

---

## 1. Essentials (local services board)

**What it was**: a services board where anyone could post a local service or side-hustle (cleaning, repairs, lessons…) by category. Users could message the poster, request a booking (one-off or recurring), favourite providers, leave reviews in both directions, and get "time to rebook" reminders for recurring bookings. It had its own bottom-nav tab.

**Removed**:
- Screens: `essentials.dart`, `essential_detail.dart`, `essential_thread.dart`, `essential_booking.dart`, `essential_bookings.dart`, `favorites.dart` (Favorite contacts), `widgets/category_prefs_sheet.dart`, `widgets/listing_review_section.dart`.
- Models: `EssentialListing`, `EssentialBooking`, `ListingReview`; `NotificationPrefs.essentialServices`; app state `essentials`, `essentialBookings`, `listingReviews`, `essentialCategoryPrefs`.
- Firestore collections and their sync: `essentials`, `essentialBookings`, `listingReviews`.
- Recurring-service reminders in `notification_service.dart` and the matching settings toggles.
- Essentials demo data in `seed.dart`.

## 2. Business accounts

**What it was**: a third sign-up role (`role: 'business'`, with a `businessName`) for sellers. Business accounts had no house features — just the Essentials board, a "Post" button, and a dashboard with per-listing views/inquiries analytics.

**Removed**:
- The "Business" option and business-name field at sign-up; business routing in `router.dart`; the business bottom bar and profile sheet in `app_shell.dart`.
- `business_dashboard.dart` and `listing_analytics.dart`.
- `User.businessName` / `User.isBusiness`; demo business user Sam Nguyen.
- Firestore rules no longer allow creating a user with `role: 'business'` (`firestore.rules` and `firestore.rules.proposed`).

## 3. Second-hand marketplace (goods)

**What it was**: buying and selling used goods between users (furniture, appliances…), with its own listing detail and buyer/seller chat.

**Removed earlier**, in commit `27d36a3` ("remove Marketplace"): `marketplace.dart`, `marketplace_thread.dart`, `goods_detail.dart`, the `GoodsListing` model and its seed data.

---

## Where to restore the code from

| Feature | Last version in git |
|---|---|
| Essentials + business accounts | commit `8292c58` (the last commit before they were removed) |
| Second-hand marketplace | commit `ad9eed2` (parent of `27d36a3`) |

Example: `git show 8292c58:frontend_app/lib/screens/essentials.dart`

[`essentials-snapshot/`](essentials-snapshot/) holds three files that were **never committed** in their latest form, copied here just before removal so that work isn't lost:
- `essentials.dart`, `essential_detail.dart` — uncommitted edits made on top of `8292c58`.
- `favorites.dart` — the Favorite contacts screen, which was never committed at all.

These are reference copies only; they sit outside `frontend_app/lib` and are not compiled.

---

## Checklist for reintegrating later

- **Privacy & legal**: the privacy policy (`frontend_web/src/pages/Privacy.jsx` and `frontend_app/lib/screens/legal.dart`), support and account-deletion pages were rewritten for the rooms-only scope. Add back business accounts, services, bookings and reviews — and update the App Store / Google Play data-safety answers to match.
- **Firestore rules**: re-add `essentials`, `listingReviews` (owner-writes) and `essentialBookings` (participant-scoped, no delete) to the per-record rules, re-allow `'business'` in the `users` create rule, and restore the matching emulator tests in `backend/test/` (the rules tests went from 12 to 10).
- **Sync**: re-add the three `_GlobalColl` entries in `HomiesState._globalSpecs()`.
- **Moderation**: reviews and public service/goods listings need report and takedown handling before they go live — the room marketplace's support-email process won't scale to them.
- **Payments**: if bookings or goods sales ever take money in-app, they need a payment integration — see [monetization-plan.md](monetization-plan.md).
- **Navigation**: Essentials was the third bottom-nav tab; the bar is currently Home / Finance.
