import 'package:flutter/material.dart';
import 'package:roost_app/models/organisation.dart';

/// One organisation's details and what its status means.
class OrganisationDetailPage extends StatelessWidget {
  const OrganisationDetailPage({super.key, required this.organisation});

  final Organisation organisation;

  @override
  Widget build(BuildContext context) {
    final reason = organisation.statusReason;
    return Scaffold(
      appBar: AppBar(title: Text(organisation.name)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Field('Status', organisation.status.label),
          if (organisation.status == OrganisationStatus.draft)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text(
                "Verification isn't available yet. Your organisation can't publish listings until it is verified.",
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ),
          if (reason != null) _Field('Reason', reason),
          _Field('Your role', organisation.myRole.label),
          _Field('Legal name', organisation.legalName),
          if (organisation.registrationNumber != null)
            _Field('Registration number', organisation.registrationNumber!),
          if (organisation.registeredCountry != null)
            _Field('Country', organisation.registeredCountry!),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 15)),
        ],
      ),
    );
  }
}
