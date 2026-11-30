import 'package:material_ui/material_ui.dart';

import '../models/biller.dart';
import '../models/payment.dart';
import '../services/biller_service.dart';
import '../services/payment_service.dart';
import 'add_payment.dart';
import 'edit_payment.dart';

class PaymentListScreen extends StatefulWidget {
  const PaymentListScreen({
    super.key,
    required this.repository,
    required this.billers,
  });
  final PaymentRepository repository;
  final BillerRepository billers;

  @override
  State<PaymentListScreen> createState() => _PaymentListScreenState();
}

class _PaymentListScreenState extends State<PaymentListScreen> {
  late PaymentFilter _filter;
  late Future<PaymentPage> _page;
  late Future<List<Biller>> _billers;
  final List<Payment?> _cursors = [null];
  int _pageIndex = 0;

  @override
  void initState() {
    super.initState();
    _filter = PaymentFilter.lastMonth(DateTime.now());
    _billers = widget.billers.load();
    _page = widget.repository.list(_filter);
  }

  void _refresh() {
    setState(() {
      _pageIndex = 0;
      _cursors.clear();
      _cursors.add(null);
      _page = widget.repository.list(_filter);
    });
  }

  Future<void> _open(Widget screen) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
    if (changed == true && mounted) _refresh();
  }

  Future<void> _chooseRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(9999, 12, 31),
      initialDateRange: DateTimeRange(start: _filter.start, end: _filter.end),
    );
    if (range == null || !mounted) return;
    _filter = PaymentFilter(
      start: range.start,
      end: range.end,
      billerId: _filter.billerId,
    );
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payments')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              OutlinedButton.icon(
                onPressed: _chooseRange,
                icon: const Icon(Icons.date_range),
                label: Text(
                  '${paymentDateLabel(_filter.start)} to ${paymentDateLabel(_filter.end)}',
                ),
              ),
              TextButton(
                onPressed: () {
                  _filter = PaymentFilter(
                    start: DateTime(1900),
                    end: DateTime(9999, 12, 31),
                    billerId: _filter.billerId,
                  );
                  _refresh();
                },
                child: const Text('All dates'),
              ),
              FutureBuilder<List<Biller>>(
                future: _billers,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return TextButton(
                      onPressed: () => setState(() {
                        _billers = widget.billers.load();
                      }),
                      child: const Text('Unable to load biller filters. Retry'),
                    );
                  }
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  return DropdownButtonFormField<String>(
                    initialValue: _filter.billerId ?? '',
                    decoration: const InputDecoration(
                      labelText: 'Biller filter',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('All billers'),
                      ),
                      for (final biller in snapshot.requireData)
                        DropdownMenuItem(
                          value: biller.id,
                          child: Text(biller.name),
                        ),
                    ],
                    onChanged: (value) {
                      _filter = PaymentFilter(
                        start: _filter.start,
                        end: _filter.end,
                        billerId: value == '' ? null : value,
                      );
                      _refresh();
                    },
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<PaymentPage>(
            future: _page,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Unable to load payments: ${snapshot.error}'),
                      TextButton(
                        onPressed: _refresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              }
              final page = snapshot.requireData;
              return Column(
                children: [
                  Expanded(
                    child: page.payments.isEmpty
                        ? const Center(
                            child: Text('No payments for these filters.'),
                          )
                        : ListView.builder(
                            itemCount: page.payments.length,
                            itemBuilder: (context, index) {
                              final payment = page.payments[index];
                              return ListTile(
                                title: Text(payment.billerName),
                                subtitle: Text(paymentDateLabel(payment.date)),
                                trailing: Text(payment.amountLabel),
                                onTap: () => _open(
                                  EditPaymentScreen(
                                    repository: widget.repository,
                                    billers: widget.billers,
                                    paymentId: payment.id,
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: _pageIndex == 0
                            ? null
                            : () {
                                setState(() {
                                  _pageIndex--;
                                  _page = widget.repository.list(
                                    _filter,
                                    after: _cursors[_pageIndex],
                                  );
                                });
                              },
                        child: const Text('Previous'),
                      ),
                      Text('Page ${_pageIndex + 1}'),
                      TextButton(
                        onPressed: !page.hasMore
                            ? null
                            : () {
                                setState(() {
                                  final cursor = page.payments.last;
                                  _pageIndex++;
                                  if (_cursors.length > _pageIndex) {
                                    _cursors[_pageIndex] = cursor;
                                  } else {
                                    _cursors.add(cursor);
                                  }
                                  _page = widget.repository.list(
                                    _filter,
                                    after: cursor,
                                  );
                                });
                              },
                        child: const Text('Next'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 80),
                ],
              );
            },
          ),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () => _open(
        AddPaymentScreen(
          repository: widget.repository,
          billers: widget.billers,
        ),
      ),
      icon: const Icon(Icons.add),
      label: const Text('Add Payment'),
    ),
  );
}
