import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/customers/data/customer.dart';
import 'package:housekeeping_management_system/features/customers/providers/customer_provider.dart';

// Theme colour used
const Color _primaryIndigo = AppColors.primaryIndigo;
const Color _lightIndigo = Color(0xFFE8EAF6);
const Color _background = Color(0xFFF5F6FC);
const Color _greyText = Color(0xFF757B91);

class AddCustomerPage extends ConsumerStatefulWidget {
  const AddCustomerPage({super.key});

  @override
  ConsumerState<AddCustomerPage> createState() => _AddCustomerPageState();
}

class _AddCustomerPageState extends ConsumerState<AddCustomerPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _referralController = TextEditingController();
  final _specialRequestController = TextEditingController();
  final _priceController = TextEditingController();

  CustomerType _selectedType = CustomerType.normal;

  String? _serviceFrequency;
  String? _preferredDay;

  // Allow admin to set regular customer's preferred time
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;

  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _referralController.dispose();
    _specialRequestController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _greyText),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _lightIndigo),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _primaryIndigo, width: 1.5),
      ),
    );
  }

  void _changeCustomerType(CustomerType? value) {
    if (value == null) return;

    setState(() {
      _selectedType = value;

      // Reset type-specific selections when changing customer type
      _serviceFrequency = null;
      _startTime = null;
      _endTime = null;
    });
  }

  // Allow admin to pick time for preferred service start and end time
  Future<void> _pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _startTime ?? const TimeOfDay(hour: 9, minute: 0),
    );

    if (picked != null) {
      setState(() => _startTime = picked);
    }
  }

  Future<void> _pickEndTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _endTime ?? const TimeOfDay(hour: 12, minute: 0),
    );

    if (picked != null) {
      setState(() => _endTime = picked);
    }
  }

  // Time in the format HH:MM
  String _toDbTime(TimeOfDay time) {
    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _addCustomer() async {
    if (!_formKey.currentState!.validate()) return;

    final priceText = _priceController.text.trim();
    final price = priceText.isEmpty ? null : double.tryParse(priceText);

    if (priceText.isNotEmpty && price == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid default price.')),
      );
      return;
    }

    if (_selectedType == CustomerType.regular) {
      if (_startTime == null || _endTime == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select both start and end times.'),
          ),
        );
        return;
      }

      final startMinutes = _startTime!.hour * 60 + _startTime!.minute;

      final endMinutes = _endTime!.hour * 60 + _endTime!.minute;

      if (endMinutes <= startMinutes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('End time must be later than start time.'),
          ),
        );
        return;
      }
    }

    final customer = CustomerDetail(
      id: 0,
      name: _nameController.text.trim(),
      phone: _phoneController.text.replaceAll(RegExp(r'[^0-9]'), ''),
      address: _addressController.text.trim(),
      type: _selectedType,
      referralSource: _selectedType == CustomerType.normal
          ? (_referralController.text.trim().isEmpty
                ? null
                : _referralController.text.trim())
          : null,
      serviceFrequency: _selectedType == CustomerType.regular
          ? _serviceFrequency
          : null,
      preferredDay: _selectedType == CustomerType.regular
          ? _preferredDay
          : null,
      preferredTime: _selectedType == CustomerType.regular
          ? '${_toDbTime(_startTime!).substring(0, 5)}-'
                '${_toDbTime(_endTime!).substring(0, 5)}'
          : null,
      specialRequest: _selectedType == CustomerType.regular
          ? (_specialRequestController.text.trim().isEmpty
                ? null
                : _specialRequestController.text.trim())
          : null,
      defaultPrice: _selectedType == CustomerType.regular ? price : null,
    );

    setState(() => _isLoading = true);

    try {
      await ref.read(customerRepositoryProvider).add(customer);

      // Refresh the customer list immediately after successful insertion
      ref.invalidate(customerListProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Customer added successfully!'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, true);
    } on DuplicatePhoneException {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This phone number is already registered.'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add customer: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: _primaryIndigo,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text(
          'Add Customer',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionTitle('Customer Information'),

                TextFormField(
                  controller: _nameController,
                  decoration: _decoration('Customer Name'),
                  textCapitalization: TextCapitalization.words,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter customer name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _phoneController,
                  decoration: _decoration('Phone Number'),
                  keyboardType: TextInputType.phone,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter phone number';
                    }

                    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');

                    if (digits.length < 9 || digits.length > 11) {
                      return 'Please enter a valid phone number';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _addressController,
                  decoration: _decoration('Address'),
                  maxLines: 3,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter customer address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                DropdownButtonFormField<CustomerType>(
                  initialValue: _selectedType,
                  decoration: _decoration('Customer Type'),
                  items: const [
                    DropdownMenuItem(
                      value: CustomerType.normal,
                      child: Text('Normal Customer'),
                    ),
                    DropdownMenuItem(
                      value: CustomerType.regular,
                      child: Text('Regular Customer'),
                    ),
                  ],
                  onChanged: _changeCustomerType,
                ),

                const SizedBox(height: 24),

                if (_selectedType == CustomerType.normal) ...[
                  _buildSectionTitle('Normal Customer Details'),

                  TextFormField(
                    controller: _referralController,
                    decoration: _decoration('Referral Source'),
                  ),
                ],

                if (_selectedType == CustomerType.regular) ...[
                  _buildSectionTitle('Regular Customer Details'),

                  DropdownButtonFormField<String>(
                    initialValue: _serviceFrequency,
                    decoration: _decoration('Service Frequency'),
                    hint: const Text('Select service frequency'),
                    items: serviceFrequencies.map((frequency) {
                      return DropdownMenuItem(
                        value: frequency,
                        child: Text(frequency),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() => _serviceFrequency = value);
                    },
                  ),
                  const SizedBox(height: 16),

                  DropdownButtonFormField<String>(
                    initialValue: _preferredDay,
                    decoration: _decoration('Preferred Day'),
                    hint: const Text('Select preferred day'),
                    items: weekdays.map((day) {
                      return DropdownMenuItem(value: day, child: Text(day));
                    }).toList(),
                    onChanged: (value) {
                      setState(() => _preferredDay = value);
                    },
                  ),
                  const SizedBox(height: 16),

                  // Preferred start and end Time
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Start time
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _pickStartTime,
                        child: InputDecorator(
                          decoration: _decoration('Start Time').copyWith(
                            suffixIcon: const Icon(
                              Icons.schedule_rounded,
                              color: _primaryIndigo,
                            ),
                          ),
                          child: Text(
                            _startTime == null
                                ? 'Select start time'
                                : _startTime!.format(context),
                            style: TextStyle(
                              fontSize: 16,
                              color: _startTime == null
                                  ? _greyText
                                  : Colors.black,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // End time
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _pickEndTime,
                        child: InputDecorator(
                          decoration: _decoration('End Time').copyWith(
                            suffixIcon: const Icon(
                              Icons.schedule_rounded,
                              color: _primaryIndigo,
                            ),
                          ),
                          child: Text(
                            _endTime == null
                                ? 'Select end time'
                                : _endTime!.format(context),
                            style: TextStyle(
                              fontSize: 16,
                              color: _endTime == null
                                  ? _greyText
                                  : Colors.black,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _specialRequestController,
                    decoration: _decoration('Special Request'),
                    maxLines: 3,
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _priceController,
                    decoration: _decoration('Default Price (RM)'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) {
                      if (value != null && value.trim().isNotEmpty) {
                        if (double.tryParse(value.trim()) == null ||
                            double.parse(value.trim()) < 0) {
                          return 'Please enter a valid price';
                        }
                      }
                      return null;
                    },
                  ),
                ],

                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _addCustomer,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryIndigo,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Add Customer',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
