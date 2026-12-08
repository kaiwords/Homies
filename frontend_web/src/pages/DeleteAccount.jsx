import { APP_NAME } from '../lib/site.js'
import { LegalLayout, Section, ContactLink } from './LegalLayout.jsx'

// Google Play requires a web page where users can request account deletion
// without reinstalling the app. Keep the in-app steps below in step with
// frontend_app (Settings → Delete account, app_shell.dart).
export function DeleteAccount() {
  return (
    <LegalLayout title={`Delete your ${APP_NAME} account`}>
      <Section title="Delete it in the app">
        <ol>
          <li>Open {APP_NAME} and sign in.</li>
          <li>Tap the settings gear, then <strong>Delete account</strong>.</li>
          <li>Enter your password to confirm.</li>
        </ol>
        Deletion is immediate and can't be undone.
      </Section>

      <Section title="Ask us to delete it">
        If you can't open the app, email <ContactLink subject={`Delete my ${APP_NAME} account`} /> from the email
        address on your account and ask us to delete it. We will confirm the request came from you, then delete
        your account within 30 days and reply when it's done.
      </Section>

      <Section title="What is deleted">
        <ul>
          <li>Your login and your profile (name, email, phone, account type and verification records).</li>
          <li>Your membership of your household — you are removed from its member list.</li>
        </ul>
      </Section>

      <Section title="What may remain">
        Content you shared with other people — house chat messages, shared bills and rosters, marketplace listings
        and the photos attached to them — stays visible to them after you leave. If you want that removed
        as well, say so in your email and we will delete or anonymise it, unless we have to keep a record to meet a
        legal obligation.
      </Section>
    </LegalLayout>
  )
}
