import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Leasely's public contact address. The policy text in screens/legal.dart and
/// the website show the same one; change them together.
const supportEmail = 'shrestha.ramdev333@gmail.com';

/// Opens an email to Leasely, or shows the address when there's no mail app.
Future<void> contactLeasely(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = Uri(scheme: 'mailto', path: supportEmail, query: 'subject=Leasely%20help');
  var opened = false;
  try {
    opened = await launchUrl(uri);
  } catch (_) {/* no mail app: show the address instead */}
  if (!opened) messenger.showSnackBar(const SnackBar(content: Text('Email us at $supportEmail')));
}
