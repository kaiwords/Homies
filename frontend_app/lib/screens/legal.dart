import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/ui_kit.dart';

// ─────────────────────────────────────────────────────────────────────────────
// IMPORTANT — STARTING DRAFT ONLY.
//
// The Privacy Policy and Terms of Service below are a reasonable first draft
// covering the data this app actually handles. Before store submission the app
// owner MUST:
//   1. Have this reviewed by a qualified legal professional for the operating
//      jurisdiction(s) (this app targets Australian rentals — see Privacy Act
//      1988 / Australian Privacy Principles).
//   2. Fill in the real business/legal entity name and a working contact email
//      (see the `_contactEmail` placeholder below).
//   3. Host the finalised policy at a PUBLIC URL and reference that URL in the
//      App Store / Google Play store listing metadata (see `privacyPolicyUrl`).
// ─────────────────────────────────────────────────────────────────────────────

/// Public URL where the hosted Privacy Policy lives. Store metadata (App Store
/// Connect / Google Play Console) requires a reachable privacy-policy URL — set
/// this to the real hosted address before submission.
/// Hosted by the marketing site (frontend_web/src/pages/Privacy.jsx), whose
/// text mirrors this screen. Update both together.
// TODO(before store submission): the site's final address.
const String privacyPolicyUrl = 'https://homies-silk.vercel.app/privacy';

/// Contact address surfaced in the policy text.
// Must match
// CONTACT_EMAIL in frontend_web/src/lib/site.js.
const String _contactEmail = 'shrestha.ramdev333@gmail.com';

/// Last time the drafted policy text was materially updated. Keep in sync when
/// the owner edits the finalised copy.
const String _lastUpdated = '29 December 2026';

// Must match frontend_web/src/lib/site.js.
const String _operatorName = 'Ramdev Shrestha';
const String _operatorLocation = 'Perth, Western Australia';
const String _governingLaw = 'Western Australia';

// Each section is a heading and its paragraphs; '- ' starts a bullet. The
// website shows the same text (frontend_web/src/lib/legalText.js), so change
// both together.
const _privacy = <(String, List<String>)>[
  (
    'Overview',
    [
      'Leasely is a mobile app that helps share houses across Australia manage rent, bills, chores, messages and room listings. It is run by $_operatorName ("we", "us"). This policy explains what we collect, how we use it, who can see it and how to have it deleted.',
    ],
  ),
  (
    'Information we collect',
    [
      'We collect what you enter in the app, what you choose to upload, and a small amount created when you use it:',
      '- Account details: your name, email address, password (handled by Google Firebase, so we never see it), account type and optional phone number.',
      '- Your profile: lifestyle answers about smoking, alcohol, recreational drugs, relationship status, pets, diet, occupation, daily routine, guests and cleanliness, plus anything you write about yourself. Some answers can be sensitive. Diet, for example, can suggest a religion. Give these answers only if you agree to us holding and sharing them as described here.',
      '- Emergency contact: the name, relationship and phone number of someone you choose. Ask them first.',
      '- Identity and payment documents: a photo or PDF of an ID document, and proof of bond, advance rent or bill payments, when you upload them for your house.',
      '- Lease checks: if you are a leaseholder who asks to be verified, your lease agreement, name, phone number and email.',
      '- House records: the address and lease details, rent, bond, bills, spending, payment records, chores, house rules, events, bookings, maintenance contacts, condition checks, complaints, reviews and notices. We record payments you mark as made. We do not process payments or ask for card details.',
      '- Messages and media: chat messages, polls, photos, videos, voice messages and files you send.',
      '- Listings: room and housemate ads, applications, messages about them and inspection requests.',
      '- Invitations: the email address or phone number of a person you invite.',
      '- Reports and blocks: when you report a post, message or person to us, we keep who reported whom, the reason, any details you add, a copy of the reported text and the time. The list of people you block is kept on your account. Blocking someone also sends us a report.',
      '- Technical data: a user ID, dates and times of activity, and the connection data, such as IP address, that Google Firebase processes to run and protect the service.',
      'We do not use advertising or analytics tools, and we do not collect your device\'s location or contact list.',
    ],
  ),
  (
    'Device permissions',
    [
      'Leasely asks for your camera, photos or microphone only when you add a photo or video or record a voice message. Reminders are scheduled on your phone. You can change these permissions in your device settings.',
    ],
  ),
  (
    'How we use your information',
    [
      '- To create your account and sign you in.',
      '- To run the features you use and sync them between housemates and devices.',
      '- To pass your application to the person who posted a listing.',
      '- To check leases that leaseholders send us for verification.',
      '- To show leaseholders a summary of each tenant\'s chores, bills, complaints and events.',
      '- To review reports, remove content and act on accounts that break our terms. The app also checks posts, messages and profile text for abusive words on your phone before they are sent.',
      '- To answer you, keep the service secure and meet legal obligations.',
      'We do not sell your personal information or use it for advertising.',
    ],
  ),
  (
    'Who can see your information',
    [
      '- Your leaseholder: your full profile, contact details, and the ID and payment documents you submit for approval.',
      '- Your housemates: shared house records, group chat and your emergency contact. They also see your phone number, email address and lifestyle answers unless you turn those off in your profile.',
      '- People you apply to: when you apply for a room, the person who posted it receives your lifestyle answers, including the recreational drugs answer, your emergency contact, and the contact details you tick.',
      '- Other signed-in users: any listing you post. People outside your house can open your profile only if you turn that on. It shows your name, role and lifestyle answers, but not the recreational drugs answer, contact details, emergency contact or documents.',
      '- Our administrators: account details, lease documents sent for verification, reports sent to us, and other records when needed to help you, keep the service secure or meet the law. Your house does not see reports you send to us, and the person you report or block is not told.',
      '- Google: Google Firebase stores and processes data for us under Google\'s data protection terms.',
      '- Authorities: when the law requires it.',
    ],
  ),
  (
    'How house records are shared',
    [
      'A house\'s records are kept together and synced to the phone of every member. That includes direct messages between housemates, personal spending entries, calendar notes, profile answers, and links to ID and payment documents. The app shows each of these only to the people it is meant for, but they are not separately locked from other members of the house. Privacy switches in your profile, and the option to file a house complaint or review anonymously, hide details on screen only. The house record still holds them, including who filed the complaint or review.',
      'Uploaded files are stored at long, hard-to-guess web addresses. Anyone who is given a file\'s address can open it.',
    ],
  ),
  (
    'Where your data is stored',
    [
      'Your data is stored with Google Firebase on Google Cloud. Some of it is processed in the United States, and it may be processed in other countries where Google operates. Data is encrypted in transit and at rest. A copy of your house\'s records is also kept on your phone so the app works offline.',
    ],
  ),
  (
    'Keeping and deleting your data',
    [
      'We keep your information while your account is open. You can delete your account at any time in Settings, under Delete account. That deletes your login, account record, public profile, entry in your house\'s member list, room posts, applications, inspection requests, the messages you sent, your personal spending entries and calendar notes, and the files you uploaded.',
      'Some records stay because other people rely on them: shared bills and payments, chores, complaints, notices and other house records that mention you, and reports sent to us. To ask us to delete or anonymise these, or if you think something was missed, email $_contactEmail. We will reply within 30 days, and will keep a record only where the law allows or requires it.',
    ],
  ),
  (
    'Your choices and rights',
    [
      '- See and correct your profile in the app.',
      '- Choose what housemates and people outside your house can see, in your profile.',
      '- Turn reminders on or off in Settings.',
      '- Withdraw your consent, or ask for a copy, correction or deletion of your information, by emailing $_contactEmail. We aim to reply within 30 days.',
      'If you have a privacy complaint, email us first so we can look into it. If you are not satisfied, you can contact the Office of the Australian Information Commissioner at oaic.gov.au.',
    ],
  ),
  (
    'Children',
    [
      'Leasely is for adults and is not directed at children.',
    ],
  ),
  (
    'Changes to this policy',
    [
      'We will update this page and its date when our practices change, and tell you about significant changes.',
    ],
  ),
  (
    'Contact',
    [
      '$_operatorName, based in $_operatorLocation. Email $_contactEmail.',
    ],
  ),
];

const _terms = <(String, List<String>)>[
  (
    'Using Leasely',
    [
      'These terms are an agreement between you and $_operatorName, who runs Leasely. By using the app you agree to them. You must be 18 or over. Keep your login secure and your details accurate.',
    ],
  ),
  (
    'Acceptable use',
    [
      'We have no tolerance for objectionable content or abusive users. Do not:',
      '- harass, threaten, bully or discriminate against anyone.',
      '- post content that is unlawful, sexually explicit, hateful, violent, misleading or infringing.',
      '- post fake listings, impersonate anyone or try to scam people.',
      '- share another person\'s details or documents without permission.',
      '- disrupt the service or try to access data that is not yours.',
      'You can report a post, message or person in the app, or email $_contactEmail. We review reports within 24 hours. We may remove content and suspend or close accounts that break these terms. You can also block someone, which hides their posts and messages from you.',
    ],
  ),
  (
    'Your content',
    [
      'You keep ownership of what you add. You give us permission to store, display and share it as needed to run the app, as described in the Privacy Policy.',
    ],
  ),
  (
    'Rent, bills and bond',
    [
      'Leasely keeps records and does the sums. It does not hold or move money, lodge bonds or give legal, financial or tax advice. Check amounts and bank details with the person you are paying, and follow the tenancy laws where you live.',
    ],
  ),
  (
    'Listings and other people',
    [
      'Listings, reviews and profiles come from users. We do not guarantee that they are accurate. A verified lease means we looked at a document the leaseholder sent us. It is not a guarantee about the person or property. Inspect a room and confirm who you are dealing with before you pay.',
    ],
  ),
  (
    'Availability and liability',
    [
      'We provide the app as it is and may change or stop features. To the extent the law allows, we are not responsible for losses caused by other users or by relying on records in the app. Nothing in these terms limits rights you have under the Australian Consumer Law.',
    ],
  ),
  (
    'Ending your use',
    [
      'You can stop using Leasely and delete your account at any time in Settings.',
    ],
  ),
  (
    'Governing law',
    [
      'The laws of $_governingLaw apply to these terms. This does not take away any consumer or tenancy rights you have in the state or territory where you live.',
    ],
  ),
  (
    'Contact',
    [
      '$_operatorName. Email $_contactEmail.',
    ],
  ),
];

List<Widget> _sections(List<(String, List<String>)> sections) => [
  for (final (heading, lines) in sections) ...[
    _Heading(heading),
    for (final line in lines)
      line.startsWith('- ') ? _Bullet(line.substring(2)) : _Body(line),
  ],
];

/// Combined Privacy Policy + Terms of Service screen. Reachable from the signup
/// screen and the settings sheet via the top-level `/legal` route, so it works
/// both before sign-in and from inside the app shell.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy & Terms')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: FadeSlideIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Title('Privacy Policy'),
                  const _Muted('Last updated: $_lastUpdated'),
                  ..._sections(_privacy),
                  const _Body('Also published at $privacyPolicyUrl.'),
                  const SizedBox(height: 28),
                  const Divider(),
                  const SizedBox(height: 20),
                  const _Title('Terms of Service'),
                  const _Muted('Last updated: $_lastUpdated'),
                  ..._sections(_terms),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 24,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
    ),
  );
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
  );
}

class _Body extends StatelessWidget {
  final String text;
  const _Body(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        height: 1.55,
        color: HomiesColors.text,
      ),
    ),
  );
}

class _Bullet extends StatelessWidget {
  final String text;
  const _Bullet(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 7, right: 10),
          child: Icon(Icons.circle, size: 5, color: HomiesColors.textDim),
        ),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: HomiesColors.text,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Muted extends StatelessWidget {
  final String text;
  const _Muted(this.text);
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 12,
      height: 1.45,
      color: HomiesColors.textFaint,
    ),
  );
}
