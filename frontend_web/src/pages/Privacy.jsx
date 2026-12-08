import { APP_NAME, LEGAL_LAST_UPDATED } from '../lib/site.js'
import { LegalLayout, Section, ContactLink } from './LegalLayout.jsx'

// Keep in step with the in-app policy (frontend_app/lib/screens/legal.dart).
// Starting draft: have it reviewed for the Privacy Act 1988 (Cth) before launch.
export function Privacy() {
  return (
    <LegalLayout title="Privacy Policy" updated={LEGAL_LAST_UPDATED}>
      <Section title="Overview">
        This Privacy Policy explains what information {APP_NAME} ("we", "us", the "app") collects, how we use it,
        and the choices you have. {APP_NAME} is a mobile app that helps share houses manage rent, bills, chores,
        messages and listings. By creating an account or using the app you agree to the practices described here.
      </Section>

      <Section title="Information we collect">
        <ul>
          <li><strong>Account details</strong> — your name, email address, account type (tenant or leaseholder) and
            optional phone number.</li>
          <li><strong>Contacts you add</strong> — emergency or maintenance contacts, which may include another
            person's name and phone number. Only add someone else's details with their permission.</li>
          <li><strong>Household records</strong> — property and lease details, rent, bond, bills, payment history,
            chore rosters, house rules, complaints, issues and other content you enter.</li>
          <li><strong>Messages and media</strong> — chat messages, photos, voice recordings, videos and documents
            you send or upload.</li>
          <li><strong>Verification documents</strong> — identity or lease documents you submit so your account or
            lease can be verified.</li>
          <li><strong>Listings</strong> — room listings, applications and inspection requests you make in the
            marketplace.</li>
          <li><strong>Identifiers</strong> — a user ID assigned to your account and basic technical data needed to
            run the service.</li>
        </ul>
        We do not use advertising or third-party analytics SDKs, and the app does not collect your location.
      </Section>

      <Section title="Device permissions">
        The app asks for camera, photo library and microphone access only when you choose to take or attach a
        photo or record a voice message. You can withdraw these permissions at any time in your device settings.
      </Section>

      <Section title="How we use your information">
        <ul>
          <li>To create your account and sign you in.</li>
          <li>To provide the app's features — housemates, rent and bills, messaging, cleaning rosters, listings and
            document sharing.</li>
          <li>To sync your household's shared data between its members and across your devices.</li>
          <li>To review verification documents you submit.</li>
          <li>To send reminders and notifications you have enabled.</li>
          <li>To keep the service secure and meet our legal obligations.</li>
        </ul>
        We do not sell your personal information.
      </Section>

      <Section title="Who can see your information">
        <ul>
          <li><strong>Your household</strong> — members of your house can see the house's shared records, chat and
            the profile details shown in the app.</li>
          <li><strong>Other users</strong> — room listings you post in the marketplace are visible to other
            signed-in users. Direct messages, applications and inspection requests are visible only to the people
            involved.</li>
          <li><strong>Our administrators</strong> — can view verification documents you submit and account records
            when needed to verify, support or secure the service.</li>
          <li><strong>Service providers</strong> — Google Firebase stores and processes data on our behalf.</li>
        </ul>
      </Section>

      <Section title="Where your data is stored">
        Your data is stored using Google Firebase (Authentication, Cloud Firestore, Cloud Storage and Cloud
        Functions), which runs on Google Cloud infrastructure. Some data may be processed on servers located
        outside Australia. Data is encrypted in transit and at rest.
      </Section>

      <Section title="Retention and deletion">
        We keep your information while your account is active. You can delete your account at any time in the app
        (Settings → Delete account), which removes your login and profile and takes you off your household's member
        list. Content you shared with others — such as house messages, shared bills or marketplace posts — may stay
        visible to them; to have it removed as well, see <a href="/delete-account" style={{ color: 'var(--accent-strong)' }}>
        Delete your account</a>.
      </Section>

      <Section title="Your rights">
        You can access and correct your profile in the app, and ask us for a copy of your information, its
        correction or its deletion by emailing <ContactLink subject="Privacy request" />. We aim to respond within 30
        days. If you are not satisfied with our response you can complain to the Office of the Australian
        Information Commissioner (oaic.gov.au).
      </Section>

      <Section title="Children">
        The app is intended for adults managing shared housing and is not directed at children.
      </Section>

      <Section title="Changes">
        We will update this page and the date above when this policy changes, and tell you in the app about
        significant changes.
      </Section>

      <Section title="Contact">
        Questions about this policy or your data? Email <ContactLink subject="Privacy question" />.
      </Section>
    </LegalLayout>
  )
}
