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
          <li>Your login, account record and public profile.</li>
          <li>Your entry in your house's member list, including your profile answers and emergency contact.</li>
          <li>Your room posts, applications and inspection requests.</li>
          <li>The messages you sent, your personal spending entries and your calendar notes.</li>
          <li>The files you uploaded, including ID, lease and payment documents, photos and voice messages.</li>
        </ul>
      </Section>

      <Section title="What stays">
        Shared bills and payments, chores, complaints, notices and other house records that mention you stay with your
        house, because your housemates rely on them. Reports sent to {APP_NAME} are kept too. To ask us to delete or
        anonymise these, or if you think something was missed, email{' '}
        <ContactLink subject={`Delete my ${APP_NAME} data`} />. We will reply within 30 days.
      </Section>
    </LegalLayout>
  )
}
