import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/customers/data/customer.dart';
import 'package:housekeeping_management_system/features/customers/providers/customer_provider.dart';

// Used for auto scheduling purpose
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';
import 'package:housekeeping_management_system/features/bookings/data/auto_scheduling.dart';

// Theme Colour used
const Color _primaryIndigo = AppColors.primaryIndigo;
const Color _darkIndigo = AppColors.darkIndigo;
const Color _secondaryYellow = Color(0xFFFBC02D);
const Color _lightYellow = Color(0xFFFFF8E1);
const Color _background = Color(0xFFF5F6FC);
const Color _darkText = Color(0xFF263238);
const Color _greyText = Color(0xFF757B91);

// Validate name (name must be filled)

String? validateCustomerName(String? value) {
  if ((value ?? '').trim().isEmpty) return 'Name is required';
  return null;
}

// 9-11 digits with optional dashes
String? validateCustomerPhone(String? value) {
  final digits = (value ?? '').replaceAll('-', '').trim();
  if (digits.isEmpty) return 'Phone is required';
  if (!RegExp(r'^\d{9,11}$').hasMatch(digits)) {
    return 'Use 9-11 digits, e.g. 012-3456789';
  }
  return null;
}

String? validateCustomerAddress(String? value) {
  if ((value ?? '').trim().isEmpty) return 'Address is required';
  return null;
}

String? validateDefaultPrice(String? value) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return null;
  final price = double.tryParse(text);
  if (price == null || price < 0) return 'Enter a valid price';
  return null;
}

/// The 'R'' label for regular customers
class RegularBadge extends StatelessWidget {
  const RegularBadge({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Regular customer',
      child: Semantics(
        label: 'Regular customer',
        excludeSemantics: true,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: _secondaryYellow,
          ),
          child: Text(
            'R',
            style: TextStyle(
              fontSize: size * 0.55,
              fontWeight: FontWeight.bold,
              color: _darkIndigo,
            ),
          ),
        ),
      ),
    );
  }
}

// Error message with a Retry button
class LoadErrorView extends StatelessWidget {
  const LoadErrorView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 48, color: _greyText),
          const SizedBox(height: 12),
          Text(message, style: const TextStyle(fontSize: 15, color: _darkText)),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _primaryIndigo,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: _primaryIndigo,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

// Gradient banner at the top: avatar, name and customer type.
class _HeaderBanner extends StatelessWidget {
  const _HeaderBanner(this.detail);

  final CustomerDetail detail;

  @override
  Widget build(BuildContext context) {
    final regular = detail.isRegular;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_primaryIndigo, AppColors.appBar],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _primaryIndigo.withValues(alpha: 0.18),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          const CircleAvatar(
            radius: 38,
            backgroundColor: Colors.white,
            child: Icon(Icons.person_rounded, size: 44, color: _primaryIndigo),
          ),
          const SizedBox(height: 12),
          Text(
            detail.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: regular
                  ? _secondaryYellow
                  : Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              regular ? 'R  Regular customer' : 'Normal customer',
              style: TextStyle(
                color: regular ? _darkIndigo : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shadowColor: _primaryIndigo.withValues(alpha: 0.08),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: _darkText,
              ),
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, this.value});

  final IconData icon;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final isEmpty = value == null || value!.trim().isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _lightYellow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: _primaryIndigo),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 12, color: _greyText),
                ),
                const SizedBox(height: 2),
                Text(
                  isEmpty ? 'Not set' : value!,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isEmpty ? _greyText : _darkText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

InputDecoration _fieldDecoration(String label) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    labelText: label,
    labelStyle: const TextStyle(color: _greyText),
    floatingLabelStyle: const TextStyle(color: _primaryIndigo),
    filled: true,
    fillColor: _background,
    border: border(Colors.transparent),
    enabledBorder: border(Colors.transparent),
    focusedBorder: border(_primaryIndigo, 1.5),
  );
}

class CustomerProfileDetailsPage extends ConsumerStatefulWidget {
  const CustomerProfileDetailsPage({super.key, required this.customerId});

  final int customerId;

  @override
  ConsumerState<CustomerProfileDetailsPage> createState() =>
      _CustomerProfileDetailsPageState();
}

class _CustomerProfileDetailsPageState
    extends ConsumerState<CustomerProfileDetailsPage> {
  final _formKey = GlobalKey<FormState>();
  final _id = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _referral = TextEditingController();
  final _request = TextEditingController();
  final _price = TextEditingController();

  CustomerType _type = CustomerType.normal;
  String? _frequency;
  String? _day;
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;

  bool _editing = false;
  bool _saving = false;

  // --------------------Used for Auto scheduling (start)-----------------------
  final AutoSchedulingService _autoSchedulingService = AutoSchedulingService();
  String? _autoScheduleId;

  bool _isScheduleStatusLoading = true;
  bool _isScheduleProcessing = false;

  @override
  void initState() {
    super.initState();
    _loadAutoScheduleStatus();
  }

  Future<void> _loadAutoScheduleStatus() async {
    try {
      final scheduleId = await _autoSchedulingService.getActiveScheduleId(
        widget.customerId,
      );

      if (!mounted) return;

      setState(() {
        _autoScheduleId = scheduleId;
        _isScheduleStatusLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isScheduleStatusLoading = false;
      });

      _showMessage(context, 'Unable to load auto scheduling status: $e');
    }
  }

  Future<void> _activateAutoScheduling() async {
    // Ask admin to select the starting date
    final selectedStartDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Select Auto Scheduling Start Date',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _primaryIndigo,
              onPrimary: Colors.white,
              onSurface: _primaryIndigo,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedStartDate == null || !mounted) return;

    setState(() {
      _isScheduleProcessing = true;
    });

    try {
      final result = await _autoSchedulingService.activateSchedule(
        customerId: widget.customerId,
        startDate: selectedStartDate,
      );

      if (!mounted) return;

      setState(() {
        _autoScheduleId = result.scheduleId;
        _isScheduleProcessing = false;
      });

      // Refresh booking timetable to get latest update
      ref.invalidate(bookingProvider);

      _showMessage(
        context,
        'Auto scheduling activated successfully! '
        '${result.bookingCount} bookings created. ',
      );

      // Handle worker availability issue
    } on AutoScheduleWorkerAvailabilityException catch (e) {
      if (!mounted) return;

      setState(() {
        _isScheduleProcessing = false;
      });

      final messages = e.unavailableDates
          .map((date) {
            return '${date.day.toString().padLeft(2, '0')}/'
                '${date.month.toString().padLeft(2, '0')}/'
                '${date.year}';
          })
          .join('\n');

      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('No Available Workers'),
          content: Text(
            'Auto scheduling cannot be activated because '
            'no active workers are available for the following dates '
            'during ${e.requestedServiceTime}:\n\n'
            '$messages\n\n'
            'Please review the worker assignments before trying again.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isScheduleProcessing = false;
      });

      _showMessage(context, 'Unable to activate auto scheduling: $e');
    }
  }

  void _showAutoScheduleConflictDialog(
    AutoScheduleConflictException exception,
  ) {
    final conflicts = exception.conflicts;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Booking Conflicts Found'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Auto scheduling cannot be activated because '
                    'some generated bookings overlap with existing '
                    'bookings for this customer.',
                  ),
                  const SizedBox(height: 16),
                  ...conflicts.map((conflict) {
                    final date =
                        '${conflict.date.day.toString().padLeft(2, '0')}/'
                        '${conflict.date.month.toString().padLeft(2, '0')}/'
                        '${conflict.date.year}';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Date: $date',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Existing time: '
                              '${conflict.existingServiceTime}',
                            ),
                            Text(
                              'Requested time: '
                              '${conflict.requestedServiceTime}',
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deactivateAutoScheduling() async {
    final scheduleId = _autoScheduleId;

    if (scheduleId == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Deactivate Auto Scheduling'),
          content: const Text(
            'Are you sure you want to deactivate auto scheduling? '
            'All future bookings generated by this schedule will '
            'be deleted. Past bookings will remain.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryIndigo,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Deactivate'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isScheduleProcessing = true;
    });

    try {
      final deletedCount = await _autoSchedulingService.deactivateSchedule(
        scheduleId,
      );

      if (!mounted) return;

      setState(() {
        _autoScheduleId = null;
        _isScheduleProcessing = false;
      });

      // Refresh booking timetable.
      ref.invalidate(bookingProvider);

      _showMessage(
        context,
        'Auto scheduling deactivated successfully. '
        '$deletedCount future bookings deleted.',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isScheduleProcessing = false;
      });

      _showMessage(context, 'Unable to deactivate auto scheduling: $e');
    }
  }

  Widget _buildAutoSchedulingButton() {
    final isActive = _autoScheduleId != null;

    return FloatingActionButton.extended(
      heroTag: 'autoSchedulingButton',
      backgroundColor: isActive ? _primaryIndigo : _secondaryYellow,
      foregroundColor: isActive ? Colors.white : _darkIndigo,
      onPressed: _isScheduleStatusLoading || _isScheduleProcessing
          ? null
          : isActive
          ? _deactivateAutoScheduling
          : _activateAutoScheduling,
      icon: _isScheduleStatusLoading || _isScheduleProcessing
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Icon(
              isActive ? Icons.pause_circle_outline : Icons.play_circle_outline,
            ),
      label: Text(
        _isScheduleStatusLoading
            ? 'Checking...'
            : _isScheduleProcessing
            ? 'Please wait...'
            : isActive
            ? 'Deactivate'
            : 'Activate',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    );
  }

  // ------------------------- Auto scheduling (end)----------------------------

  @override
  void dispose() {
    for (final c in [
      _id,
      _name,
      _phone,
      _address,
      _referral,
      _request,
      _price,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isValid =>
      validateCustomerName(_name.text) == null &&
      validateCustomerPhone(_phone.text) == null &&
      validateCustomerAddress(_address.text) == null &&
      (_type == CustomerType.normal ||
          validateDefaultPrice(_price.text) == null);

  void _startEdit(CustomerDetail d) {
    _name.text = d.name;
    _phone.text = formatPhone(d.phone);
    _address.text = d.address;
    _referral.text = d.referralSource ?? '';
    _request.text = d.specialRequest ?? '';
    _price.text = d.defaultPrice?.toString() ?? '';
    _type = d.type;
    _frequency = serviceFrequencies.contains(d.serviceFrequency)
        ? d.serviceFrequency
        : null;
    _day = weekdays.contains(d.preferredDay) ? d.preferredDay : null;

    final timeParts = (d.preferredTime ?? '').split('-');

    _startTime = timeParts.length == 2 ? _parseTime(timeParts[0]) : null;

    _endTime = timeParts.length == 2 ? _parseTime(timeParts[1]) : null;

    setState(() => _editing = true);
  }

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

  Future<bool> _confirmDroppingServicePlan() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Change to normal customer?',
          style: TextStyle(fontWeight: FontWeight.bold, color: _darkText),
        ),
        content: const Text(
          'Service plan details (frequency, preferred day and time, '
          'special request, price) will be deleted.',
          style: TextStyle(color: _greyText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: _primaryIndigo),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _primaryIndigo),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Change'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _save(CustomerDetail original) async {
    final isRegular = _type == CustomerType.regular;

    if (isRegular) {
      if (_startTime == null || _endTime == null) {
        _showMessage(context, 'Please select both start and end times.');
        return;
      }

      final startMinutes = _startTime!.hour * 60 + _startTime!.minute;
      final endMinutes = _endTime!.hour * 60 + _endTime!.minute;

      if (endMinutes <= startMinutes) {
        _showMessage(context, 'End time must be later than start time.');
        return;
      }
    }

    final edited = CustomerDetail(
      id: original.id,
      name: _name.text.trim(),
      phone: _phone.text.replaceAll('-', '').trim(),
      address: _address.text.trim(),
      type: _type,
      referralSource: isRegular ? null : _blankToNull(_referral.text),
      serviceFrequency: isRegular ? _frequency : null,
      preferredDay: isRegular ? _day : null,

      // Save the time in the format HH:MM-HH:MM
      preferredTime: isRegular && _startTime != null && _endTime != null
          ? '${_toDbTime(_startTime!).substring(0, 5)}-${_toDbTime(_endTime!).substring(0, 5)}'
          : null,

      defaultPrice: isRegular ? double.tryParse(_price.text.trim()) : null,
    );

    //Prevents an active schedule from being left behind (Auto Scheduling)
    if (original.isRegular && !isRegular) {
      if (_autoScheduleId != null) {
        _showMessage(
          context,
          'Please deactivate auto scheduling before changing '
          'this customer to a normal customer.',
        );
        return;
      }

      if (!await _confirmDroppingServicePlan()) return;
    }

    setState(() => _saving = true);
    String message;
    var saved = false;
    try {
      await ref.read(customerRepositoryProvider).save(edited);
      saved = true;
      message = 'Customer saved';
    } on DuplicatePhoneException {
      message = 'That phone number already belongs to another customer.';
    } catch (_) {
      message = 'Could not save. Please try again.';
    }

    if (!mounted) return;
    if (saved) {
      ref.invalidate(customerDetailProvider(widget.customerId));
      ref.invalidate(customerListProvider);
    }
    setState(() {
      _saving = false;
      if (saved) _editing = false;
    });
    _showMessage(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(customerDetailProvider(widget.customerId));

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          _editing ? 'Edit Customer' : 'Customer Details',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: detail.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: _primaryIndigo),
          ),
          error: (_, _) => LoadErrorView(
            message: 'Could not load this customer.',
            onRetry: () =>
                ref.invalidate(customerDetailProvider(widget.customerId)),
          ),
          data: (d) => _editing ? _buildForm(d) : _buildView(d),
        ),
      ),
      floatingActionButton: detail.hasValue && !_editing
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Show auto scheduling button only for regular customers.
                if (detail.requireValue.isRegular) ...[
                  _buildAutoSchedulingButton(),
                  const SizedBox(width: 12),
                ],

                // Edit button
                FloatingActionButton(
                  heroTag: 'editCustomerButton',
                  tooltip: 'Edit',
                  backgroundColor: _secondaryYellow,
                  foregroundColor: _darkIndigo,
                  onPressed: () => _startEdit(detail.requireValue),
                  child: const Icon(Icons.edit_rounded),
                ),
              ],
            )
          : null,
    );
  }

  // Read only
  Widget _buildView(CustomerDetail d) {
    final time = d.preferredTime;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        _HeaderBanner(d),
        const SizedBox(height: 16),
        _SectionCard(
          title: 'Contact',
          children: [
            _InfoRow(
              icon: Icons.account_box,
              label: 'Customer ID',
              value: d.id.toString(),
            ),
            _InfoRow(
              icon: Icons.phone_rounded,
              label: 'Phone',
              value: formatPhone(d.phone),
            ),
            _InfoRow(
              icon: Icons.location_on_rounded,
              label: 'Default address',
              value: d.address,
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (d.isRegular)
          _SectionCard(
            title: 'Service plan',
            children: [
              _InfoRow(
                icon: Icons.event_repeat_rounded,
                label: 'Service frequency',
                value: d.serviceFrequency,
              ),
              _InfoRow(
                icon: Icons.calendar_today_rounded,
                label: 'Preferred day',
                value: d.preferredDay,
              ),
              _InfoRow(
                icon: Icons.schedule_rounded,
                label: 'Preferred time',
                value: (time != null && time.trim().isNotEmpty)
                    ? time
                    : 'Not set',
              ),
              _InfoRow(
                icon: Icons.sticky_note_2_rounded,
                label: 'Special request',
                value: d.specialRequest,
              ),
              _InfoRow(
                icon: Icons.payments_rounded,
                label: 'Default price',
                value: d.defaultPrice == null
                    ? null
                    : 'RM ${d.defaultPrice!.toStringAsFixed(2)}',
              ),
            ],
          )
        else
          _SectionCard(
            title: 'Referral',
            children: [
              _InfoRow(
                icon: Icons.campaign_rounded,
                label: 'Referral source',
                value: d.referralSource,
              ),
            ],
          ),
      ],
    );
  }

  // Edit customer details

  Widget _buildForm(CustomerDetail original) {
    const gap = SizedBox(height: 16);

    return Form(
      key: _formKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      onChanged: () => setState(() {}),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionCard(
            title: 'Contact',
            children: [
              TextFormField(
                controller: _name,
                decoration: _fieldDecoration('Name'),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                validator: validateCustomerName,
              ),
              gap,
              TextFormField(
                controller: _phone,
                decoration: _fieldDecoration('Phone'),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                validator: validateCustomerPhone,
              ),
              gap,
              TextFormField(
                controller: _address,
                decoration: _fieldDecoration('Default address'),
                maxLines: 3,
                minLines: 1,
                textInputAction: TextInputAction.next,
                validator: validateCustomerAddress,
              ),
            ],
          ),
          gap,
          _SectionCard(
            title: 'Customer type',
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<CustomerType>(
                  style: SegmentedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _primaryIndigo,
                    selectedBackgroundColor: _primaryIndigo,
                    selectedForegroundColor: Colors.white,
                  ),
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: CustomerType.normal,
                      label: Text('Normal'),
                    ),
                    ButtonSegment(
                      value: CustomerType.regular,
                      label: Text('Regular'),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
              ),
              gap,
              if (_type == CustomerType.normal)
                TextFormField(
                  controller: _referral,
                  decoration: _fieldDecoration('Referral source'),
                  maxLength: 50,
                )
              else ...[
                DropdownButtonFormField<String?>(
                  initialValue: _frequency,
                  decoration: _fieldDecoration('Service frequency'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Not set'),
                    ),
                    for (final f in serviceFrequencies)
                      DropdownMenuItem<String?>(value: f, child: Text(f)),
                  ],
                  onChanged: (v) => setState(() => _frequency = v),
                ),
                gap,
                DropdownButtonFormField<String?>(
                  initialValue: _day,
                  decoration: _fieldDecoration('Preferred day'),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Not set'),
                    ),
                    for (final day in weekdays)
                      DropdownMenuItem<String?>(value: day, child: Text(day)),
                  ],
                  onChanged: (v) => setState(() => _day = v),
                ),
                gap,

                // Allow admin to pick a time for start and end
                Column(
                  children: [
                    // Start time
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _pickStartTime,
                      child: InputDecorator(
                        decoration: _fieldDecoration('Start time').copyWith(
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
                            color: _startTime == null ? _greyText : _darkText,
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
                        decoration: _fieldDecoration('End time').copyWith(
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
                            color: _endTime == null ? _greyText : _darkText,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                gap,
                TextFormField(
                  controller: _request,
                  decoration: _fieldDecoration('Special request'),
                  maxLength: 200,
                  maxLines: 3,
                  minLines: 1,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _price,
                  decoration: _fieldDecoration('Default price (RM)'),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: validateDefaultPrice,
                ),
              ],
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _primaryIndigo,
                    side: const BorderSide(color: _primaryIndigo),
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _saving
                      ? null
                      : () => setState(() => _editing = false),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _primaryIndigo,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: _isValid && !_saving
                      ? () => _save(original)
                      : null,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

String? _blankToNull(String text) {
  final trimmed = text.trim();
  return trimmed.isEmpty ? null : trimmed;
}

// Time returns 'HH:mm' format
TimeOfDay? _parseTime(String? raw) {
  if (raw == null) return null;
  final parts = raw.split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return null;
  return TimeOfDay(hour: hour, minute: minute);
}

String _toDbTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:00';
