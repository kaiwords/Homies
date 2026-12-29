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
        <a href="/terms" style={linkStyle}>Terms</a>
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

// Renders the plain-text sections in lib/legalText.js. Lines starting with '- '
// become bullets, with the words before the first colon in bold.
export function TextSections({ sections }) {
  return sections.map(([title, lines]) => {
    const blocks = []
    for (const line of lines) {
      if (!line.startsWith('- ')) blocks.push(line)
      else if (Array.isArray(blocks.at(-1))) blocks.at(-1).push(line.slice(2))
      else blocks.push([line.slice(2)])
    }
    return (
      <Section key={title} title={title}>
        {blocks.map((block, i) => Array.isArray(block)
          ? <ul key={i} style={{ margin: '8px 0', paddingLeft: 22 }}>{block.map((item) => <li key={item}><Bullet text={item} /></li>)}</ul>
          : <p key={i} style={{ margin: '0 0 10px' }}>{block}</p>)}
      </Section>
    )
  })
}

function Bullet({ text }) {
  const colon = text.indexOf(': ')
  if (colon < 0) return text
  return <><strong>{text.slice(0, colon + 1)}</strong>{text.slice(colon + 1)}</>
}

export function ContactLink({ subject }) {
  const href = `mailto:${CONTACT_EMAIL}${subject ? `?subject=${encodeURIComponent(subject)}` : ''}`
  return <a href={href} style={linkStyle}>{CONTACT_EMAIL}</a>
}
