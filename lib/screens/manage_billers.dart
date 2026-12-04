import 'package:material_ui/material_ui.dart';

import '../models/biller.dart';
import '../services/biller_service.dart';
import 'edit_biller.dart';

class ManageBillersScreen extends StatefulWidget {
  const ManageBillersScreen({super.key, required this.repository});

  final BillerRepository repository;

  @override
  State<ManageBillersScreen> createState() => _ManageBillersScreenState();
}

class _ManageBillersScreenState extends State<ManageBillersScreen> {
  late Future<List<Biller>> _billers;

  @override
  void initState() {
    super.initState();
    _billers = widget.repository.load();
  }

  Future<void> _edit([Biller? biller]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            EditBillerScreen(repository: widget.repository, biller: biller),
      ),
    );
    if (changed == true && mounted) {
      setState(() {
        _billers = widget.repository.load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Manage Billers')),
      body: FutureBuilder<List<Biller>>(
        future: _billers,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unable to load billers.'),
                  TextButton(
                    onPressed: () => setState(() {
                      _billers = widget.repository.load();
                    }),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          final billers = snapshot.requireData;
          return ListView.builder(
            itemCount: billers.length,
            itemBuilder: (context, index) {
              final biller = billers[index];
              return ListTile(
                title: Text(biller.name),
                subtitle: Text(
                  '${biller.frequency.label} - ${biller.billDateLabel}'
                  '${(biller.frequency == BillerFrequency.quarterly || biller.frequency == BillerFrequency.yearly) && biller.startDate == null ? '\nChoose a first due date to enable bill occurrences.' : ''}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _edit(biller),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Add Biller'),
      ),
    );
  }
}
