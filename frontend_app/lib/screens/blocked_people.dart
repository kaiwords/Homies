import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme.dart';
import '../widgets/ui_kit.dart';

/// People the signed-in person has blocked, with a way to unblock them.
class BlockedPeopleScreen extends StatelessWidget {
  const BlockedPeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final blocked = state.blocked.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          const PageHead(
            title: 'Blocked people',
            subtitle: "You don't see their posts or messages.",
          ),
          if (blocked.isEmpty)
            const EmptyState(
              title: 'Nobody is blocked',
              body: 'To block someone, use the ⋮ menu on their post or chat, or hold down one of their messages.',
            ),
          for (final b in blocked)
            HomiesCard(
              child: Row(
                children: [
                  const Icon(Icons.block, size: 18, color: HomiesColors.textDim),
                  const SizedBox(width: 12),
                  Expanded(child: Text(b.value, style: const TextStyle(fontWeight: FontWeight.w600))),
                  OutlinedButton(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final r = await state.unblockUser(b.key);
                      messenger.showSnackBar(
                        SnackBar(content: Text(r.ok ? '${b.value} is unblocked.' : r.error!)),
                      );
                    },
                    child: const Text('Unblock'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
