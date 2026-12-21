import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/create_booking_screen.dart';

class BookingDetailsScreen extends ConsumerStatefulWidget {
  final Booking booking;

  const BookingDetailsScreen({super.key, required this.booking});

  @override
  ConsumerState<BookingDetailsScreen> createState() =>
      _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends ConsumerState<BookingDetailsScreen> {
  static const Color primaryIndigo = AppColors.primaryIndigo;
  static const Color secondaryYellow = Color(0xFFFBC02D);

  late final TextEditingController notesController;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();

    notesController = TextEditingController(
      text: widget.booking.additionalNotes ?? '',
    );
  }

  @override
  void dispose() {
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FC),

      appBar: AppBar(
        foregroundColor: Colors.white,
        title: const Text('Booking Details'),
      ),

      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: primaryIndigo,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: secondaryYellow,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _getSessionLabel(booking.serviceTime),
                    style: const TextStyle(
                      color: primaryIndigo,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // Customer Information
          _sectionTitle('Customer Information'),

          _detailCard([
            _detailRow(
              'Customer',
              booking.customerName.isEmpty ? 'Unknown' : booking.customerName,
            ),
            _detailRow(
              'Phone',
              booking.customerPhone.isEmpty ? '-' : booking.customerPhone,
            ),
            _detailRow('Address', booking.serviceAddress),
          ]),

          const SizedBox(height: 20),

          // Booking Information
          _sectionTitle('Booking Information'),

          _detailCard([
            _detailRow('Date', _formatDate(booking.serviceDate)),
            _detailRow('Service Time', booking.serviceTime),
            _detailRow(
              'Service Price',
              'RM ${booking.servicePrice.toStringAsFixed(2)}',
            ),

            _detailRow('Payment Status', booking.paymentStatus),
            _detailRow('Assigned Worker', booking.workerNamesDisplay),
          ]),

          const SizedBox(height: 20),

          // Additional Notes
          _sectionTitle('Additional Notes'),

          TextField(
            controller: notesController,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Enter additional booking notes...',
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.all(16),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),

          const SizedBox(height: 12),

          ElevatedButton.icon(
            onPressed: isSaving ? null : _saveNotes,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Save Notes'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryIndigo,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
            ),
          ),

          const SizedBox(height: 24),

          // Edit Booking
          OutlinedButton.icon(
            onPressed: _editBooking,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit Booking'),
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryIndigo,
              minimumSize: const Size(double.infinity, 48),
            ),
          ),

          const SizedBox(height: 12),

          // Assign / Change Worker
          OutlinedButton.icon(
            onPressed: _changeWorker,
            icon: const Icon(Icons.engineering_outlined),
            label: const Text('Assign / Change Worker'),
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryIndigo,
              minimumSize: const Size(double.infinity, 48),
            ),
          ),

          const SizedBox(height: 12),

          // Cancel Booking
          TextButton.icon(
            onPressed: _cancelBooking,
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            label: const Text(
              'Cancel Booking',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  // Get session label from service time
  String _getSessionLabel(String serviceTime) {
    final parts = serviceTime.split('-');
    final startTime = parts[0].split(':');
    final startHour = int.parse(startTime[0]);

    if (startHour < 12) {
      return 'Morning Session';
    }
    return 'Afternoon Session';
  }

  // Section title
  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        title,
        style: const TextStyle(
          color: primaryIndigo,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // Detail card
  Widget _detailCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(children: children),
    );
  }

  // Detail row
  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ),

          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  // Format date
  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  // Save additional notes
  Future<void> _saveNotes() async {
    setState(() => isSaving = true);

    try {
      await ref
          .read(bookingRepositoryProvider)
          .updateBookingNotes(
            bookingId: widget.booking.bookingId,
            notes: notesController.text.trim(),
          );

      ref.invalidate(bookingProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notes updated successfully!')),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to update notes: $error')));
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  // Navigate to Edit Booking Screen
  Future<void> _editBooking() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => EditBookingScreen(booking: widget.booking),
      ),
    );

    if (result == true && mounted) {
      Navigator.pop(context, true);
    }
  }

  // Assign or change worker
  Future<void> _changeWorker() async {
    try {
      // Retrieve all workers
      final repository = ref.read(bookingRepositoryProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Checking worker availability, please wait...'),
          duration: Duration(seconds: 2),
        ),
      );

      final allWorkers = await repository.getWorkers();

      // Filter workers based on availability
      final List<Map<String, dynamic>> availableWorkers = [];

      for (final worker in allWorkers) {

        // Only display active workers with type 'Maid'
        final workerType = worker['Worker_Type']
            ?.toString()
            .trim()
            .toLowerCase();

        final isActive = worker['Is_Active'] == true;

        if (workerType != 'maid' || !isActive) continue;

        final workerId = (worker['Worker_ID'] as num).toInt();

        final available = await repository.isWorkerAvailable(
          workerId: workerId,
          serviceDate: widget.booking.serviceDate,
          serviceTime: widget.booking.serviceTime,

          /*ensures that the current booking
          does not make its own assigned worker appear unavailable.*/
          excludeBookingId: widget.booking.bookingId,
        );

        if (available) {
          availableWorkers.add(worker);
        }
      }

      if (!mounted) return;

      // Check whether any workers are available
      if (availableWorkers.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No workers are available for this booking time.'),
          ),
        );
        return;
      }

      final Set<int> selectedWorkers = widget.booking.workerIds
          .where(
            (id) => availableWorkers.any(
              (w) => (w['Worker_ID'] as num).toInt() == id,
            ),
          )
          .toSet();

      final chosenWorkers = await showDialog<List<int>>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text('Assign Workers'),
                content: SizedBox(
                  width: double.maxFinite,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: availableWorkers.map((worker) {
                        final workerId = (worker['Worker_ID'] as num).toInt();
                        final workerName =
                            worker['Worker_Name']?.toString() ??
                            'Unnamed Worker';
                        final isSelected = selectedWorkers.contains(workerId);

                        return CheckboxListTile(
                          value: isSelected,
                          activeColor: primaryIndigo,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(workerName),
                          onChanged: (checked) {
                            setDialogState(() {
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
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () =>
                        Navigator.pop(dialogContext, selectedWorkers.toList()),
                    child: const Text('Save'),
                  ),
                ],
              );
            },
          );
        },
      );

      if (chosenWorkers == null) return;

      // Check if the selection actually changed
      final previousSet = widget.booking.workerIds.toSet();
      final newSet = chosenWorkers.toSet();
      if (previousSet.length == newSet.length &&
          previousSet.containsAll(newSet)) {
        return;
      }

      final assignmentHours = repository.calculateAssignmentHours(
        widget.booking.serviceTime,
      );

      await repository.assignWorkers(
        bookingId: widget.booking.bookingId,
        workerIds: chosenWorkers,
        serviceDate: widget.booking.serviceDate,
        serviceTime: widget.booking.serviceTime,
        assignmentHours: assignmentHours,
      );

      // Refresh booking and worker data
      ref.invalidate(bookingProvider);
      ref.invalidate(workerProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Worker assignment updated!')),
      );

      // Return to the previous screen to refresh booking details.
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to assign worker: $error')),
      );
    }
  }

  // Cancel booking
  Future<void> _cancelBooking() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Booking?'),

        content: const Text(
          'Are you sure you want to cancel this booking? '
          'This action will delete the booking record.',
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Booking'),
          ),

          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text(
              'Cancel Booking',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await ref
          .read(bookingRepositoryProvider)
          .cancelBooking(widget.booking.bookingId);

      ref.invalidate(bookingProvider);

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to cancel booking: $error')),
      );
    }
  }
}
