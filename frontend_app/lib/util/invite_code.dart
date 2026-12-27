import 'dart:math';

// No 0/O, 1/I/L: codes get read out and typed by hand.
const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

/// A new one-time invite code such as `K7QM-2XRD`. Random.secure and 31^8
/// combinations, because holding a code is all it takes to join a house.
String newInviteCode() {
  final rng = Random.secure();
  final c = List.generate(8, (_) => _alphabet[rng.nextInt(_alphabet.length)]).join();
  return '${c.substring(0, 4)}-${c.substring(4)}';
}

/// Turns what someone typed or pasted into the stored form of the code, or null
/// if it can't be one. Also accepts the older `HMI-3F9A` codes.
String? normalizeInviteCode(String input) {
  final s = input.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  if (s.length == 7 && s.startsWith('HMI')) return 'HMI-${s.substring(3)}';
  if (s.length == 8) return '${s.substring(0, 4)}-${s.substring(4)}';
  return null;
}

String inviteLink(String code) => 'leasely://invite/$code';

/// In-app route for an invite link, or null if [uri] isn't one. In
/// `leasely://invite/CODE` the "invite" part is the host, so the router would
/// otherwise look for a page called `/CODE`. `homies` is the old link scheme.
String? inviteRouteFor(Uri uri) {
  if ((uri.scheme != 'leasely' && uri.scheme != 'homies') || uri.host != 'invite') return null;
  final code = uri.pathSegments.isEmpty ? null : normalizeInviteCode(uri.pathSegments.first);
  return code == null ? '/invite' : '/invite/$code';
}
