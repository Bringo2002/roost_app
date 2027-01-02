import 'package:flutter/material.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/services/organisation_service.dart';

/// Registers an organisation. Pops with the new organisation on success.
class CreateOrganisationPage extends StatefulWidget {
  const CreateOrganisationPage({super.key});

  @override
  State<CreateOrganisationPage> createState() => _CreateOrganisationPageState();
}

class _CreateOrganisationPageState extends State<CreateOrganisationPage> {
  final _formKey = GlobalKey<FormState>();
  final _legalName = TextEditingController();
  final _displayName = TextEditingController();
  final _registrationNumber = TextEditingController();
  final _country = TextEditingController(text: CountryService.config.code);
  bool _saving = false;

  @override
  void dispose() {
    _legalName.dispose();
    _displayName.dispose();
    _registrationNumber.dispose();
    _country.dispose();
    super.dispose();
  }

  String? _checkLegalName(String? value) =>
      (value?.trim() ?? '').isEmpty ? 'Enter the registered company name' : null;

  /// The server uses the legal name when this is blank, but only if it fits.
  String? _checkDisplayName(String? value) =>
      (value?.trim() ?? '').isEmpty && _legalName.text.trim().length > 120
          ? 'Enter a shorter name to show people'
          : null;

  String? _checkCountry(String? value) {
    final code = value?.trim() ?? '';
    return code.isEmpty || RegExp(r'^[A-Za-z]{2}$').hasMatch(code)
        ? null
        : 'Use a two-letter code, such as KE';
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final created = await OrganisationService.create(
        legalName: _legalName.text,
        displayName: _displayName.text,
        registrationNumber: _registrationNumber.text,
        registeredCountry: _country.text,
      );
      if (!mounted) return;
      Navigator.pop(context, created);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toUserMessage('Could not create the organisation. Please try again.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create organisation')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const Key('organisation-legal-name'),
              controller: _legalName,
              maxLength: 200,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Registered company name'),
              validator: _checkLegalName,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('organisation-display-name'),
              controller: _displayName,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name shown to people (optional)'),
              validator: _checkDisplayName,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('organisation-registration-number'),
              controller: _registrationNumber,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Registration number (optional)'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('organisation-country'),
              controller: _country,
              maxLength: 2,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Country of registration (optional)'),
              validator: _checkCountry,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              key: const Key('organisation-submit'),
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? 'Creating…' : 'Create organisation'),
            ),
          ],
        ),
      ),
    );
  }
}
