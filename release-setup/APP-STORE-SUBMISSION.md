# Submitting Leasely to the App Store

Checked 29 December 2026. App: `com.leasely.mobile`, version 1.0.0.
Nothing has been sent to Apple yet. Steps 1 to 4 are done.

## Do these in order

1. **Done 29 December 2026:** the privacy, terms, support and account deletion pages
   are at https://homies-silk.vercel.app, and the app links to them. When step 7 is
   done, publish the updated privacy policy that describes the new storage.
2. **Done 29 December 2026:** the reports rules (`backend/database/firestore.rules`)
   are live on `leasely-a11e4`.
3. **Done 29 December 2026:** the privacy rules (database and file storage) and the
   account-removal function are live on `leasely-a11e4`.
4. **Copy the private data: nothing to copy on 29 December 2026.** The three live
   houses held no private messages, spending, notes, documents or anonymous
   reports. If people use the old version before step 6, run
   `backend/scripts/split-private-house-data.js` again (no option shows counts,
   `--copy` copies). It needs a Firebase service account key;
   never put one in this folder, and delete it after step 7.
5. **Upload build 20261229.** It is built and signed (`frontend_app/build/ios/ipa`)
   but not uploaded. Build 20261227 has none of these changes.
6. **Everyone testing updates** to that version (update, do not reinstall).
7. **Remove the private data from the house records**, with `--clean`. This cannot
   be undone, so take a Firestore export first. An older app can no longer save
   to its house after this. The privacy problem is only fixed once this is done.
8. **Make sure an admin account exists** (`role: admin` on its `users` record).
   Sign in with it on a phone to see "Reports to review". Someone needs to look
   at least once a day, because the app promises a review within 24 hours.
9. **Create two review accounts** in the live app and fill them in: a leaseholder
   with a house, bills and chores, and a tenant in the same house. Add a room post
   from a third account, so Apple can try Report and Block.
10. **Fill in App Store Connect** (next section), choose the new build and submit.

## App Store Connect

| Section | What to enter |
|---|---|
| Screenshots | `images/screenshots/iphone-6.9-inch` and `images/screenshots/ipad-13-inch` |
| Age rating | Answer the questionnaire. Say yes to user-generated content and messaging. The app requires people to be 18 or older. |
| App Privacy | Must match the published privacy policy. |
| Shared Location, and Dating and Relationships declarations | Apple requires both by 12 January 2027. Leasely never asks for location, and it is for finding rooms and housemates, not dating. |
| Encryption | Already answered in the app: standard encryption only. |
| Sign-in required | Yes. Enter the review accounts from step 9. |

## Notes for the reviewer (paste into App Review Information)

> Leasely helps people who share a house manage bills, chores and rent, and find
> rooms or housemates. There are no purchases in the app.
>
> Two accounts are provided: a leaseholder with a house already set up, and a
> tenant in the same house.
>
> User-generated content:
> - Filter: offensive text is refused when posting, messaging or reviewing.
> - Report: use the ⋮ menu on any room post or person, or hold down a message.
>   Reports go to our team and are reviewed within 24 hours.
> - Block: in the same menus. Blocked people are listed in Settings > Blocked people.
> - Contact: Settings > Contact us.
> - Sign-up requires confirming you are 18 or older and agreeing to the Terms.
>
> Account deletion: Settings > Delete account. It deletes the account, posts,
> messages and uploaded files. Shared bills stay with the house.
>
> Location: the app never requests location. The usage text is present only
> because a file-picking library includes Apple's location framework.

## What was tested

On an iPhone 18 Pro and a 13-inch iPad simulator, with a local copy of the server:

- iPhone: reporting and blocking a post, unblocking, deleting an account, and the
  admin removing a reported message and closing the report.
- iPad: the admin report list, the sign-up form, the home screen, and the report
  and block options in house chat.

- House privacy, both devices: old data moved to its new place, then private
  messages both ways, a phone with an out-of-date saved copy, and account deletion.

121 app tests and 24 security rule tests pass.

**Not tested yet:** the admin's "Delete account" button on a report, a real
password reset email, a real phone, the release build running on a device, and the data move on
the live data.

## Where private house data is kept

Each house is one shared record that every member's phone downloads. Until step 7
is done, it still includes private data that the app only hides on screen.
Afterwards that data is kept apart:

| Data | Who can read it |
|---|---|
| Private messages between two housemates | Those two people |
| Personal spending and calendar notes | Only the owner |
| ID and payment documents, and hidden phone, email or lifestyle answers | The owner and their house's leaseholders |
| Who filed an anonymous complaint or review | Only the person who filed it |

Things to know:

- Anonymous complaints and reviews can no longer have a file attached, because a
  file's address shows who uploaded it.
- Emergency contacts, and phone, email and lifestyle answers a person chose to
  share, are still visible to the whole house, as before.
- Anyone signed in who has a file's full address can still open that file.
- Firebase project administrators can read all of it.
