import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
/*allow app to capture a screenshot of a Flutter widget
and convert it into image data*/
import 'package:screenshot/screenshot.dart';
//allow app to save images/videos to the device's photo gallery
import 'package:gal/gal.dart';

import 'package:housekeeping_management_system/features/bookings/data/booking.dart';
import 'package:housekeeping_management_system/features/bookings/providers/booking_provider.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/widgets/booking_card.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/booking_details_screen.dart';
import 'package:housekeeping_management_system/features/customers/presentation/screens/customer_detail.dart';
import 'package:housekeeping_management_system/features/bookings/presentation/screens/create_booking_screen.dart';

class BookingTimetableScreen extends ConsumerStatefulWidget {
  // Determine the initial view (Daily or Weekly).
  final bool initialShowWeekly;

  const BookingTimetableScreen({super.key, this.initialShowWeekly = false});

  @override
  ConsumerState<BookingTimetableScreen> createState() =>
      _BookingTimetableScreenState();
}

class _BookingTimetableScreenState
    extends ConsumerState<BookingTimetableScreen> {
  static const Color primaryIndigo = AppColors.primaryIndigo;
  static const Color secondaryYellow = Color(0xFFFBC02D);
  static const Color backgroundColor = Color(0xFFF5F6FC);
  static const Color lightIndigo = Color(0xFFE8EAF6);

  bool isDownloading = false;
  final ScreenshotController _screenshotController = ScreenshotController();

  DateTime selectedDate = DateTime.now();
  late bool showWeekly;
  bool driverAssignmentMode = false;
  bool isAssigningDrivers = false;
  int? selectedDriverId;
  final Set<DateTime> selectedDriverDates = {};
  final Set<DateTime> updatingDriverDates = {};

  @override
  void initState() {
    super.initState();
    showWeekly = widget.initialShowWeekly;
  }

  @override
  Widget build(BuildContext context) {
    final bookingAsync = ref.watch(bookingProvider);

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Booking Schedule',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        actions: [
          //button for auto scheduling regular booking feature
          IconButton(
            icon: const Icon(Icons.person_add_alt_rounded),
            tooltip: 'Scheduling Regular Booking',
            onPressed: _selectCustomerForAutoScheduling,
          ),

          //button to refresh the page
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: () {
              ref.invalidate(bookingProvider);
              ref.invalidate(driverNamesByDateProvider);
              ref.invalidate(driverAssignedDatesProvider);
            },
          ),
        ],
      ),

      //Download feature is only displayed in weekly schedule
      floatingActionButton: bookingAsync.when(
        loading: () => null,
        error: (error, stack) => null,
        data: (bookings) {
          if (showWeekly) {
            return FloatingActionButton(
              backgroundColor: secondaryYellow,
              foregroundColor: primaryIndigo,
              tooltip: 'Download weekly timetable',
              onPressed: isDownloading
                  ? null
                  : () => _downloadWeeklySchedule(bookings),
              child: isDownloading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: primaryIndigo,
                      ),
                    )
                  : const Icon(Icons.download),
            );
          }

          //add booking button is for daily view screen
          return FloatingActionButton.extended(
            backgroundColor: secondaryYellow,
            foregroundColor: primaryIndigo,
            icon: const Icon(Icons.add),
            label: const Text(
              'New Booking',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            onPressed: () => _openCreateBooking(),
          );
        },
      ),
      body: bookingAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: primaryIndigo),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 45, color: Colors.red),
                const SizedBox(height: 12),
                Text('Unable to load bookings: $error'),
                TextButton(
                  //refresh the page
                  onPressed: () => ref.invalidate(bookingProvider),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (bookings) => _buildContent(bookings),
      ),
    );
  }

  Widget _buildContent(List<Booking> bookings) {
    final displayedWeekBookings = bookings.where((booking) {
      final start = _startOfWeek(selectedDate);
      final end = start.add(const Duration(days: 6));
      return !booking.serviceDate.isBefore(start) &&
          booking.serviceDate.isBefore(end);
    }).toList();
    return Column(
      children: [
        _buildViewSelector(),
        _buildDateHeader(),
        if (showWeekly) _buildDriverAssignmentToolbar(displayedWeekBookings),
        Expanded(
          child: showWeekly
              ? _buildWeeklyView(bookings)
              : _buildDailyView(bookings),
        ),
      ],
    );
  }

  ButtonStyle _framedButtonStyle() => OutlinedButton.styleFrom(
    foregroundColor: primaryIndigo,
    side: const BorderSide(color: primaryIndigo, width: 1.5),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
  );

  Widget _buildDriverAssignmentToolbar(List<Booking> weekBookings) {
    final driversAsync = ref.watch(workerProvider);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  driverAssignmentMode
                      ? 'Select driver and tick assigned days'
                      : '',
                  style: const TextStyle(
                    color: primaryIndigo,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (!driverAssignmentMode)
                OutlinedButton.icon(
                  style: _framedButtonStyle(),
                  onPressed: () {
                    setState(() {
                      driverAssignmentMode = true;
                      selectedDriverId = null;
                    });
                  },
                  icon: const Icon(Icons.checklist),
                  label: const Text('Assign drivers'),
                )
              else
                OutlinedButton.icon(
                  style: _framedButtonStyle(),
                  onPressed: () {
                    setState(() {
                      driverAssignmentMode = false;
                      selectedDriverId = null;
                      updatingDriverDates.clear();
                    });
                  },
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Done'),
                ),
            ],
          ),

          if (driverAssignmentMode)
            driversAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => Text('Unable to load drivers: $error'),
              data: (workers) {
                final drivers = workers
                    .where(
                      (worker) =>
                          worker['Worker_Type']?.toString() == 'Driver' &&
                          worker['Is_Active'] == true,
                    )
                    .toList();

                if (drivers.isEmpty) {
                  return const Text('No active drivers found.');
                }

                return DropdownButtonFormField<int>(
                  initialValue: selectedDriverId,
                  decoration: const InputDecoration(labelText: 'Select Driver'),
                  items: drivers.map((driver) {
                    return DropdownMenuItem<int>(
                      value: (driver['Worker_ID'] as num).toInt(),
                      child: Text(
                        driver['Worker_Name']?.toString() ?? 'Driver',
                      ),
                    );
                  }).toList(),
                  onChanged: (id) {
                    setState(() {
                      selectedDriverId = id;
                    });
                  },
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _toggleDriverAssignment({
    required DateTime date,
    required bool shouldAssign,
    required List<Booking> weekBookings,
  }) async {
    final driverId = selectedDriverId;
    if (driverId == null) return;

    final normalizedDate = DateTime(date.year, date.month, date.day);

    if (updatingDriverDates.contains(normalizedDate)) return;

    setState(() {
      updatingDriverDates.add(normalizedDate);
    });

    try {
      final repository = ref.read(bookingRepositoryProvider);

      final dayBookings = weekBookings
          .where((booking) => _sameDay(booking.serviceDate, normalizedDate))
          .toList();

      if (shouldAssign) {
        var assigned = 0;

        for (final booking in dayBookings) {
          if (booking.workerIds.contains(driverId)) continue;

          await repository.addWorkerToBooking(
            bookingId: booking.bookingId,
            workerId: driverId,
            serviceDate: booking.serviceDate,
            serviceTime: booking.serviceTime,
          );

          assigned++;
        }

        if (assigned == 0 && dayBookings.isNotEmpty) {
          // The driver was already assigned to all bookings.
        }
      } else {
        await repository.removeDriverFromDate(
          workerId: driverId,
          serviceDate: normalizedDate,
        );
      }

      ref.invalidate(bookingProvider);
      ref.invalidate(driverNamesByDateProvider);
      ref.invalidate(driverAssignedDatesProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            shouldAssign
                ? 'Driver assigned successfully.'
                : 'Driver unassigned successfully.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update driver assignment: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          updatingDriverDates.remove(normalizedDate);
        });
      }
    }
  }

  Widget _buildViewSelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [_viewButton('Daily', false), _viewButton('Weekly', true)],
        ),
      ),
    );
  }

  Widget _viewButton(String label, bool weekly) {
    final selected = showWeekly == weekly;

    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => showWeekly = weekly),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? primaryIndigo : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? Colors.white : Colors.grey.shade700,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDateHeader() {
    final today = DateTime.now();
    final isToday =
        selectedDate.year == today.year &&
        selectedDate.month == today.month &&
        selectedDate.day == today.day;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.calendar_month, color: primaryIndigo),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    showWeekly
                        ? 'Week of ${_formatDate(_startOfWeek(selectedDate))}'
                        : _formatDate(selectedDate),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: primaryIndigo,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!showWeekly && isToday) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: secondaryYellow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'TODAY',
                      style: TextStyle(
                        color: primaryIndigo,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: _previousDate,
            icon: const Icon(
              Icons.chevron_left,
              color: AppColors.primaryIndigo,
            ),
          ),
          IconButton(
            onPressed: _nextDate,
            icon: const Icon(
              Icons.chevron_right,
              color: AppColors.primaryIndigo,
            ),
          ),
          IconButton(
            onPressed: _pickDate,
            icon: const Icon(Icons.date_range, color: primaryIndigo),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyView(List<Booking> bookings) {
    //display saved bookings in the correct day
    final dailyBookings = bookings
        .where((booking) => _sameDay(booking.serviceDate, selectedDate))
        .toList();

    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(bookingProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          _buildSessionSection(
            'Morning Session',
            dailyBookings.where((b) {
              final startHour = int.parse(
                b.serviceTime.split('-')[0].split(':')[0],
              );

              return startHour >= 7 && startHour < 13;
            }).toList(),
          ),

          const SizedBox(height: 18),

          _buildSessionSection(
            'Afternoon Session',
            dailyBookings.where((b) {
              final startHour = int.parse(
                b.serviceTime.split('-')[0].split(':')[0],
              );

              return startHour >= 13 && startHour < 19;
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionSection(String title, List<Booking> bookings) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: primaryIndigo,
              ),
            ),
            const Spacer(),
          ],
        ),
        const SizedBox(height: 12),
        if (bookings.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'No bookings scheduled.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade500),
            ),
          )
        else
          ...bookings.map(
            (booking) => BookingCard(
              booking: booking,
              onTap: () => _openDetails(booking),
            ),
          ),
      ],
    );
  }

  Widget _buildWeeklyView(List<Booking> bookings) {
    final start = _startOfWeek(selectedDate);

    // Table from Monday to Saturday only
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(bookingProvider);
        ref.invalidate(driverNamesByDateProvider);
        ref.invalidate(driverAssignedDatesProvider);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 100),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(6, (index) {
                final date = start.add(Duration(days: index));
                final dayBookings = bookings
                    .where((booking) => _sameDay(booking.serviceDate, date))
                    .toList();

                final morningBookings = dayBookings.where((booking) {
                  final startHour = int.tryParse(
                    booking.serviceTime.split('-')[0].split(':')[0],
                  );

                  return startHour != null && startHour >= 7 && startHour < 13;
                }).toList();

                final afternoonBookings = dayBookings.where((booking) {
                  final startHour = int.tryParse(
                    booking.serviceTime.split('-')[0].split(':')[0],
                  );

                  return startHour != null && startHour >= 13 && startHour < 19;
                }).toList();

                return _buildWeekDayColumn(
                  date: date,
                  morningBookings: morningBookings,
                  afternoonBookings: afternoonBookings,
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekDayColumn({
    required DateTime date,
    required List<Booking> morningBookings,
    required List<Booking> afternoonBookings,
    bool exportMode = false,
  }) {
    final today = DateTime.now();
    final isToday = _sameDay(date, today);
    final hasBookings =
        morningBookings.isNotEmpty || afternoonBookings.isNotEmpty;
    final normalizedDate = DateTime(date.year, date.month, date.day);

    // Retrieve workers and identify drivers assigned to this date
    final driverNamesAsync = ref.watch(
      driverNamesByDateProvider(normalizedDate),
    );

    return Container(
      width: exportMode ? 180 : 240,
      margin: EdgeInsets.only(right: exportMode ? 10 : 10, bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isToday ? primaryIndigo : Colors.grey.shade200,
          width: isToday ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (driverAssignmentMode && !exportMode)
            SizedBox(
              height: 52,
              child: Builder(
                builder: (context) {
                  final driverId = selectedDriverId;

                  if (driverId == null) {
                    return const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        'Select a driver first',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11),
                      ),
                    );
                  }

                  final assignedDatesAsync = ref.watch(
                    driverAssignedDatesProvider(driverId),
                  );

                  return assignedDatesAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(8),
                      child: Center(
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                    error: (error, stackTrace) => const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        'Unable to load assignment',
                        style: TextStyle(fontSize: 10, color: Colors.red),
                      ),
                    ),
                    data: (assignedDates) {
                      final isAssigned = assignedDates.contains(normalizedDate);
                      final isUpdating = updatingDriverDates.contains(
                        normalizedDate,
                      );

                      return CheckboxListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6,
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          isAssigned ? 'Driver assigned' : 'Assign driver',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: isAssigned,
                        onChanged: !hasBookings || isUpdating
                            ? null
                            : (checked) {
                                _toggleDriverAssignment(
                                  date: normalizedDate,
                                  shouldAssign: checked == true,
                                  weekBookings: [
                                    ...morningBookings,
                                    ...afternoonBookings,
                                  ],
                                );
                              },
                      );
                    },
                  );
                },
              ),
            ),

          // Day and date heading
          Container(
            height: 78,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: const BoxDecoration(
              color: primaryIndigo,
              borderRadius: BorderRadius.vertical(top: Radius.circular(13)),
            ),
            child: Column(
              children: [
                // Driver line is always reserved (18px), so the weekday and
                // date sit at the same height on every card.
                SizedBox(
                  height: 18,
                  child: driverNamesAsync.when(
                    data: (driverNames) => driverNames.isEmpty
                        ? const SizedBox.shrink()
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.drive_eta,
                                color: secondaryYellow,
                                size: 13,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  driverNames.join(', '),
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                    loading: () => const SizedBox.shrink(),
                    error: (error, stackTrace) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(height: 5),

                // Original weekday heading.
                Text(
                  _weekday(date),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),

                const SizedBox(height: 5),

                // Original date heading.
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      //both day and month always contain two digits
                      '${date.day.toString().padLeft(2, '0')}/'
                      '${date.month.toString().padLeft(2, '0')}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                    if (isToday) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: secondaryYellow,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'TODAY',
                          style: TextStyle(
                            color: primaryIndigo,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Morning session: six booking slots one session
          _buildSessionLabel(title: 'MORNING'),
          ...List.generate(6, (index) {
            final booking = index < morningBookings.length
                ? morningBookings[index]
                : null;

            return _buildWeeklySlot(
              booking: booking,
              date: date,
              session: '08:00-12:00',
              exportMode: exportMode,
            );
          }),

          // A clear visual break between the two sessions (separator)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Expanded(child: Divider(color: Colors.grey.shade300)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    Icons.more_horiz,
                    size: 17,
                    color: Colors.grey.shade500,
                  ),
                ),
                Expanded(child: Divider(color: Colors.grey.shade300)),
              ],
            ),
          ),

          // Afternoon session: six booking slots
          _buildSessionLabel(title: 'AFTERNOON'),
          ...List.generate(6, (index) {
            final booking = index < afternoonBookings.length
                ? afternoonBookings[index]
                : null;

            return _buildWeeklySlot(
              booking: booking,
              date: date,
              session: '13:00-17:00',
              exportMode: exportMode,
            );
          }),

          const SizedBox(height: 8),
          if (morningBookings.length > 6 || afternoonBookings.length > 6)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
              child: Text(
                'More than 6 bookings in a session. '
                'View the daily schedule for the remaining bookings.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.orange.shade800, fontSize: 10),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSessionLabel({required String title}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(9, 10, 9, 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: primaryIndigo,
              fontWeight: FontWeight.bold,
              fontSize: 11,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 2),
        ],
      ),
    );
  }

  Widget _buildWeeklySlot({
    required Booking? booking,
    required DateTime date,
    required String session,
    bool exportMode = false,
  }) {
    final hasBooking = booking != null;
    final repository = ref.read(bookingRepositoryProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      child: Material(
        child: Material(
          // Special colour for full day booking column
          color:
              (hasBooking &&
                  repository.calculateAssignmentHours(booking.serviceTime) >= 8)
              ? Colors.cyan.withValues(alpha: 0.18)
              : hasBooking
              ? lightIndigo
              : const Color(0xFFFAFAFD),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),

            onTap: () {
              if (booking != null) {
                // Existing booking: open booking details
                _openDetails(booking);
              } else {
                // Empty slot: create booking with selected date and session.
                _openCreateBooking(date: date, session: session);
              }
            },

            child: Container(
              height: 65,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  // Special colour for full day booking
                  color:
                      (hasBooking &&
                          repository.calculateAssignmentHours(
                                booking.serviceTime,
                              ) >=
                              8)
                      ? Colors.cyan.shade900
                      : hasBooking
                      ? primaryIndigo.withValues(alpha: 0.18)
                      : Colors.grey.shade300,
                ),
              ),
              child: hasBooking
                  ? Row(
                      children: [
                        Container(
                          width: 3,
                          height: double.infinity,
                          decoration: BoxDecoration(
                            //if unpaid, show the box colour in yellow
                            color: booking.paymentStatus == 'Unpaid'
                                ? secondaryYellow
                                : primaryIndigo,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                booking.customerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: primaryIndigo,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                booking.workerNamesDisplay,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 9,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                booking.serviceTime,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  fontSize: 9,
                                ),
                              ),
                            ],
                          ),
                        ),

                        //in the screenshot, no icon chevron_right
                        if (!exportMode)
                          const Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: primaryIndigo,
                          ),
                      ],
                    )
                  : exportMode
                  ? const SizedBox.shrink() //displayed only in export mode
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_circle_outline,
                          size: 15,
                          color: Colors.grey.shade500,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Available',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExportWeeklySchedule(List<Booking> bookings, DateTime start) {
    return SizedBox(
      width: 1200,
      child: Container(
        padding: const EdgeInsets.all(20),
        color: backgroundColor,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Image heading
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: primaryIndigo,
                borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
              ),
              child: Column(
                children: [
                  const Text(
                    'WEEKLY HOUSEKEEPING SCHEDULE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_formatDate(start)} - '
                    '${_formatDate(start.add(const Duration(days: 5)))}',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Monday to Saturday
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(6, (index) {
                final date = start.add(Duration(days: index));

                final dayBookings = bookings
                    .where((booking) => _sameDay(booking.serviceDate, date))
                    .toList();

                final morningBookings = dayBookings.where((booking) {
                  final startHour = int.tryParse(
                    booking.serviceTime.split('-')[0].split(':')[0],
                  );

                  return startHour != null && startHour >= 7 && startHour < 13;
                }).toList();

                final afternoonBookings = dayBookings.where((booking) {
                  final startHour = int.tryParse(
                    booking.serviceTime.split('-')[0].split(':')[0],
                  );

                  return startHour != null && startHour >= 13 && startHour < 19;
                }).toList();

                return _buildWeekDayColumn(
                  date: date,
                  morningBookings: morningBookings,
                  afternoonBookings: afternoonBookings,
                  exportMode: true,
                );
              }),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadWeeklySchedule(List<Booking> bookings) async {
    setState(() {
      isDownloading = true;
    });

    try {
      final start = _startOfWeek(selectedDate);

      // Generate the complete weekly timetable image
      final imageBytes = await _screenshotController.captureFromLongWidget(
        InheritedTheme.captureAll(
          context,
          MediaQuery(
            data: MediaQuery.of(context),
            child: Material(
              color: Colors.white,
              child: _buildExportWeeklySchedule(bookings, start),
            ),
          ),
        ),
        context: context,
        delay: const Duration(milliseconds: 500),
        pixelRatio: 2.0,
      );

      // Save image directly to the device gallery
      final fileName =
          'Weekly_Schedule_'
          '${start.year}_${start.month.toString().padLeft(2, '0')}_${start.day.toString().padLeft(2, '0')}';

      await Gal.putImageBytes(
        imageBytes,
        album: 'Housekeeping Schedule',
        name: fileName,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Weekly schedule saved to your Gallery!'),
          backgroundColor: Colors.green,
        ),
      );
    } on GalException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to save image: ${error.type.message}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to generate schedule image: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isDownloading = false;
        });
      }
    }
  }

  Future<void> _selectCustomerForAutoScheduling() async {
    try {
      // Get all regular customers from Supabase through Riverpod.
      final regularCustomers = await ref.read(regularCustomerProvider.future);

      if (!mounted) return;

      if (regularCustomers.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No regular customers found.')),
        );
        return;
      }

      final selectedCustomer = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Automatic Scheduling'),

            content: SizedBox(
              width: double.maxFinite,
              height: 450,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select a regular customer to activate automatic booking scheduling.',
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  ),

                  const SizedBox(height: 16),

                  const Text(
                    'Select Customer',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),

                  const SizedBox(height: 8),

                  Expanded(
                    child: regularCustomers.isEmpty
                        ? const Center(
                            child: Text('No regular customers found.'),
                          )
                        : ListView.builder(
                            itemCount: regularCustomers.length,
                            itemBuilder: (context, index) {
                              final regularCustomer = regularCustomers[index];
                              final customerDetails =
                                  regularCustomer['Customer']
                                      as Map<String, dynamic>?;

                              return ListTile(
                                leading: const CircleAvatar(
                                  child: Icon(Icons.person),
                                ),
                                title: Text(
                                  customerDetails?['Customer_Name']
                                          ?.toString() ??
                                      'Unknown',
                                ),
                                subtitle: Text(
                                  'Customer ID: ${regularCustomer['Customer_ID']}',
                                ),
                                onTap: () {
                                  Navigator.pop(context, regularCustomer);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),

            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      );

      if (!mounted || selectedCustomer == null) return;

      // Navigate to AutoSchedulingScreen and pass selected regular customer.
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => CustomerProfileDetailsPage(
            customerId: int.parse(selectedCustomer['Customer_ID'].toString()),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error selecting customer: $e')));
    }
  }

  Future<void> _openCreateBooking({DateTime? date, String? session}) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => CreateBookingScreen(
          preselectedDate: date,
          preselectedSession: session,
        ),
      ),
    );

    if (result == true) {
      ref.invalidate(bookingProvider);
    }
  }

  Future<void> _openDetails(Booking booking) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => BookingDetailsScreen(booking: booking),
      ),
    );

    if (result == true) {
      ref.invalidate(bookingProvider);
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (date != null) {
      setState(() => selectedDate = date);
    }
  }

  //For weekly view, it always starts from the date of Monday
  void _previousDate() {
    setState(() {
      selectedDate = selectedDate.add(Duration(days: showWeekly ? -7 : -1));
    });
  }

  //For weekly view, it always starts from the date of Monday
  void _nextDate() {
    setState(() {
      selectedDate = selectedDate.add(Duration(days: showWeekly ? 7 : 1));
    });
  }

  /*Calculate the starting date (Monday) of the week,
  must start from Monday in weekly view
  */
  DateTime _startOfWeek(DateTime date) {
    final dateOnly = DateTime(date.year, date.month, date.day);

    //Go backwards to reach Monday
    return dateOnly.subtract(Duration(days: dateOnly.weekday - 1));
  }

  //Compare booking date
  bool _sameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _weekday(DateTime date) {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return days[date.weekday - 1]; //minus 1 because list index starts from 0
  }
}
