import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workers/providers/worker_provider.dart';

// Theme colour used
const Color _primaryIndigo = AppColors.primaryIndigo;
const Color _darkIndigo = AppColors.darkIndigo;
const Color _secondaryYellow = Color(0xFFFBC02D);
const Color _lightYellow = Color(0xFFFFF8E1);
const Color _background = Color(0xFFF5F6FC);
const Color _darkText = Color(0xFF263238);
const Color _greyText = Color(0xFF757B91);

// Validate Worker name, prevent empty name
String? validateWorkerName(String? value) {
  if ((value ?? '').trim().isEmpty) return 'Name is required';
  return null;
}

IconData workerTypeIcon(WorkerType type) => switch (type) {
  WorkerType.maid => Icons.cleaning_services_rounded,
  WorkerType.driver => Icons.directions_car_rounded,
};

// Error message with a Retry button. Shared with the list screen.
class WorkerLoadErrorView extends StatelessWidget {
  const WorkerLoadErrorView({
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

// Head banner that contain avatar and name
class _HeaderBanner extends StatelessWidget {
  const _HeaderBanner(this.worker);

  final Worker worker;

  @override
  Widget build(BuildContext context) {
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
            worker.name,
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
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  workerTypeIcon(worker.type),
                  size: 16,
                  color: Colors.white,
                ),
                const SizedBox(width: 6),
                Text(
                  worker.type.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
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

// Worker card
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
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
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
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _darkText,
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

// Worker details screen
class WorkerProfileDetailsPage extends ConsumerStatefulWidget {
  const WorkerProfileDetailsPage({super.key, required this.workerId});

  final int workerId;

  @override
  ConsumerState<WorkerProfileDetailsPage> createState() =>
      _WorkerProfileDetailsPageState();
}

class _WorkerProfileDetailsPageState
    extends ConsumerState<WorkerProfileDetailsPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  WorkerType _type = WorkerType.maid;

  bool _editing = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool get _isValid =>
      validateWorkerName(_name.text) == null &&
      validatePhone(_phone.text) == null;

  void _startEdit(Worker w) {
    _name.text = w.name;
    _phone.text = formatPhone(w.phone);
    _type = w.type;
    setState(() => _editing = true);
  }

  Future<void> _save(Worker original) async {
    final edited = Worker(
      id: original.id,
      name: _name.text.trim(),
      phone: _phone.text.replaceAll('-', '').trim(),
      type: _type,
    );

    setState(() => _saving = true);
    String message;
    var saved = false;
    try {
      await ref.read(workerRepositoryProvider).save(edited);
      saved = true;
      message = 'Worker saved';
    } on DuplicateWorkerPhoneException {
      message = 'That phone number already belongs to another worker.';
    } catch (_) {
      message = 'Could not save. Please try again.';
    }

    if (!mounted) return;
    if (saved) {
      ref.invalidate(workerDetailProvider(widget.workerId));
      ref.invalidate(workerListProvider);
    }
    setState(() {
      _saving = false;
      if (saved) _editing = false;
    });
    _showMessage(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final worker = ref.watch(workerDetailProvider(widget.workerId));

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          _editing ? 'Edit Worker' : 'Worker Details',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: worker.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: _primaryIndigo),
          ),
          error: (_, _) => WorkerLoadErrorView(
            message: 'Could not load this worker.',
            onRetry: () =>
                ref.invalidate(workerDetailProvider(widget.workerId)),
          ),
          data: (w) => _editing ? _buildForm(w) : _buildView(w),
        ),
      ),
      floatingActionButton: worker.hasValue && !_editing
          ? FloatingActionButton(
              tooltip: 'Edit',
              backgroundColor: _secondaryYellow,
              foregroundColor: _darkIndigo,
              onPressed: () => _startEdit(worker.requireValue),
              child: const Icon(Icons.edit_rounded),
            )
          : null,
    );
  }

  Widget _buildView(Worker w) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        _HeaderBanner(w),
        const SizedBox(height: 16),
        _SectionCard(
          title: 'Contact',
          children: [
            _InfoRow(
              icon: Icons.phone_rounded,
              label: 'Phone',
              value: formatPhone(w.phone),
            ),
            _InfoRow(
              icon: workerTypeIcon(w.type),
              label: 'Worker type',
              value: w.type.label,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildForm(Worker original) {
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
                validator: validateWorkerName,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phone,
                decoration: _fieldDecoration('Phone'),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                validator: validatePhone,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SectionCard(
            title: 'Worker type',
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<WorkerType>(
                  style: SegmentedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: _primaryIndigo,
                    selectedBackgroundColor: _primaryIndigo,
                    selectedForegroundColor: Colors.white,
                  ),
                  showSelectedIcon: false,
                  segments: [
                    for (final t in WorkerType.values)
                      ButtonSegment(
                        value: t,
                        label: Text(t.label),
                        icon: Icon(workerTypeIcon(t)),
                      ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() => _type = s.first),
                ),
              ),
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
