import 'package:flutter/material.dart';
import 'package:roost_app/pages/organisation/organisations_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/organisation_service.dart';
import 'package:roost_app/theme/app_colors.dart';

/// The profile menu's way into organisations. It stays out of the menu while
/// the server has the feature switched off (it answers 404). Any other failure
/// still shows it, so the page can report the problem and offer a retry.
class OrganisationsMenuTile extends StatefulWidget {
  const OrganisationsMenuTile({super.key});

  @override
  State<OrganisationsMenuTile> createState() => _OrganisationsMenuTileState();
}

class _OrganisationsMenuTileState extends State<OrganisationsMenuTile> {
  bool _available = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    var available = true;
    try {
      await OrganisationService.mine();
    } catch (e) {
      available = !(e is ApiException && e.statusCode == 404);
    }
    if (mounted) setState(() => _available = available);
  }

  @override
  Widget build(BuildContext context) {
    if (!_available) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(Icons.business_outlined, color: AppColors.white),
          title: const Text(
            'Organisations',
            style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
          ),
          subtitle: const Text(
            'Work on listings as a company',
            style: TextStyle(color: Colors.grey, fontSize: 12),
          ),
          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const OrganisationsPage()),
          ),
        ),
        const Divider(height: 1, color: AppColors.divider),
      ],
    );
  }
}
