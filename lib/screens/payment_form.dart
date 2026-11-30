import 'package:material_ui/material_ui.dart';

import '../models/biller.dart';
import '../models/payment.dart';
import '../services/biller_service.dart';
import '../services/payment_service.dart';

class PaymentFormScreen extends StatefulWidget {
  const PaymentFormScreen({
    super.key,
    required this.repository,
    required this.billers,
    this.paymentId,
  });

  final PaymentRepository repository;
  final BillerRepository billers;
  final String? paymentId;

  @override
  State<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends State<PaymentFormScreen> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _remarks = TextEditingController();
  late Future<void> _loading;
  Payment? _payment;
  List<Biller> _billers = [];
  Biller? _selected;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  bool _busy = false;
  bool get _editing => widget.paymentId != null;

  @override
  void initState() {
    super.initState();
    _loading = _load();
  }

  Future<void> _load() async {
    if (_editing) {
      final payment = await widget.repository.get(widget.paymentId!);
      if (!mounted) return;
      _payment = payment;
      _date = DateUtils.dateOnly(payment.date);
      _amount.text = payment.amountLabel;
      _remarks.text = payment.remarks;
    } else {
      final billers = await widget.billers.load();
      if (billers.isEmpty) {
        throw StateError('Create a biller before adding a payment.');
      }
      if (!mounted) return;
      _billers = billers;
      _selected = billers.first;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final result = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(9999, 12, 31),
    );
    if (result != null && mounted) setState(() => _date = result);
  }

  void _error(Object error, StackTrace stackTrace) {
    debugPrint('Payment operation failed: $error');
    debugPrintStack(stackTrace: stackTrace);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Unable to update payment: $error')));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final cents = Payment.parseAmount(_amount.text)!;
      if (_editing) {
        await widget.repository.update(
          widget.paymentId!,
          date: _date,
          amountCents: cents,
          remarks: _remarks.text.trim(),
        );
      } else {
        await widget.repository.add(
          biller: _selected!,
          date: _date,
          amountCents: cents,
          remarks: _remarks.text.trim(),
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error, stackTrace) {
      if (mounted) _error(error, stackTrace);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete payment?'),
        content: const Text('This payment will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.repository.delete(widget.paymentId!);
      if (mounted) Navigator.pop(context, true);
    } catch (error, stackTrace) {
      if (mounted) _error(error, stackTrace);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_editing ? 'Edit Payment' : 'Add Payment')),
    body: FutureBuilder<void>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Unable to load payment details: ${snapshot.error}'),
                TextButton(
                  onPressed: () => setState(() {
                    _loading = _load();
                  }),
                  child: const Text('Retry'),
                ),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_editing)
                  ListTile(
                    title: const Text('Biller Name'),
                    subtitle: Text(_payment!.billerName),
                  )
                else
                  DropdownButtonFormField<String>(
                    initialValue: _selected!.id,
                    decoration: const InputDecoration(labelText: 'Biller Name'),
                    items: [
                      for (final biller in _billers)
                        DropdownMenuItem(
                          value: biller.id,
                          child: Text(biller.name),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (id) => setState(() {
                            _selected = _billers.firstWhere(
                              (biller) => biller.id == id,
                            );
                          }),
                  ),
                ListTile(
                  title: const Text('Due Date'),
                  subtitle: Text(
                    _editing
                        ? _payment!.dueSchedule
                        : '${_selected!.frequency.label} - ${_selected!.billDateLabel}',
                  ),
                ),
                ListTile(
                  title: const Text('Payment Date'),
                  subtitle: Text(paymentDateLabel(_date)),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: _busy ? null : _chooseDate,
                ),
                TextFormField(
                  controller: _amount,
                  enabled: !_busy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Amount'),
                  validator: (value) => Payment.parseAmount(value ?? '') == null
                      ? 'Enter 0 to 25000, with at most 2 decimal places.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _remarks,
                  enabled: !_busy,
                  decoration: const InputDecoration(labelText: 'Remarks'),
                  maxLines: 3,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: const Text('Save'),
                ),
                if (_editing)
                  TextButton(
                    onPressed: _busy ? null : _delete,
                    child: const Text('Delete Payment'),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
