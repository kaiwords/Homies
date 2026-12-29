import { APP_NAME, CONTACT_EMAIL, OPERATOR_NAME, OPERATOR_LOCATION, GOVERNING_LAW } from './site.js'

// Privacy policy and terms: [heading, paragraphs]. A paragraph starting with
// '- ' is a bullet. The app shows the same text (frontend_app/lib/screens/
// legal.dart), so change both together. Starting draft: have it reviewed for
// the Privacy Act 1988 (Cth) before launch.
export const PRIVACY = [
  [`Overview`, [
    `${APP_NAME} is a mobile app that helps share houses across Australia manage rent, bills, chores, messages and room listings. It is run by ${OPERATOR_NAME} ("we", "us"). This policy explains what we collect, how we use it, who can see it and how to have it deleted.`,
  ]],
  [`Information we collect`, [
    `We collect what you enter in the app, what you choose to upload, and a small amount created when you use it:`,
    `- Account details: your name, email address, password (handled by Google Firebase, so we never see it), account type and optional phone number.`,
    `- Your profile: lifestyle answers about smoking, alcohol, recreational drugs, relationship status, pets, diet, occupation, daily routine, guests and cleanliness, plus anything you write about yourself. Some answers can be sensitive. Diet, for example, can suggest a religion. Give these answers only if you agree to us holding and sharing them as described here.`,
    `- Emergency contact: the name, relationship and phone number of someone you choose. Ask them first.`,
    `- Identity and payment documents: a photo or PDF of an ID document, and proof of bond, advance rent or bill payments, when you upload them for your house.`,
    `- Lease checks: if you are a leaseholder who asks to be verified, your lease agreement, name, phone number and email.`,
    `- House records: the address and lease details, rent, bond, bills, spending, payment records, chores, house rules, events, bookings, maintenance contacts, condition checks, complaints, reviews and notices. We record payments you mark as made. We do not process payments or ask for card details.`,
    `- Messages and media: chat messages, polls, photos, videos, voice messages and files you send.`,
    `- Listings: room and housemate ads, applications, messages about them and inspection requests.`,
    `- Invitations: the email address or phone number of a person you invite.`,
    `- Reports and blocks: when you report a post, message or person to us, we keep who reported whom, the reason, any details you add, a copy of the reported text and the time. The list of people you block is kept on your account. Blocking someone also sends us a report.`,
    `- Technical data: a user ID, dates and times of activity, and the connection data, such as IP address, that Google Firebase processes to run and protect the service.`,
    `We do not use advertising or analytics tools, and we do not collect your device's location or contact list.`,
  ]],
  [`Device permissions`, [
    `${APP_NAME} asks for your camera, photos or microphone only when you add a photo or video or record a voice message. Reminders are scheduled on your phone. You can change these permissions in your device settings.`,
  ]],
  [`How we use your information`, [
    `- To create your account and sign you in.`,
    `- To run the features you use and sync them between housemates and devices.`,
    `- To pass your application to the person who posted a listing.`,
    `- To check leases that leaseholders send us for verification.`,
    `- To show leaseholders a summary of each tenant's chores, bills, complaints and events.`,
    `- To review reports, remove content and act on accounts that break our terms. The app also checks posts, messages and profile text for abusive words on your phone before they are sent.`,
    `- To answer you, keep the service secure and meet legal obligations.`,
    `We do not sell your personal information or use it for advertising.`,
  ]],
  [`Who can see your information`, [
    `- Your leaseholder: your full profile, contact details, and the ID and payment documents you submit for approval.`,
    `- Your housemates: shared house records, group chat and your emergency contact. They also see your phone number, email address and lifestyle answers unless you turn those off in your profile.`,
    `- People you apply to: when you apply for a room, the person who posted it receives your lifestyle answers, including the recreational drugs answer, your emergency contact, and the contact details you tick.`,
    `- Other signed-in users: any listing you post. People outside your house can open your profile only if you turn that on. It shows your name, role and lifestyle answers, but not the recreational drugs answer, contact details, emergency contact or documents.`,
    `- Our administrators: account details, lease documents sent for verification, reports sent to us, and other records when needed to help you, keep the service secure or meet the law. Your house does not see reports you send to us, and the person you report or block is not told.`,
    `- Google: Google Firebase stores and processes data for us under Google's data protection terms.`,
    `- Authorities: when the law requires it.`,
  ]],
  [`How house records are shared`, [
    `A house's records are kept together and synced to the phone of every member. That includes direct messages between housemates, personal spending entries, calendar notes, profile answers, and links to ID and payment documents. The app shows each of these only to the people it is meant for, but they are not separately locked from other members of the house. Privacy switches in your profile, and the option to file a house complaint or review anonymously, hide details on screen only. The house record still holds them, including who filed the complaint or review.`,
    `Uploaded files are stored at long, hard-to-guess web addresses. Anyone who is given a file's address can open it.`,
  ]],
  [`Where your data is stored`, [
    `Your data is stored with Google Firebase on Google Cloud. Some of it is processed in the United States, and it may be processed in other countries where Google operates. Data is encrypted in transit and at rest. A copy of your house's records is also kept on your phone so the app works offline.`,
  ]],
  [`Keeping and deleting your data`, [
    `We keep your information while your account is open. You can delete your account at any time in Settings, under Delete account. That deletes your login, account record, public profile, entry in your house's member list, room posts, applications, inspection requests, the messages you sent, your personal spending entries and calendar notes, and the files you uploaded.`,
    `Some records stay because other people rely on them: shared bills and payments, chores, complaints, notices and other house records that mention you, and reports sent to us. To ask us to delete or anonymise these, or if you think something was missed, email ${CONTACT_EMAIL}. We will reply within 30 days, and will keep a record only where the law allows or requires it.`,
  ]],
  [`Your choices and rights`, [
    `- See and correct your profile in the app.`,
    `- Choose what housemates and people outside your house can see, in your profile.`,
    `- Turn reminders on or off in Settings.`,
    `- Withdraw your consent, or ask for a copy, correction or deletion of your information, by emailing ${CONTACT_EMAIL}. We aim to reply within 30 days.`,
    `If you have a privacy complaint, email us first so we can look into it. If you are not satisfied, you can contact the Office of the Australian Information Commissioner at oaic.gov.au.`,
  ]],
  [`Children`, [
    `${APP_NAME} is for adults and is not directed at children.`,
  ]],
  [`Changes to this policy`, [
    `We will update this page and its date when our practices change, and tell you about significant changes.`,
  ]],
  [`Contact`, [
    `${OPERATOR_NAME}, based in ${OPERATOR_LOCATION}. Email ${CONTACT_EMAIL}.`,
  ]],
]

export const TERMS = [
  [`Using ${APP_NAME}`, [
    `These terms are an agreement between you and ${OPERATOR_NAME}, who runs ${APP_NAME}. By using the app you agree to them. You must be 18 or over. Keep your login secure and your details accurate.`,
  ]],
  [`Acceptable use`, [
    `We have no tolerance for objectionable content or abusive users. Do not:`,
    `- harass, threaten, bully or discriminate against anyone.`,
    `- post content that is unlawful, sexually explicit, hateful, violent, misleading or infringing.`,
    `- post fake listings, impersonate anyone or try to scam people.`,
    `- share another person's details or documents without permission.`,
    `- disrupt the service or try to access data that is not yours.`,
    `You can report a post, message or person in the app, or email ${CONTACT_EMAIL}. We review reports within 24 hours. We may remove content and suspend or close accounts that break these terms. You can also block someone, which hides their posts and messages from you.`,
  ]],
  [`Your content`, [
    `You keep ownership of what you add. You give us permission to store, display and share it as needed to run the app, as described in the Privacy Policy.`,
  ]],
  [`Rent, bills and bond`, [
    `${APP_NAME} keeps records and does the sums. It does not hold or move money, lodge bonds or give legal, financial or tax advice. Check amounts and bank details with the person you are paying, and follow the tenancy laws where you live.`,
  ]],
  [`Listings and other people`, [
    `Listings, reviews and profiles come from users. We do not guarantee that they are accurate. A verified lease means we looked at a document the leaseholder sent us. It is not a guarantee about the person or property. Inspect a room and confirm who you are dealing with before you pay.`,
  ]],
  [`Availability and liability`, [
    `We provide the app as it is and may change or stop features. To the extent the law allows, we are not responsible for losses caused by other users or by relying on records in the app. Nothing in these terms limits rights you have under the Australian Consumer Law.`,
  ]],
  [`Ending your use`, [
    `You can stop using ${APP_NAME} and delete your account at any time in Settings.`,
  ]],
  [`Governing law`, [
    `The laws of ${GOVERNING_LAW} apply to these terms. This does not take away any consumer or tenancy rights you have in the state or territory where you live.`,
  ]],
  [`Contact`, [
    `${OPERATOR_NAME}. Email ${CONTACT_EMAIL}.`,
  ]],
]
