import 'package:material_ui/material_ui.dart';
import 'package:housekeeping_management_system/core/themes/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:housekeeping_management_system/features/workers/data/worker.dart';
import 'package:housekeeping_management_system/features/workers/providers/worker_provider.dart';

// Theme colours
const Color _primaryIndigo = AppColors.primaryIndigo;
const Color _lightIndigo = Color(0xFFE8EAF6);
const Color _background = Color(0xFFF5F6FC);
const Color _greyText = Color(0xFF757B91);

class AddWorkerPage extends ConsumerStatefulWidget {
  const AddWorkerPage({super.key});

  @override
  ConsumerState<AddWorkerPage> createState() => _AddWorkerPageState();
}

class _AddWorkerPageState extends ConsumerState<AddWorkerPage> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  WorkerType _selectedType = WorkerType.maid;

  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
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

  Future<void> _addWorker() async {
    if (!_formKey.currentState!.validate()) return;

    final worker = Worker(
      id: 0, // Database generates the actual Worker_ID.
      name: _nameController.text.trim(),
      phone: _phoneController.text.replaceAll(RegExp(r'[^0-9]'), ''),
      type: _selectedType,
    );

    setState(() => _isLoading = true);

    try {
      final workerId = await ref.read(workerRepositoryProvider).add(worker);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Worker added successfully! ID: $workerId'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, true);
    } on DuplicateWorkerPhoneException {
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
          content: Text('Failed to add worker: $e'),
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
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Add Worker',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSectionTitle('Worker Information'),

                // Worker Name
                TextFormField(
                  controller: _nameController,
                  decoration: _decoration('Worker Name'),
                  textCapitalization: TextCapitalization.words,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter worker name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Phone Number
                TextFormField(
                  controller: _phoneController,
                  decoration: _decoration('Phone Number'),
                  keyboardType: TextInputType.phone,
                  validator: validatePhone,
                ),
                const SizedBox(height: 16),

                // Worker Type
                DropdownButtonFormField<WorkerType>(
                  initialValue: _selectedType,
                  decoration: _decoration('Worker Type'),
                  items: WorkerType.values.map((type) {
                    return DropdownMenuItem<WorkerType>(
                      value: type,
                      child: Text(type.label),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value == null) return;

                    setState(() {
                      _selectedType = value;
                    });
                  },
                ),

                const SizedBox(height: 32),

                // Add Worker Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _addWorker,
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
                            'Add Worker',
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
