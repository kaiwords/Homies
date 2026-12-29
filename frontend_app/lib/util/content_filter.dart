/// Refuses clearly abusive text before it is posted or sent (App Review
/// Guideline 1.2). It is deliberately narrow: slurs, explicit sexual content
/// and threats. Everyday swearing is allowed, and anything this misses can be
/// reported from the app.
library;

// Matched as whole words, so names and suburbs that merely contain one of
// these (Scunthorpe) are fine. A trailing s is allowed. Words with an ordinary
// meaning in a share house are left out: Maine coon, fags (cigarettes), xxx.
const _words = [
  // Slurs
  'nigger', 'nigga', 'faggot', 'tranny', 'retard', 'kike', 'chink', 'gook',
  'wetback', 'raghead', 'towelhead', 'abo', 'boong', 'paki',
  // Explicit sexual content
  'cunt', 'whore', 'slut', 'blowjob', 'handjob', 'cumshot', 'gangbang',
  'porn', 'porno', 'pornhub', 'dildo', 'milf', 'rape', 'rapist',
  'pedo', 'pedophile', 'paedophile', 'childporn',
  // Threats
  'kys',
];

const _phrases = [
  'kill yourself', 'kill your self', 'hang yourself', 'hope you die',
  "i'll kill you", 'ill kill you', 'i will kill you', 'going to kill you',
  'gonna kill you', 'rape you', 'bash you', 'stab you',
  'blow job', 'hand job', 'child porn', 'send nudes', 'sex for rent',
  'rent for sex', 'sexual favours', 'sexual favors', 'fuck you', 'suck my dick',
  'white power', 'heil hitler',
];

const _lookalikes = {
  '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', //
  '@': 'a', r'$': 's', '!': 'i',
};

final _banned = RegExp(
  '(?<![a-z])(?:${_words.map((w) => '${w}s?').join('|')}|'
  '${_phrases.map((p) => p.replaceAll(' ', ' +')).join('|')})(?![a-z])',
);

String _plain(String text) => text
    .toLowerCase()
    .split('')
    .map((c) => _lookalikes[c] ?? c)
    .join()
    .replaceAll(RegExp(r"[^a-z\s]"), '')
    .replaceAll(RegExp(r'\s+'), ' ');

/// Whether [text] contains words that can't be posted.
bool isObjectionable(String text) => _banned.hasMatch(text.toLowerCase()) || _banned.hasMatch(_plain(text));
