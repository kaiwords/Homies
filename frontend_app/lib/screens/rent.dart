import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../widgets/ui_kit.dart';
import 'finance.dart';

/// Dedicated rent screen opened from the Home dashboard's rent row. Reuses
/// Finance's [RentSummaryCard] (status, mark paid, history) shown expanded.
class RentScreen extends StatelessWidget {
  const RentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = HomiesScope.of(context);
    final active = state.activeHousemates;
    final perPersonRent = active.isEmpty
        ? 0.0
        : state.property.rentAmount / active.length;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
        child: FadeSlideIn(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PageHead(
                title: 'Rent',
                subtitle: 'What is due, who has paid and your history.',
              ),
              RentSummaryCard(
                perPersonRent: perPersonRent,
                initiallyExpanded: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
