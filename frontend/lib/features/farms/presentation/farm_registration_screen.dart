import 'package:flutter/material.dart';

import '../application/farm_controller.dart';
import '../data/farm_models.dart';

class FarmRegistrationScreen extends StatefulWidget {
  const FarmRegistrationScreen({required this.controller, super.key});

  final FarmController controller;

  @override
  State<FarmRegistrationScreen> createState() => _FarmRegistrationScreenState();
}

class _FarmRegistrationScreenState extends State<FarmRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  final _localityController = TextEditingController();
  final _regionController = TextEditingController();
  final _countryController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    _localityController.dispose();
    _regionController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || widget.controller.isRegistering) {
      return;
    }
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSubmitting = true);
    final farm = await widget.controller.registerFarm(
      FarmRequest(
        name: _nameController.text.trim(),
        description: _optionalValue(_descriptionController),
        addressLine: _optionalValue(_addressController),
        locality: _optionalValue(_localityController),
        region: _optionalValue(_regionController),
        country: _optionalValue(_countryController),
      ),
    );
    if (mounted && farm != null) {
      Navigator.of(context).pop(farm);
    }
    if (mounted) {
      setState(() => _isSubmitting = false);
    }
  }

  String? _optionalValue(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  String? _requiredName(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) {
      return 'Enter a farm name.';
    }
    if (name.length > 150) {
      return 'Farm name must be 150 characters or fewer.';
    }
    return null;
  }

  String? _optionalLength(String? value, int maxLength, String label) {
    if ((value?.trim().length ?? 0) > maxLength) {
      return '$label must be $maxLength characters or fewer.';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Register a farm')),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: widget.controller,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Farm details',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Add the basic information for your farm.',
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 24),
                          TextFormField(
                            key: const Key('farm.registration.name'),
                            controller: _nameController,
                            decoration: const InputDecoration(
                              labelText: 'Farm name *',
                              prefixIcon: Icon(Icons.agriculture_outlined),
                            ),
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            maxLength: 150,
                            validator: _requiredName,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('farm.registration.description'),
                            controller: _descriptionController,
                            decoration: const InputDecoration(
                              labelText: 'Description (optional)',
                              alignLabelWithHint: true,
                            ),
                            maxLines: 3,
                            maxLength: 500,
                            validator: (value) =>
                                _optionalLength(value, 500, 'Description'),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('farm.registration.addressLine'),
                            controller: _addressController,
                            decoration: const InputDecoration(
                              labelText: 'Address line (optional)',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                            textInputAction: TextInputAction.next,
                            maxLength: 255,
                            validator: (value) =>
                                _optionalLength(value, 255, 'Address line'),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('farm.registration.locality'),
                            controller: _localityController,
                            decoration: const InputDecoration(
                              labelText: 'Locality (optional)',
                            ),
                            textInputAction: TextInputAction.next,
                            maxLength: 120,
                            validator: (value) =>
                                _optionalLength(value, 120, 'Locality'),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('farm.registration.region'),
                            controller: _regionController,
                            decoration: const InputDecoration(
                              labelText: 'Region (optional)',
                            ),
                            textInputAction: TextInputAction.next,
                            maxLength: 120,
                            validator: (value) =>
                                _optionalLength(value, 120, 'Region'),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const Key('farm.registration.country'),
                            controller: _countryController,
                            decoration: const InputDecoration(
                              labelText: 'Country (optional)',
                            ),
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            maxLength: 120,
                            validator: (value) =>
                                _optionalLength(value, 120, 'Country'),
                            onFieldSubmitted: (_) => _submit(),
                          ),
                          if (widget.controller.errorMessage != null) ...[
                            const SizedBox(height: 16),
                            Container(
                              key: const Key('farm.registration.error'),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colors.errorContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                widget.controller.errorMessage!,
                                style: TextStyle(
                                  color: colors.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            key: const Key('farm.registration.submit'),
                            onPressed:
                                _isSubmitting || widget.controller.isRegistering
                                ? null
                                : _submit,
                            icon: widget.controller.isRegistering
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.check),
                            label: Text(
                              widget.controller.isRegistering
                                  ? 'Registering farm'
                                  : 'Register farm',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
