import { APP_NAME, CONTACT_EMAIL } from '../lib/site.js'

const linkStyle = { color: 'var(--accent-strong)' }

export function LegalLayout({ title, updated, children }) {
  return (
    <main style={{ maxWidth: 720, margin: '0 auto', padding: '48px 24px 80px', fontFamily: 'inherit', color: 'var(--text)' }}>
      <a href="/" style={{ ...linkStyle, fontSize: 14, textDecoration: 'none', display: 'inline-block', marginBottom: 32 }}>
        ← Back to {APP_NAME}
      </a>
      <h1 style={{ fontSize: 32, fontWeight: 700, letterSpacing: '-0.5px', marginBottom: 8 }}>{title}</h1>
      {updated && <p style={{ color: 'var(--text-faint)', fontSize: 14, marginBottom: 40 }}>Last updated: {updated}</p>}
      {children}
      <nav style={{ marginTop: 48, display: 'flex', gap: 20, fontSize: 14 }}>
        <a href="/privacy" style={linkStyle}>Privacy policy</a>
        <a href="/support" style={linkStyle}>Support</a>
        <a href="/delete-account" style={linkStyle}>Delete your account</a>
      </nav>
    </main>
  )
}

export function Section({ title, children }) {
  return (
    <section style={{ marginBottom: 32 }}>
      <h2 style={{ fontSize: 20, fontWeight: 600, marginBottom: 10 }}>{title}</h2>
      <div style={{ fontSize: 15, lineHeight: 1.7, color: 'var(--text-dim)' }}>{children}</div>
    </section>
  )
}

export function ContactLink({ subject }) {
  const href = `mailto:${CONTACT_EMAIL}${subject ? `?subject=${encodeURIComponent(subject)}` : ''}`
  return <a href={href} style={linkStyle}>{CONTACT_EMAIL}</a>
}
