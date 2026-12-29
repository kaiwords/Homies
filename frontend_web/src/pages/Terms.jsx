import { APP_NAME, LEGAL_LAST_UPDATED } from '../lib/site.js'
import { TERMS } from '../lib/legalText.js'
import { LegalLayout, TextSections } from './LegalLayout.jsx'

export function Terms() {
  return (
    <LegalLayout title={`${APP_NAME} Terms of Service`} updated={LEGAL_LAST_UPDATED}>
      <TextSections sections={TERMS} />
    </LegalLayout>
  )
}
