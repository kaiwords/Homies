import { APP_NAME, LEGAL_LAST_UPDATED } from '../lib/site.js'
import { PRIVACY } from '../lib/legalText.js'
import { LegalLayout, TextSections } from './LegalLayout.jsx'

export function Privacy() {
  return (
    <LegalLayout title={`${APP_NAME} Privacy Policy`} updated={LEGAL_LAST_UPDATED}>
      <TextSections sections={PRIVACY} />
    </LegalLayout>
  )
}
