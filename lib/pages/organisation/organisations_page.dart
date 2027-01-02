import 'package:flutter/material.dart';
import 'package:roost_app/models/organisation.dart';
import 'package:roost_app/pages/organisation/create_organisation_page.dart';
import 'package:roost_app/pages/organisation/invitations_page.dart';
import 'package:roost_app/pages/organisation/organisation_detail_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/organisation_service.dart';
import 'package:roost_app/theme/app_colors.dart';

/// The organisations you belong to, with a way to register another.
class OrganisationsPage extends StatefulWidget {
  const OrganisationsPage({super.key});

  @override
  State<OrganisationsPage> createState() => _OrganisationsPageState();
}

class _OrganisationsPageState extends State<OrganisationsPage> {
  List<Organisation> _items = const [];
  int _nextPage = 0;
  bool _hasNext = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(fromStart: true);
  }

  Future<void> _load({required bool fromStart}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await OrganisationService.mine(page: fromStart ? 0 : _nextPage);
      if (!mounted) return;
      setState(() {
        _items = fromStart ? page.items : [..._items, ...page.items];
        _nextPage = fromStart ? 1 : _nextPage + 1;
        _hasNext = page.hasNext;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toUserMessage('Could not load your organisations. Please try again.');
        _loading = false;
      });
    }
  }

  Future<void> _create() async {
    final created = await Navigator.push<Organisation>(
      context,
      MaterialPageRoute(builder: (_) => const CreateOrganisationPage()),
    );
    if (created == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${created.name} created')),
    );
    await _load(fromStart: true);
  }

  Future<void> _openInvitations() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const InvitationsPage()),
    );
    // Accepting one adds an organisation to this list.
    if (mounted) await _load(fromStart: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Organisations'),
        actions: [
          TextButton(
            key: const Key('invitations-button'),
            onPressed: _openInvitations,
            child: const Text('Invitations'),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: AppColors.white));
    }
    if (_error != null && _items.isEmpty) {
      return _Message(
        title: _error!,
        action: OutlinedButton(
          key: const Key('organisations-retry-button'),
          onPressed: () => _load(fromStart: true),
          child: const Text('Try again'),
        ),
      );
    }
    if (_items.isEmpty) {
      return _Message(
        title: 'No organisation yet',
        body: 'Register your property management company to work on listings as a team.',
        action: _createButton(),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final organisation in _items)
          ListTile(
            key: Key('organisation-${organisation.id}'),
            leading: const Icon(Icons.business_outlined, color: AppColors.white),
            title: Text(organisation.name, style: const TextStyle(color: Colors.white)),
            subtitle: Text(
              '${organisation.status.label}, ${organisation.myRole.label}',
              style: const TextStyle(color: Colors.grey),
            ),
            trailing: const Icon(Icons.chevron_right, color: Colors.grey),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => OrganisationDetailPage(organisation: organisation)),
            ),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
          ),
        if (_hasNext)
          TextButton(
            key: const Key('organisations-more-button'),
            onPressed: _loading ? null : () => _load(fromStart: false),
            child: const Text('Show more'),
          ),
        const SizedBox(height: 16),
        Center(child: _createButton()),
      ],
    );
  }

  Widget _createButton() => ElevatedButton(
        key: const Key('create-organisation-button'),
        onPressed: _create,
        child: const Text('Create organisation'),
      );
}

class _Message extends StatelessWidget {
  const _Message({required this.title, this.body, required this.action});

  final String title;
  final String? body;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(body!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 13)),
            ],
            const SizedBox(height: 16),
            action,
          ],
        ),
      ),
    );
  }
}
