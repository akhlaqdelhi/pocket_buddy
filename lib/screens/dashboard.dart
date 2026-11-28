import 'package:material_ui/material_ui.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final List<String> billers = [
    'Electricity Bill',
    'Internet Bill',
    'Mobile Recharge',
  ];

  void addBiller() {
    final controller = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Add New Biller'),

        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Biller Name',
            hintText: 'Enter biller name',
          ),
        ),

        actions: [
          TextButton(
            onPressed: () {
              controller.dispose();
              Navigator.pop(dialogContext);
            },
            child: const Text('Cancel'),
          ),

          FilledButton(
            onPressed: () {
              final name = controller.text.trim();

              if (name.isNotEmpty) {
                setState(() {
                  billers.add(name);
                });
              }

              controller.dispose();
              Navigator.pop(dialogContext);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Bill Reminder'),
        centerTitle: true,
      ),

      body: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const Text(
              'Welcome!',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 8),

            const Text('Manage your bills and never miss a payment.'),

            const SizedBox(height: 24),

            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.receipt_long,
                  size: 35,
                  color: Colors.blue,
                ),

                title: const Text('Registered Billers'),

                subtitle: Text('${billers.length} billers'),
              ),
            ),

            const SizedBox(height: 20),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,

              children: [
                const Text(
                  'My Billers',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                FilledButton.icon(
                  onPressed: addBiller,
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
              ],
            ),

            const SizedBox(height: 12),

            Expanded(
              child: ListView.builder(
                itemCount: billers.length,

                itemBuilder: (context, index) {
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.receipt, color: Colors.blue),

                      title: Text(billers[index]),

                      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
