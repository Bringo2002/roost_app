import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:roost_app/models/organisation_invitation.dart';
import 'package:roost_app/pages/profile/phone_verification_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/organisation_service.dart';
import 'package:roost_app/theme/app_colors.dart';

/// Invitations to join an organisation, matched on your verified phone number.
class InvitationsPage extends StatefulWidget {
  const InvitationsPage({super.key});

  @override
  State<InvitationsPage> createState() => _InvitationsPageState();
}

class _InvitationsPageState extends State<InvitationsPage> {
  List<OrganisationInvitation> _items = const [];
  int _nextPage = 0;
  bool _hasNext = false;
  bool _phoneVerified = true;
  bool _loading = true;
  String? _error;

  /// The invitation being accepted, so a double tap sends one request.
  int? _accepting;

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
      final verified = await OrganisationService.hasVerifiedPhone();
      final page = await OrganisationService.myInvitations(page: fromStart ? 0 : _nextPage);
      if (!mounted) return;
      setState(() {
        _phoneVerified = verified;
        _items = fromStart ? page.items : [..._items, ...page.items];
        _nextPage = fromStart ? 1 : _nextPage + 1;
        _hasNext = page.hasNext;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toUserMessage('Could not load your invitations. Please try again.');
        _loading = false;
      });
    }
  }

  Future<void> _accept(OrganisationInvitation invitation) async {
    if (_accepting != null) return;
    setState(() => _accepting = invitation.id);
    try {
      await OrganisationService.accept(invitation.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('You joined ${invitation.name}')),
      );
      await _load(fromStart: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toUserMessage('Could not accept the invitation. Please try again.'))),
      );
    } finally {
      if (mounted) setState(() => _accepting = null);
    }
  }

  Future<void> _verifyPhone() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const PhoneVerificationPage()),
    );
    if (mounted) await _load(fromStart: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Invitations')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading && _items.isEmpty) {
      return const Center(child: CircularProgressIndicator(color: AppColors.white));
    }
    if (_error != null && _items.isEmpty) {
      return _centred(
        _error!,
        OutlinedButton(
          key: const Key('invitations-retry-button'),
          onPressed: () => _load(fromStart: true),
          child: const Text('Try again'),
        ),
      );
    }
    if (!_phoneVerified) {
      return _centred(
        'Verify your phone number to see invitations sent to it.',
        ElevatedButton(
          key: const Key('invitations-verify-button'),
          onPressed: _verifyPhone,
          child: const Text('Verify phone number'),
        ),
      );
    }
    if (_items.isEmpty) {
      return _centred('No invitations. Ask your admin to invite the number on your account.', null);
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final invitation in _items)
          ListTile(
            title: Text(invitation.name, style: const TextStyle(color: Colors.white)),
            subtitle: Text(
              'Join as ${invitation.role.label}. Expires ${DateFormat.yMMMd().format(invitation.expiresAt.toLocal())}',
              style: const TextStyle(color: Colors.grey),
            ),
            trailing: OutlinedButton(
              key: Key('accept-${invitation.id}'),
              onPressed: _accepting == null ? () => _accept(invitation) : null,
              child: const Text('Accept'),
            ),
          ),
        if (_error != null)
          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
        if (_hasNext)
          TextButton(
            onPressed: _loading ? null : () => _load(fromStart: false),
            child: const Text('Show more'),
          ),
      ],
    );
  }

  Widget _centred(String message, Widget? action) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey, fontSize: 14)),
            if (action != null) ...[const SizedBox(height: 16), action],
          ],
        ),
      ),
    );
  }
}
