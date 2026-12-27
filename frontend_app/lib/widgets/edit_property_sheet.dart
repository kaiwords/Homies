import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../state/models.dart';
import '../theme.dart';
import '../util/format.dart';
import 'ui_kit.dart';

const _types = ['House', 'Apartment / Unit', 'Townhouse', 'Granny flat'];

/// Edits what the leaseholder entered about the property at setup. Rent is
/// edited on Home, so it isn't here.
class EditPropertySheet extends StatefulWidget {
  final HomiesState state;
  final Map<String, String> featureLabels;
  const EditPropertySheet({super.key, required this.state, required this.featureLabels});

  @override
  State<EditPropertySheet> createState() => _EditPropertySheetState();
}

class _EditPropertySheetState extends State<EditPropertySheet> {
  Property get _p => widget.state.property;
  late final _address = TextEditingController(text: _p.address);
  late final _agent = TextEditingController(text: _p.agent);
  late final _agentContact = TextEditingController(text: _p.agentContact);
  late final _bedrooms = TextEditingController(text: '${_p.bedrooms}');
  late final _bathrooms = TextEditingController(text: '${_p.bathrooms}');
  late final _maxOccupants = TextEditingController(text: '${_p.maxOccupants}');
  late String _type = _p.type;
  late String? _leaseStart = _p.leaseStart;
  late String? _leaseEnd = _p.leaseEnd;
  late final Map<String, bool> _features = Map.of(_p.features);

  @override
  void dispose() {
    for (final c in [_address, _agent, _agentContact, _bedrooms, _bathrooms, _maxOccupants]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _problem {
    if (_address.text.trim().isEmpty) return 'Add the address.';
    for (final c in [_bedrooms, _bathrooms, _maxOccupants]) {
      if ((int.tryParse(c.text.trim()) ?? 0) < 1) return 'Bedrooms, bathrooms and max people must be 1 or more.';
    }
    final start = parseIso(_leaseStart), end = parseIso(_leaseEnd);
    if (start != null && end != null && !end.isAfter(start)) return 'The lease must end after it starts.';
    return null;
  }

  void _save() {
    widget.state.mutate(() {
      _p
        ..address = _address.text.trim()
        ..type = _type
        ..bedrooms = int.parse(_bedrooms.text.trim())
        ..bathrooms = int.parse(_bathrooms.text.trim())
        ..maxOccupants = int.parse(_maxOccupants.text.trim())
        ..features = _features
        ..leaseStart = _leaseStart
        ..leaseEnd = _leaseEnd
        ..agent = _agent.text.trim()
        ..agentContact = _agentContact.text.trim();
    });
    Navigator.pop(context);
  }

  Widget _number(String label, TextEditingController c) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FieldLabel(label),
        TextField(controller: c, keyboardType: TextInputType.number, onChanged: (_) => setState(() {})),
      ],
    ),
  );

  Widget _date(String? value, ValueChanged<String> onPicked) => InkWell(
    onTap: () async {
      final d = await pickDate(context, initial: parseIso(value));
      if (d != null && mounted) setState(() => onPicked(toIso(d)!));
    },
    child: InputDecorator(
      decoration: const InputDecoration(),
      child: Text(
        value != null ? fmtDate(value) : 'Pick a date',
        style: TextStyle(color: value != null ? HomiesColors.text : HomiesColors.textFaint),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Edit property', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            const FieldLabel('Address'),
            TextField(controller: _address, onChanged: (_) => setState(() {})),
            const SizedBox(height: 12),
            const FieldLabel('Property type'),
            DropdownButtonFormField<String>(
              initialValue: _type,
              items: [
                for (final t in {..._types, _type}) DropdownMenuItem(value: t, child: Text(t)),
              ],
              onChanged: (v) => _type = v ?? _type,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _number('Bedrooms', _bedrooms),
                const SizedBox(width: 8),
                _number('Bathrooms', _bathrooms),
                const SizedBox(width: 8),
                _number('Max people', _maxOccupants),
              ],
            ),
            const SizedBox(height: 12),
            const FieldLabel('Features'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final f in widget.featureLabels.entries)
                  FilterChip(
                    label: Text(f.value),
                    selected: _features[f.key] == true,
                    onSelected: (v) => setState(() => _features[f.key] = v),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const FieldLabel('Lease start'),
            _date(_leaseStart, (v) => _leaseStart = v),
            const SizedBox(height: 12),
            const FieldLabel('Lease end'),
            _date(_leaseEnd, (v) => _leaseEnd = v),
            const SizedBox(height: 12),
            const FieldLabel('Agent or landlord'),
            TextField(controller: _agent),
            const SizedBox(height: 12),
            const FieldLabel('Agent contact (optional)'),
            TextField(controller: _agentContact),
            const SizedBox(height: 16),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(problem, style: const TextStyle(color: HomiesColors.danger, fontSize: 12)),
              ),
            ElevatedButton(onPressed: problem == null ? _save : null, child: const Text('Save')),
          ],
        ),
      ),
    );
  }
}
