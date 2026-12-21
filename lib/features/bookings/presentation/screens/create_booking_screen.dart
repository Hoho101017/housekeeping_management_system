import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_add.dart';
import 'package:housekeeping_management_system/features/customers/providers/customer_provider.dart';
import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';

//Helper function: calculate assignment hours
double? calculateServiceHours(String serviceTime) {
  final regex = RegExp(
    r'^([0-1]\d|2[0-3]):([0-5]\d)-([0-1]\d|2[0-3]):([0-5]\d)$',
  );

  final match = regex.firstMatch(serviceTime.trim());

  if (match == null) return null;

  final startHour = int.parse(match.group(1)!);
  final startMinute = int.parse(match.group(2)!);
  final endHour = int.parse(match.group(3)!);
  final endMinute = int.parse(match.group(4)!);

  final startMinutes = startHour * 60 + startMinute;
  final endMinutes = endHour * 60 + endMinute;

  if (endMinutes <= startMinutes) return null;

  return (endMinutes - startMinutes) / 60.0;
}

class CreateBookingScreen extends ConsumerStatefulWidget {
  final DateTime? preselectedDate;
  final String? preselectedSession;

  const CreateBookingScreen({
    super.key,
    this.preselectedDate,
    this.preselectedSession,
  });

  @override
  ConsumerState<CreateBookingScreen> createState() =>
      _CreateBookingScreenState();
}

// Create a new booking
class _CreateBookingScreenState extends ConsumerState<CreateBookingScreen> {
  static const Color primaryIndigo = AppColors.primaryIndigo;
  static const Color secondaryYellow = Color(0xFFFBC02D);

  final _serviceTimeController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController(text: '80');
  final _addressController = TextEditingController();
  final _notesController = TextEditingController();

  int? selectedCustomer;
  Set<int> selectedWorkers = {};
  DateTime? selectedPaymentDate;

  late DateTime selectedDate;
  late String selectedSession;

  String selectedPaymentStatus = 'Unpaid';
  String? selectedPaymentMethod;
  double? selectedPresetPrice = 80;
  bool isSaving = false;
  bool isFullDay = false;

  //for the purpose to display available workers in the list
  List<Map<String, dynamic>> availableWorkers = [];
  bool isLoadingWorkers = false;

  @override
  void dispose() {
    _priceController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    _serviceTimeController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();

    selectedDate = widget.preselectedDate ?? DateTime.now();

    selectedSession = widget.preselectedSession ?? '08:00-12:00';

    _serviceTimeController.text = selectedSession;

    // Load available workers when the screen opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      loadAvailableWorkers();
    });
  }

  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(customerProvider);
    final workers = ref.watch(workerProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FC),
      appBar: AppBar(
        foregroundColor: Colors.white,
        title: const Text(
          'Create Booking',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: customers.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('Error: $error')),
        data: (customerList) => workers.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stack) => Center(child: Text('Error: $error')),
          data: (workerList) => _buildForm(customerList, workerList),
        ),
      ),
    );
  }

  Widget _buildForm(
    List<Map<String, dynamic>> customers,
    List<Map<String, dynamic>> workers,
  ) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _sectionTitle('Customer Information'),

              IconButton(
                tooltip: 'Add New Customer',
                icon: const Icon(Icons.person_add_alt_1, color: primaryIndigo),
                onPressed: () async {
                  final result = await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AddCustomerPage()),
                  );

                  if (result == true) {
                    // Refresh the customer list immediately after successful insertion
                    ref.invalidate(customerProvider);

                    // also refresh the customer management list.
                    ref.invalidate(customerListProvider);
                  }
                },
              ),
            ],
          ),

          const SizedBox(height: 12),

          Autocomplete<Map<String, dynamic>>(
            displayStringForOption: (customer) =>
                customer['Customer_Name']?.toString() ?? 'Unnamed Customer',

            // Search customer function
            optionsBuilder: (TextEditingValue textEditingValue) {
              final query = textEditingValue.text.trim().toLowerCase();

              if (query.isEmpty) {
                return customers;
              }

              // Search customer using name or phone number
              return customers.where((customer) {
                final name =
                    customer['Customer_Name']?.toString().toLowerCase() ?? '';

                final phone =
                    customer['Customer_Phone']?.toString().toLowerCase() ?? '';

                return name.contains(query) || phone.contains(query);
              });
            },

            onSelected: (customer) {
              final customerId = (customer['Customer_ID'] as num).toInt();

              setState(() {
                selectedCustomer = customerId;

                _addressController.text =
                    customer['Customer_Address']?.toString() ?? '';
              });
            },

            fieldViewBuilder:
                (context, controller, focusNode, onFieldSubmitted) {
                  final selected = customers.where(
                    (customer) =>
                        (customer['Customer_ID'] as num).toInt() ==
                        selectedCustomer,
                  );

                  if (selected.isNotEmpty && controller.text.isEmpty) {
                    controller.text =
                        selected.first['Customer_Name']?.toString() ?? '';
                  }

                  return TextFormField(
                    controller: controller,
                    focusNode: focusNode,
                    decoration:
                        _decoration(
                          'Select Customer',
                          Icons.person_outline,
                        ).copyWith(
                          hintText: 'Search name or phone number',
                          suffixIcon: const Icon(
                            Icons.search,
                            color: AppColors.primaryIndigo,
                          ),
                        ),
                    validator: (_) => selectedCustomer == null
                        ? 'Please select a customer'
                        : null,
                  );
                },

            optionsViewBuilder: (context, onSelected, options) {
              return Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (context, index) {
                        final customer = options.elementAt(index);

                        // Options contain customer name and phone number
                        final name =
                            customer['Customer_Name']?.toString() ??
                            'Unnamed Customer';

                        final phone =
                            customer['Customer_Phone']?.toString() ??
                            'No phone number';

                        return ListTile(
                          leading: const Icon(
                            Icons.person_outline,
                            color: primaryIndigo,
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            phone,
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 13,
                            ),
                          ),
                          onTap: () => onSelected(customer),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 24),
          _sectionTitle('Booking Schedule'),
          const SizedBox(height: 12),

          _dateField(
            label: 'Service Date',
            date: selectedDate,
            onTap: _selectServiceDate,
          ),

          const SizedBox(height: 16),

          // Quick selection of standard service sessions
          DropdownButtonFormField<String>(
            initialValue: selectedSession,
            decoration: _decoration(
              'Select Standard Session',
              Icons.access_time,
            ),
            items: [
              if (selectedSession != '08:00-12:00' &&
                  selectedSession != '13:00-17:00' &&
                  selectedSession != '08:00-16:00')
                DropdownMenuItem(
                  value: selectedSession,
                  child: Text('Current time ($selectedSession)'),
                ),
              const DropdownMenuItem(
                value: '08:00-12:00',
                child: Text('Morning (8 AM – 12 PM)'),
              ),
              const DropdownMenuItem(
                value: '13:00-17:00',
                child: Text('Afternoon (1 PM – 5 PM)'),
              ),
              const DropdownMenuItem(
                value: '08:00-16:00',
                child: Text('Full Day (8 AM – 4 PM)'),
              ),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  selectedSession = value;
                  _serviceTimeController.text = value;
                });

                loadAvailableWorkers(); //refresh the worker list
              }
            },
          ),

          const SizedBox(height: 16),

          // Customisable service time
          TextFormField(
            controller: _serviceTimeController,
            keyboardType: TextInputType.datetime,
            decoration: _decoration('Service Time (Start-End)', Icons.schedule)
                .copyWith(
                  hintText: 'Example: 08:00-12:30',
                  helperText: '24-hour format. You can customise the time.',
                ),

            onChanged: (_) {
              setState(() {});

              loadAvailableWorkers();
            },

            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Please enter service time';
              }

              if (calculateServiceHours(value.trim()) == null) {
                return 'Enter a valid time range, e.g. 08:00-12:30';
              }

              return null;
            },
          ),

          const SizedBox(height: 16),

          Builder(
            builder: (context) {
              final hours = calculateServiceHours(
                _serviceTimeController.text.trim(),
              );

              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8EAF6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.timer_outlined,
                      color: AppColors.primaryIndigo,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      hours == null
                          ? 'Assignment Hours: --'
                          : 'Assignment Hours: ${hours.toStringAsFixed(1)} hours',
                      style: const TextStyle(
                        color: AppColors.primaryIndigo,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          const SizedBox(height: 24),
          _sectionTitle('Service Information'),
          const SizedBox(height: 12),

          _priceSelector(),

          const SizedBox(height: 16),

          TextFormField(
            controller: _addressController,
            maxLines: 2,
            decoration: _decoration(
              'Service Address',
              Icons.location_on_outlined,
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Please enter service address'
                : null,
          ),

          const SizedBox(height: 24),
          _sectionTitle('Payment Information'),
          const SizedBox(height: 12),

          DropdownButtonFormField<String>(
            initialValue: selectedPaymentStatus,
            isExpanded: true,
            decoration: _decoration('Payment Status', Icons.payments_outlined),
            items: const [
              DropdownMenuItem(value: 'Paid', child: Text('Paid')),
              DropdownMenuItem(value: 'Unpaid', child: Text('Unpaid')),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  selectedPaymentStatus = value;

                  if (value == 'Unpaid') {
                    selectedPaymentMethod = null;
                    selectedPaymentDate = null;
                  } else {
                    selectedPaymentDate ??= DateTime.now();
                  }
                });
              }
            },
          ),

          if (selectedPaymentStatus == 'Paid') ...[
            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              initialValue: selectedPaymentMethod,
              isExpanded: true,
              decoration: _decoration(
                'Payment Method',
                Icons.account_balance_wallet_outlined,
              ),
              items: const [
                DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                DropdownMenuItem(
                  value: 'Online Banking',
                  child: Text('Online Banking'),
                ),
                DropdownMenuItem(value: 'E-Wallet', child: Text('E-Wallet')),
              ],
              onChanged: (value) =>
                  setState(() => selectedPaymentMethod = value),
              validator: (value) =>
                  value == null ? 'Please select a payment method' : null,
            ),

            const SizedBox(height: 16),

            _dateField(
              label: 'Payment Date',
              date: selectedPaymentDate ?? DateTime.now(),
              onTap: _selectPaymentDate,
            ),
          ],

          const SizedBox(height: 24),
          _sectionTitle('Worker Assignment'),
          const SizedBox(height: 12),

          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: isLoadingWorkers
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : availableWorkers.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No available workers for this date and time.',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : Column(
                    children: availableWorkers.map((worker) {
                      final workerId = (worker['Worker_ID'] as num).toInt();
                      final workerName =
                          worker['Worker_Name']?.toString() ?? 'Unnamed Worker';
                      final isSelected = selectedWorkers.contains(workerId);

                      return CheckboxListTile(
                        value: isSelected,
                        activeColor: primaryIndigo,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(workerName),
                        onChanged: (bool? checked) {
                          setState(() {
                            if (checked == true) {
                              selectedWorkers.add(workerId);
                            } else {
                              selectedWorkers.remove(workerId);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 24),
          _sectionTitle('Additional Notes'),
          const SizedBox(height: 12),

          TextFormField(
            controller: _notesController,
            maxLines: 4,
            decoration: _decoration(
              'Enter booking notes (optional)',
              Icons.notes,
            ),
          ),

          const SizedBox(height: 30),

          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: isSaving ? null : _saveBooking,
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryIndigo,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: isSaving
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text(
                      'Create Booking',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _priceSelector() {
    const prices = [80.0, 85.0, 160.0];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Service Price (RM)',
          style: TextStyle(color: primaryIndigo, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: prices.map((price) {
            final isSelected = selectedPresetPrice == price;

            return ChoiceChip(
              label: Text('RM ${price.toStringAsFixed(0)}'),
              selected: isSelected,
              selectedColor: secondaryYellow,
              labelStyle: TextStyle(
                color: primaryIndigo,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              onSelected: (_) {
                setState(() {
                  selectedPresetPrice = price;
                  _priceController.text = price.toStringAsFixed(0);
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _priceController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _decoration(
            'Enter or customise price',
            Icons.payments_outlined,
          ),
          onChanged: (_) {
            final enteredPrice = double.tryParse(_priceController.text);

            setState(() {
              selectedPresetPrice = prices.contains(enteredPrice)
                  ? enteredPrice
                  : null;
            });
          },
          validator: (value) {
            final price = double.tryParse(value?.trim() ?? '');

            if (price == null || price <= 0) {
              return 'Enter a valid price greater than RM0';
            }

            return null;
          },
        ),
      ],
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: primaryIndigo,
        fontSize: 16,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  InputDecoration _decoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: primaryIndigo),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: Colors.grey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: primaryIndigo, width: 1.5),
      ),
    );
  }

  Widget _dateField({
    required String label,
    required DateTime date,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: _decoration(label, Icons.calendar_today),
        child: Text(
          '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/'
          '${date.year}',
        ),
      ),
    );
  }

  // Display only available Maid workers in the list
  int _workerLoadRequest = 0;

  Future<void> loadAvailableWorkers() async {
    final serviceTime = _serviceTimeController.text.trim();

    // Do not query using an invalid or incomplete time range
    if (calculateServiceHours(serviceTime) == null) {
      setState(() {
        availableWorkers = [];
        selectedWorkers.clear();
        isLoadingWorkers = false;
      });
      return;
    }

    final requestId = ++_workerLoadRequest;

    setState(() {
      isLoadingWorkers = true;
    });

    try {
      final repository = ref.read(bookingRepositoryProvider);

      final allWorkers = await repository.getWorkers();

      final List<Map<String, dynamic>> filteredWorkers = [];

      for (final worker in allWorkers) {
        // Only display active workers with type 'Maid'
        final workerType = worker['Worker_Type']
            ?.toString()
            .trim()
            .toLowerCase();

        final isActive = worker['Is_Active'] == true;

        if (workerType != 'maid' || !isActive) continue;

        final workerId = (worker['Worker_ID'] as num).toInt();

        // Check availability for the selected session
        final firstSessionAvailable = await repository.isWorkerAvailable(
          workerId: workerId,
          serviceDate: selectedDate,
          serviceTime: serviceTime,
        );

        if (!firstSessionAvailable) continue;

        filteredWorkers.add(worker);
      }

      if (!mounted || requestId != _workerLoadRequest) return;

      setState(() {
        availableWorkers = filteredWorkers;

        final availableIds = availableWorkers
            .map((worker) => (worker['Worker_ID'] as num).toInt())
            .toSet();

        // Keep only workers who are still available.
        selectedWorkers.removeWhere((id) => !availableIds.contains(id));
      });
    } catch (e) {
      if (!mounted || requestId != _workerLoadRequest) return;

      debugPrint('Error loading available workers: $e');

      setState(() {
        availableWorkers = [];
      });
    } finally {
      if (mounted && requestId == _workerLoadRequest) {
        setState(() {
          isLoadingWorkers = false;
        });
      }
    }
  }

  Future<void> _selectServiceDate() async {
    final today = DateTime.now();
    final maximumDate = DateTime(
      today.year,
      today.month + 2, //can only book services within these 3 months
      today.day,
    );

    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: maximumDate,
    );

    if (date != null) {
      setState(() => selectedDate = date);

      /*refresh the available worker list
      whenever the admin changes the booking date.*/
      loadAvailableWorkers();
    }
  }

  Future<void> _selectPaymentDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: selectedPaymentDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (date != null) {
      setState(() => selectedPaymentDate = date);
    }
  }

  Future<void> _saveBooking() async {
    // Prevent this method from running more than once
    if (isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    // Capture the final values before starting asynchronous operations.
    final int customerId = selectedCustomer!;
    final List<int> workerIds = selectedWorkers.toList();
    final DateTime finalServiceDate = selectedDate;
    final String finalServiceTime = _serviceTimeController.text.trim();

    final double finalServicePrice = double.parse(_priceController.text.trim());

    final String finalServiceAddress = _addressController.text.trim();

    final String? finalNotes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();

    final DateTime? finalPaymentDate = selectedPaymentStatus == 'Paid'
        ? selectedPaymentDate
        : null;

    final String? finalPaymentMethod = selectedPaymentStatus == 'Paid'
        ? selectedPaymentMethod
        : null;

    setState(() {
      isSaving = true;
    });

    try {
      final repository = ref.read(bookingRepositoryProvider);

      // Calculate assignment hours using BookingRepository.
      final double assignmentHours = repository.calculateAssignmentHours(
        finalServiceTime,
      );

      // Create payment
      final paymentId = await repository.createPayment(
        paymentDate: finalPaymentDate,
        paymentMethod: finalPaymentMethod,
        paymentStatus: selectedPaymentStatus,
      );

      // Create the first booking
      final bookingId = await repository.createBooking(
        customerId: customerId,
        paymentId: paymentId,
        serviceDate: finalServiceDate,
        serviceTime: finalServiceTime,
        servicePrice: finalServicePrice,
        serviceAddress: finalServiceAddress,
        additionalNotes: finalNotes,
      );

      // Assign all selected workers
      if (workerIds.isNotEmpty) {
        await repository.assignWorkers(
          bookingId: bookingId,
          workerIds: workerIds,
          serviceDate: finalServiceDate,
          serviceTime: finalServiceTime,
          assignmentHours: assignmentHours,
        );
      }

      ref.invalidate(bookingProvider);
      ref.invalidate(workerProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Booking created successfully!')),
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to create booking: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }
}

// EDIT BOOKING SCREEN
class EditBookingScreen extends ConsumerStatefulWidget {
  final Booking booking;

  const EditBookingScreen({super.key, required this.booking});

  @override
  ConsumerState<EditBookingScreen> createState() => _EditBookingScreenState();
}

// Edit booking
class _EditBookingScreenState extends ConsumerState<EditBookingScreen> {
  static const Color primaryIndigo = AppColors.primaryIndigo;

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _serviceTimeController;
  late final TextEditingController _priceController;
  late final TextEditingController _addressController;
  late final TextEditingController _notesController;

  late DateTime selectedDate;
  late String selectedSession;
  late int selectedCustomer;

  // Payment information
  DateTime? selectedPaymentDate;
  String? selectedPaymentMethod;
  bool markAsPaid = false;

  bool get isAlreadyPaid =>
      widget.booking.paymentStatus.toLowerCase() == 'paid';

  bool isSaving = false;

  @override
  void initState() {
    super.initState();

    final booking = widget.booking;

    _serviceTimeController = TextEditingController(text: booking.serviceTime);

    _priceController = TextEditingController(
      text: booking.servicePrice.toString(),
    );

    _addressController = TextEditingController(text: booking.serviceAddress);

    _notesController = TextEditingController(
      text: booking.additionalNotes ?? '',
    );

    selectedDate = booking.serviceDate;
    selectedSession = booking.serviceTime;
    selectedCustomer = booking.customerId;
  }

  @override
  void dispose() {
    _serviceTimeController.dispose();
    _priceController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(customerProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FC),
      appBar: AppBar(
        foregroundColor: Colors.white,
        title: const Text('Edit Booking'),
      ),
      body: customers.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text('$error')),
        data: (customerList) => Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              DropdownButtonFormField<int>(
                initialValue: selectedCustomer,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Customer',
                  prefixIcon: Icon(
                    Icons.person_outline,
                    color: AppColors.primaryIndigo,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                items: customerList.map((customer) {
                  return DropdownMenuItem<int>(
                    value: (customer['Customer_ID'] as num).toInt(),
                    child: Text(
                      customer['Customer_Name']?.toString() ?? 'Customer',
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => selectedCustomer = value);
                  }
                },
              ),

              const SizedBox(height: 16),

              ListTile(
                tileColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                title: const Text('Service Date'),
                subtitle: Text(
                  '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                ),
                trailing: const Icon(Icons.calendar_today),
                onTap: _selectDate,
              ),

              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                initialValue: selectedSession,
                decoration: const InputDecoration(
                  labelText: 'Select Standard Session',
                  prefixIcon: Icon(
                    Icons.access_time,
                    color: AppColors.primaryIndigo,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                items: [
                  // Preserve existing custom time if it is not a standard session.
                  if (selectedSession != '08:00-12:00' &&
                      selectedSession != '13:00-17:00' &&
                      selectedSession != '08:00-16:00')
                    DropdownMenuItem(
                      value: selectedSession,
                      child: Text('Current time ($selectedSession)'),
                    ),
                  const DropdownMenuItem(
                    value: '08:00-12:00',
                    child: Text('Morning (8 AM – 12 PM)'),
                  ),
                  const DropdownMenuItem(
                    value: '13:00-17:00',
                    child: Text('Afternoon (1 PM – 5 PM)'),
                  ),
                  const DropdownMenuItem(
                    value: '08:00-16:00',
                    child: Text('Full Day (8 AM – 4 PM)'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      selectedSession = value;
                      _serviceTimeController.text = value;
                    });
                  }
                },
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _serviceTimeController,
                keyboardType: TextInputType.datetime,
                decoration: const InputDecoration(
                  labelText: 'Service Time (Start-End)',
                  hintText: 'Example: 08:00-12:30',
                  helperText: '24-hour format. You can customise the time.',
                  prefixIcon: Icon(
                    Icons.schedule,
                    color: AppColors.primaryIndigo,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),

                onChanged: (_) {
                  setState(() {});
                },

                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter service time';
                  }

                  if (calculateServiceHours(value.trim()) == null) {
                    return 'Enter a valid time range, e.g. 08:00-12:30';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 10),

              Builder(
                builder: (context) {
                  final hours = calculateServiceHours(
                    _serviceTimeController.text.trim(),
                  );

                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8EAF6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.timer_outlined,
                          color: AppColors.primaryIndigo,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          hours == null
                              ? 'Assignment Hours: --'
                              : 'Assignment Hours: ${hours.toStringAsFixed(1)} hours',
                          style: const TextStyle(
                            color: AppColors.primaryIndigo,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Service Price (RM)',
                  filled: true,
                  fillColor: Colors.white,
                ),
                validator: (value) {
                  final price = double.tryParse(value ?? '');

                  return price == null || price < 0
                      ? 'Enter a valid price'
                      : null;
                },
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _addressController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Service Address',
                  filled: true,
                  fillColor: Colors.white,
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Address is required'
                    : null,
              ),

              const SizedBox(height: 20),

              // Payment Information
              const Text(
                'Payment Information',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: primaryIndigo,
                ),
              ),

              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Payment Status',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          isAlreadyPaid || markAsPaid ? 'Paid' : 'Unpaid',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isAlreadyPaid || markAsPaid
                                ? Colors.green
                                : Colors.orange,
                          ),
                        ),
                      ],
                    ),

                    if (!isAlreadyPaid) ...[
                      const SizedBox(height: 12),

                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Mark payment as Paid'),
                        value: markAsPaid,
                        activeColor: primaryIndigo,
                        onChanged: (value) {
                          setState(() {
                            markAsPaid = value ?? false;

                            if (!markAsPaid) {
                              selectedPaymentDate = null;
                              selectedPaymentMethod = null;
                            }
                          });
                        },
                      ),

                      if (markAsPaid) ...[
                        const SizedBox(height: 12),

                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Payment Date'),
                          subtitle: Text(
                            selectedPaymentDate == null
                                ? 'Select payment date'
                                : '${selectedPaymentDate!.day}/${selectedPaymentDate!.month}/${selectedPaymentDate!.year}',
                          ),
                          trailing: const Icon(Icons.calendar_today),
                          onTap: _selectPaymentDate,
                        ),

                        const SizedBox(height: 12),

                        DropdownButtonFormField<String>(
                          initialValue: selectedPaymentMethod,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Payment Method',
                            prefixIcon: Icon(
                              Icons.payment,
                              color: AppColors.primaryIndigo,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'Cash',
                              child: Text('Cash'),
                            ),
                            DropdownMenuItem(
                              value: 'Online Banking',
                              child: Text('Online Banking'),
                            ),
                            DropdownMenuItem(
                              value: 'E-Wallet',
                              child: Text('E-Wallet'),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              selectedPaymentMethod = value;
                            });
                          },
                        ),
                      ],
                    ] else ...[
                      const SizedBox(height: 8),
                      const Text(
                        'This payment has already been completed and cannot be modified.',
                        style: TextStyle(color: Colors.green, fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _notesController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Additional Notes',
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),

              const SizedBox(height: 28),

              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: isSaving ? null : _saveChanges,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryIndigo,
                    foregroundColor: Colors.white,
                  ),
                  child: isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Save Changes'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _selectDate() async {
    final today = DateTime.now();
    final maximumDate = DateTime(
      today.year,
      today.month + 2, //can only book services within these 3 months
      today.day,
    );

    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: maximumDate,
    );

    if (date != null) {
      setState(() => selectedDate = date);
    }
  }

  Future<void> _selectPaymentDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (picked != null) {
      setState(() {
        selectedPaymentDate = picked;
      });
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;

    if (markAsPaid) {
      if (selectedPaymentDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select the payment date')),
        );
        return;
      }

      if (selectedPaymentMethod == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select the payment method')),
        );
        return;
      }
    }

    // Get the customised service time
    final finalServiceTime = _serviceTimeController.text.trim();

    setState(() => isSaving = true);

    try {
      final repository = ref.read(bookingRepositoryProvider);

      // Calculate the actual assignment hours
      final assignmentHours = repository.calculateAssignmentHours(
        finalServiceTime,
      );

      /// Update booking information
      await repository.updateBooking(
        bookingId: widget.booking.bookingId,
        customerId: selectedCustomer,
        serviceDate: selectedDate,
        serviceTime: finalServiceTime,
        servicePrice: double.parse(_priceController.text.trim()),
        serviceAddress: _addressController.text.trim(),
        additionalNotes: _notesController.text.trim(),
      );

      // Update payment information if admin marks it as Paid
      if (!isAlreadyPaid && markAsPaid) {
        await repository.updatePayment(
          paymentId: widget.booking.paymentId,
          paymentStatus: 'Paid',
          paymentDate: selectedPaymentDate!,
          paymentMethod: selectedPaymentMethod!,
        );
      }

      // Update the assignment hours if workers is already assigned.
      // This also checks the workers availability for the new time.
      if (widget.booking.workerIds.isNotEmpty) {
        await repository.assignWorkers(
          bookingId: widget.booking.bookingId,
          workerIds: widget.booking.workerIds,
          serviceDate: selectedDate,
          serviceTime: finalServiceTime,
          assignmentHours: assignmentHours,
        );
      }

      ref.invalidate(bookingProvider);
      ref.invalidate(workerProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Booking updated successfully!')),
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update booking: $error')),
      );
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }
}
