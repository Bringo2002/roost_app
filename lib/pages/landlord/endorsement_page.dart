import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/utils/user_message.dart';

class EndorsementPage extends StatefulWidget {
  final String? initialToken;
  final Property? property;

  const EndorsementPage({
    super.key,
    this.initialToken,
    this.property,
  });

  @override
  State<EndorsementPage> createState() => _EndorsementPageState();
}

class _EndorsementPageState extends State<EndorsementPage> {
  final TextEditingController _tokenCtrl = TextEditingController();
  final TextEditingController _verifierNameCtrl = TextEditingController();
  final TextEditingController _verifierPhoneCtrl = TextEditingController();
  Property? _property;
  bool _loading = false;
  bool _submitting = false;
  String? _error;
  bool _endorsedSuccess = false;
  bool _canApprove = false;

  final NumberFormat _currencyFormat = NumberFormat.currency(
    symbol: 'KSh ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    if (widget.property != null) {
      _property = widget.property;
      if (widget.property!.endorsementToken != null) {
        _tokenCtrl.text = widget.property!.endorsementToken!;
      }
    } else if (widget.initialToken != null && widget.initialToken!.isNotEmpty) {
      _tokenCtrl.text = widget.initialToken!;
      _fetchPropertyByToken(widget.initialToken!);
    }
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    _verifierNameCtrl.dispose();
    _verifierPhoneCtrl.dispose();
    super.dispose();
  }

  /// The endorsement endpoint requires the verifier's name and phone, so
  /// Approve stays disabled until both are filled in. Rebuilds only when
  /// the answer flips, not on every keystroke.
  void _updateCanApprove() {
    final canApprove = _verifierNameCtrl.text.trim().isNotEmpty &&
        _verifierPhoneCtrl.text.trim().isNotEmpty;
    if (canApprove != _canApprove) setState(() => _canApprove = canApprove);
  }

  Future<void> _fetchPropertyByToken(String token) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final data = await ApiService.get('/api/properties/endorse/$cleanToken');
      if (mounted) {
        setState(() {
          _property = Property.fromJson(data);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not find a property matching this endorsement token.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _submitEndorsement(bool approve) async {
    if (_property == null) return;
    final token = _property!.endorsementToken ?? _tokenCtrl.text.trim();
    if (approve && token.isEmpty) {
      _showEndorseError(
        'Enter the endorsement code you were sent, then try again.',
      );
      return;
    }

    setState(() => _submitting = true);

    try {
      Property? endorsed;
      if (token.isNotEmpty) {
        if (approve) {
          final res = await ApiService.post('/api/properties/endorse/$token', {
            'verifierName': _verifierNameCtrl.text.trim(),
            'verifierPhone': _verifierPhoneCtrl.text.trim(),
          });
          endorsed = Property.fromJson(res);
        } else {
          await ApiService.post('/api/properties/endorse', {
            'token': token,
            'action': 'decline',
            'propertyId': _property!.id,
          });
        }
      }

      if (mounted) {
        setState(() {
          _submitting = false;
          if (endorsed != null) {
            _property = endorsed;
            _endorsedSuccess = true;
          }
        });

        if (approve) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  Text('Listing successfully endorsed! Trust badge granted.'),
              backgroundColor: AppColors.landlordAccent,
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content:
                  Text('Listing reported. Our compliance team will review it.'),
              backgroundColor: AppColors.destructive,
            ),
          );
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        if (approve) {
          final message = userMessage(
            e,
            'Could not endorse this listing. Please try again.',
            source: 'EndorsementPage',
          );
          _showEndorseError(message);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Endorsement request declined.'),
              backgroundColor: AppColors.destructive,
            ),
          );
          Navigator.pop(context);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context, _property),
        ),
        title: const Text(
          'Landlord Endorsement',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search / Code Input Bar
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Endorsement Code or Token',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Enter the 32-character code sent to your WhatsApp by your caretaker or agent.',
                    style: TextStyle(color: Colors.grey[400], fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _tokenCtrl,
                          style: const TextStyle(
                            color: Colors.white,
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            hintText: 'e.g. 7f9a8b3c...',
                            hintStyle: TextStyle(color: Colors.grey[600]),
                            filled: true,
                            fillColor: AppColors.surfaceContainerHigh,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        onPressed: _loading
                            ? null
                            : () => _fetchPropertyByToken(_tokenCtrl.text),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.white,
                          foregroundColor: AppColors.black,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                        ),
                        child: _loading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.black,
                                ),
                              )
                            : const Text(
                                'Verify',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (_error != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border:
                      Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        color: AppColors.destructive, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                            color: AppColors.destructive, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 24),

            if (_property != null) ...[
              _buildPropertyDetailCard(),
            ] else if (!_loading) ...[
              _buildExplanationCard(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPropertyDetailCard() {
    final p = _property!;
    final isEndorsed = p.landlordEndorsed || _endorsedSuccess;
    final caretakerName = p.caretakerName ?? 'Your Caretaker / Agent';
    final caretakerPhone = p.caretakerPhone ?? p.landlordPhone;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isEndorsed ? AppColors.landlordAccent : Colors.white12,
          width: isEndorsed ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: isEndorsed
                  ? AppColors.landlordAccent.withValues(alpha: 0.15)
                  : AppColors.warning.withValues(alpha: 0.15),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isEndorsed ? Icons.verified : Icons.pending_actions,
                  color:
                      isEndorsed ? AppColors.landlordAccent : AppColors.warning,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  isEndorsed
                      ? 'Landlord Endorsed Listing'
                      : 'Pending Landlord Endorsement',
                  style: TextStyle(
                    color: isEndorsed
                        ? AppColors.landlordAccent
                        : AppColors.warning,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.location_on_outlined,
                                  color: Colors.grey[400], size: 14),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  p.location,
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 13,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${_currencyFormat.format(p.price)}/mo',
                      style: const TextStyle(
                        color: AppColors.landlordAccent,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(color: Colors.white12),
                const SizedBox(height: 16),
                Row(
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: Colors.grey[800],
                      child: const Icon(Icons.person, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            caretakerName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${p.managerRole == "CARETAKER" ? "Caretaker" : "Agent"} ($caretakerPhone)',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'By tapping "Approve & Endorse", you confirm that $caretakerName is authorized to manage and show this property on Roost, and that all rental details listed are accurate.',
                    style: TextStyle(
                      color: Colors.grey[300],
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                if (isEndorsed) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.landlordAccent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.landlordAccent),
                    ),
                    child: const Column(
                      children: [
                        Icon(Icons.check_circle,
                            color: AppColors.landlordAccent, size: 36),
                        SizedBox(height: 8),
                        Text(
                          'Listing Fully Endorsed!',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'This property now displays the "Landlord Endorsed" verified badge to renters.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  _buildVerifierField(
                    controller: _verifierNameCtrl,
                    label: 'Your full name',
                    keyboardType: TextInputType.name,
                  ),
                  const SizedBox(height: 12),
                  _buildVerifierField(
                    controller: _verifierPhoneCtrl,
                    label: 'Your phone number',
                    keyboardType: TextInputType.phone,
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _submitting || !_canApprove
                          ? null
                          : () => _submitEndorsement(true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.landlordAccent,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.black,
                              ),
                            )
                          : const Text(
                              'Approve & Endorse Listing',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed:
                          _submitting ? null : () => _submitEndorsement(false),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.destructive,
                      ),
                      child: const Text(
                        'Decline / Report Unauthorized Listing',
                        style: TextStyle(fontSize: 13),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showEndorseError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.destructive,
      ),
    );
  }

  Widget _buildVerifierField({
    required TextEditingController controller,
    required String label,
    required TextInputType keyboardType,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      onChanged: (_) => _updateCanApprove(),
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey[500]),
        filled: true,
        fillColor: AppColors.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildExplanationCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.shield_outlined,
                  color: AppColors.landlordAccent, size: 24),
              SizedBox(width: 10),
              Text(
                'How Landlord Endorsement Works',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildStepRow(
            '1',
            'Caretaker / Agent submits listing',
            'When a caretaker or agent adds a property, they enter the landlord\'s phone number to generate an endorsement link.',
          ),
          const SizedBox(height: 12),
          _buildStepRow(
            '2',
            'Landlord receives WhatsApp code',
            'The owner receives a direct message with a 32-character endorsement token.',
          ),
          const SizedBox(height: 12),
          _buildStepRow(
            '3',
            'Verify & unlock Trust Badge',
            'Enter the token above to review details and grant the official "Landlord Endorsed" badge to your listing.',
          ),
        ],
      ),
    );
  }

  Widget _buildStepRow(String number, String title, String body) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: const BoxDecoration(
            color: AppColors.landlordAccent,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: TextStyle(color: Colors.grey[400], fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
