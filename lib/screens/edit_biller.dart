import 'package:material_ui/material_ui.dart';

import '../models/biller.dart';
import '../services/biller_service.dart';

class EditBillerScreen extends StatefulWidget {
  const EditBillerScreen({super.key, required this.repository, this.biller});

  final BillerRepository repository;
  final Biller? biller;

  @override
  State<EditBillerScreen> createState() => _EditBillerScreenState();
}

class _EditBillerScreenState extends State<EditBillerScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _reminderDays;
  late BillerFrequency _frequency;
  late int _billDate;
  late bool _reminderRequired;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final biller = widget.biller;
    _name = TextEditingController(text: biller?.name ?? '');
    _reminderDays = TextEditingController(
      text: biller?.reminderDays?.toString() ?? '',
    );
    _frequency = biller?.frequency ?? BillerFrequency.monthly;
    _billDate = biller?.billDate ?? 1;
    _reminderRequired = biller?.reminderRequired ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _reminderDays.dispose();
    super.dispose();
  }

  void _reportError(Object error, StackTrace stackTrace) {
    debugPrint('Biller operation failed: $error');
    debugPrintStack(stackTrace: stackTrace);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Unable to update biller: $error')));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final biller = Biller(
        id: widget.biller?.id ?? widget.repository.newId(),
        name: _name.text.trim(),
        frequency: _frequency,
        billDate: _billDate,
        reminderRequired: _reminderRequired,
        reminderDays: _reminderRequired
            ? int.parse(_reminderDays.text.trim())
            : null,
      );
      await widget.repository.save(biller, isNew: widget.biller == null);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error, stackTrace) {
      if (mounted) _reportError(error, stackTrace);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      final billers = await widget.repository.load();
      if (!mounted) return;
      final alternatives = billers
          .where((biller) => biller.id != widget.biller!.id)
          .toList();
      if (alternatives.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('At least one biller must remain.')),
        );
        return;
      }

      var selectedId = alternatives.first.id;
      final replacementId = await showDialog<String>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Delete biller?'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'There may be expenses for this biller. Which biller should they be assigned to?',
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedId,
                    decoration: const InputDecoration(
                      labelText: 'Replacement biller',
                    ),
                    items: [
                      for (final biller in alternatives)
                        DropdownMenuItem(
                          value: biller.id,
                          child: Text(biller.name),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedId = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Expense tracking is not available yet; no expenses will be reassigned.',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, selectedId),
                child: const Text('Delete'),
              ),
            ],
          ),
        ),
      );
      if (replacementId == null || !mounted) return;
      await widget.repository.delete(widget.biller!.id, replacementId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error, stackTrace) {
      if (mounted) _reportError(error, stackTrace);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final weekly = _frequency == BillerFrequency.weekly;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.biller == null ? 'Add Biller' : 'Edit Biller'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Biller Name'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Please enter a biller name.'
                    : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<BillerFrequency>(
                initialValue: _frequency,
                decoration: const InputDecoration(labelText: 'Frequency'),
                items: [
                  for (final frequency in BillerFrequency.values)
                    DropdownMenuItem(
                      value: frequency,
                      child: Text(frequency.label),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) {
                        if (value == null) return;
                        setState(() {
                          if ((_frequency == BillerFrequency.weekly) !=
                              (value == BillerFrequency.weekly)) {
                            _billDate = 1;
                          }
                          _frequency = value;
                        });
                      },
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                key: ValueKey(weekly),
                initialValue: _billDate,
                decoration: InputDecoration(
                  labelText: weekly ? 'Bill weekday' : 'Bill date',
                ),
                items: [
                  for (var day = 1; day <= (weekly ? 7 : 30); day++)
                    DropdownMenuItem(
                      value: day,
                      child: Text(weekly ? Biller.weekdays[day - 1] : '$day'),
                    ),
                ],
                onChanged: _busy
                    ? null
                    : (value) {
                        if (value != null) setState(() => _billDate = value);
                      },
              ),
              SwitchListTile(
                title: const Text('Reminder required'),
                value: _reminderRequired,
                onChanged: _busy
                    ? null
                    : (value) => setState(() => _reminderRequired = value),
              ),
              if (_reminderRequired)
                TextFormField(
                  controller: _reminderDays,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Days before'),
                  validator: (value) {
                    final days = int.tryParse(value?.trim() ?? '');
                    if (days == null || days < 1) {
                      return 'Enter a positive number of days.';
                    }
                    return null;
                  },
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: const Text('Save'),
              ),
              if (widget.biller != null)
                TextButton(
                  onPressed: _busy ? null : _delete,
                  child: const Text('Delete Biller'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
