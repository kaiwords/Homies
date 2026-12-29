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
        Check you are using the email address you signed up with. Passwords are case-sensitive. If you have
        forgotten yours, email us from that address and we'll help you reset it.
      </Section>

      <Section title="Joining your house">
        Your leaseholder sends you an invite code from the Housemates screen. Enter it when you sign up, or ask them
        to send a new one if it has already been used.
      </Section>

      <Section title="Reporting or blocking someone">
        You can report a post, message or person from inside the app, and block a person to hide their posts and
        messages. You can also email <ContactLink subject={`${APP_NAME} report`} /> with the name, what happened and a
        screenshot if you have one. We review reports within 24 hours. If you are in danger, call 000.
      </Section>

      <Section title="Paying rent or bond">
        {APP_NAME} records payments but never takes or holds money. Always confirm bank details with your leaseholder
        in person or by phone before you pay.
      </Section>

      <Section title="Deleting your account">
        You can delete your account in the app under Settings → Delete account. See{' '}
        <a href="/delete-account" style={{ color: 'var(--accent-strong)' }}>Delete your account</a> for what is
        removed and how to ask us to delete it if you can't open the app.
      </Section>
    </LegalLayout>
  )
}
