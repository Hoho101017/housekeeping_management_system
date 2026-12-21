import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_detail.dart';
import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_add.dart';
import 'package:housekeeping_management_system/features/customers/data/customer.dart';
import 'package:housekeeping_management_system/features/customers/providers/customer_provider.dart';

// Theme Colour Used
const Color _primaryIndigo = AppColors.primaryIndigo;
const Color _lightIndigo = Color(0xFFE8EAF6);
const Color _background = Color(0xFFF5F6FC);
const Color _darkText = Color(0xFF263238);
const Color _greyText = Color(0xFF757B91);

// Customer Profile in list form
// include customer card and search function
class CustomerProfilePage extends ConsumerStatefulWidget {
  const CustomerProfilePage({super.key});

  @override
  ConsumerState<CustomerProfilePage> createState() =>
      _CustomerProfilePageState();
}

class _CustomerProfilePageState extends ConsumerState<CustomerProfilePage> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(customerSearchQueryProvider),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(customerListProvider);
    try {
      await ref.read(customerListProvider.future);
    } catch (_) {
      // The error state is shown by the list itself
    }
  }

  void _openDetails(CustomerSummary customer) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerProfileDetailsPage(customerId: customer.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(visibleCustomersProvider);
    final query = ref.watch(customerSearchQueryProvider);

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Customer Profile',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Add Customer',
            icon: const Icon(Icons.person_add_alt_1),
            onPressed: () async {
              final result = await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AddCustomerPage()),
              );

              if (result == true) {
                await _refresh();
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: ref.read(customerSearchQueryProvider.notifier).set,
                decoration: InputDecoration(
                  hintText: 'Search name or phone',
                  hintStyle: const TextStyle(color: _greyText),
                  prefixIcon: const Icon(Icons.search, color: _primaryIndigo),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close, color: _greyText),
                          onPressed: () {
                            _searchController.clear();
                            ref
                                .read(customerSearchQueryProvider.notifier)
                                .set('');
                          },
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: _primaryIndigo,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: customers.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: _primaryIndigo),
                ),
                error: (_, _) => LoadErrorView(
                  message: 'Could not load customers.',
                  onRetry: _refresh,
                ),
                data: (items) => RefreshIndicator(
                  color: _primaryIndigo,
                  onRefresh: _refresh,
                  child: items.isEmpty
                      ? _EmptyList(searching: query.trim().isNotEmpty)
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) => CustomerCard(
                            customer: items[index],
                            onTap: () => _openDetails(items[index]),
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// One card per customer, initial avater, name, phone,
// and the 'R' label for regular customers
class CustomerCard extends StatelessWidget {
  const CustomerCard({super.key, required this.customer, required this.onTap});

  final CustomerSummary customer;
  final VoidCallback onTap;

  String get _initial {
    final name = customer.name.trim();
    if (name.isEmpty) return '?';
    return String.fromCharCode(name.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: _primaryIndigo.withValues(alpha: 0.08),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: _lightIndigo,
                child: Text(
                  _initial,
                  style: const TextStyle(
                    color: _primaryIndigo,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: _darkText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatPhone(customer.phone),
                      style: const TextStyle(fontSize: 13, color: _greyText),
                    ),
                  ],
                ),
              ),
              if (customer.type == CustomerType.regular) ...[
                const SizedBox(width: 8),
                const RegularBadge(),
              ],
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: _greyText),
            ],
          ),
        ),
      ),
    );
  }
}

/// Scrollable even when empty so pull-to-refresh still works.
class _EmptyList extends StatelessWidget {
  const _EmptyList({required this.searching});

  final bool searching;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 96),
        const Icon(Icons.people_alt_rounded, size: 56, color: _lightIndigo),
        const SizedBox(height: 12),
        Center(
          child: Text(
            searching ? 'No customers match your search.' : 'No customers yet.',
            style: const TextStyle(fontSize: 15, color: _greyText),
          ),
        ),
      ],
    );
  }
}
