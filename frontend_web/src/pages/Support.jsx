import { APP_NAME } from '../lib/site.js'
import { LegalLayout, Section, ContactLink } from './LegalLayout.jsx'

export function Support() {
  return (
    <LegalLayout title={`${APP_NAME} support`}>
      <Section title="Contact us">
        Email <ContactLink subject={`${APP_NAME} support`} /> with your account email and a short description of the
        problem, plus screenshots if you can. We aim to reply within two business days.
      </Section>

      <Section title="Can't sign in">
        Check you are using the email address you signed up with. Passwords are case-sensitive. If you still can't
        get in, email us from that address and we'll help.
      </Section>

      <Section title="Joining your house">
        Your leaseholder sends you an invite code from the Housemates screen. Enter it when you sign up, or ask them
        to send a new one if it has already been used.
      </Section>

      <Section title="Reporting a listing or user">
        Email us with the listing or person's name and what happened. We review reports and remove content that
        breaks our terms.
      </Section>

      <Section title="Deleting your account">
        You can delete your account in the app under Settings → Delete account. See{' '}
        <a href="/delete-account" style={{ color: 'var(--accent-strong)' }}>Delete your account</a> for what is
        removed and how to ask us to delete it if you can't open the app.
      </Section>
    </LegalLayout>
  )
}
