import 'package:material_ui/material_ui.dart';

import '../models/biller.dart';
import '../services/auth_service.dart';
import '../services/biller_service.dart';
import '../services/payment_service.dart';
import 'edit_biller.dart';
import 'login.dart';
import 'manage_billers.dart';
import 'payment_list.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, this.billerRepository});

  final BillerRepository? billerRepository;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isLoggingOut = false;
  late final BillerRepository _billerRepository;
  late Future<List<Biller>> _billers;

  @override
  void initState() {
    super.initState();
    _billerRepository = widget.billerRepository ?? BillerService();
    _billers = _billerRepository.load();
  }

  Future<void> _logout() async {
    setState(() {
      _isLoggingOut = true;
    });

    try {
      await AuthService().logoutUser();
      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    } catch (error, stackTrace) {
      debugPrint('Logout failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to log out. Please try again.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingOut = false;
        });
      }
    }
  }

  Future<void> _openBillerScreen(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (context) => screen));
    if (mounted) {
      setState(() {
        _billers = _billerRepository.load();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smart Bill Reminder'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.payments),
            tooltip: 'Payments',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => PaymentListScreen(
                  repository: PaymentService(),
                  billers: _billerRepository,
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.manage_accounts),
            tooltip: 'Manage Billers',
            onPressed: () => _openBillerScreen(
              ManageBillersScreen(repository: _billerRepository),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _isLoggingOut ? null : _logout,
          ),
        ],
      ),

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
                      _billers = _billerRepository.load();
                    }),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          final billers = snapshot.requireData;
          return Padding(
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
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    FilledButton.icon(
                      onPressed: () => _openBillerScreen(
                        EditBillerScreen(repository: _billerRepository),
                      ),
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
                          leading: const Icon(
                            Icons.receipt,
                            color: Colors.blue,
                          ),

                          title: Text(billers[index].name),

                          trailing: const Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                          ),
                          onTap: () => _openBillerScreen(
                            EditBillerScreen(
                              repository: _billerRepository,
                              biller: billers[index],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
