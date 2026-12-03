import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/application_request.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/application_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/theme/app_colors.dart';

/// What an applicant can say about their work. [value] is what the host sees
/// in their applications list, so it stays English whatever the app language.
enum EmploymentStatus {
  employed('Employed'),
  selfEmployed('Self-employed'),
  student('Student'),
  unemployed('Unemployed'),
  other('Other');

  const EmploymentStatus(this.value);

  /// The text sent to the backend.
  final String value;

  /// The label shown to the applicant, in their language.
  String label(AppLocalizations l10n) => switch (this) {
        EmploymentStatus.employed => l10n.applyEmploymentEmployed,
        EmploymentStatus.selfEmployed => l10n.applyEmploymentSelfEmployed,
        EmploymentStatus.student => l10n.applyEmploymentStudent,
        EmploymentStatus.unemployed => l10n.applyEmploymentUnemployed,
        EmploymentStatus.other => l10n.applyEmploymentOther,
      };
}

/// Whether the signed-in user may be offered the Apply button for [property].
///
/// False when nobody is signed in ([viewerEmail] null or blank), when the
/// listing is taken or has no id yet, and when the viewer is the listing's own
/// host. Emails are compared ignoring case. The backend still has the final
/// say, this only avoids showing an action that cannot succeed.
bool canApplyFor(Property property, String? viewerEmail) {
  final viewer = viewerEmail?.trim().toLowerCase();
  if (viewer == null || viewer.isEmpty) return false;
  if (property.id == null || !property.available) return false;
  final ownerEmail = property.owner?.email.trim().toLowerCase();
  return ownerEmail != viewer;
}

/// The form a tenant fills in to apply for a listing.
///
/// Pops with `true` once the application has been submitted, and with nothing
/// if the tenant goes back without applying, so the page that opened it can
/// confirm the result.
class ApplyPage extends StatefulWidget {
  /// Opens the form for the listing [propertyId], titled [propertyTitle].
  const ApplyPage({
    super.key,
    required this.propertyId,
    required this.propertyTitle,
  });

  /// The listing being applied for.
  final int propertyId;

  /// Shown under the page title so the tenant knows what they are applying for.
  final String propertyTitle;

  @override
  State<ApplyPage> createState() => _ApplyPageState();
}

class _ApplyPageState extends State<ApplyPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _nationalIdCtrl = TextEditingController();
  final _incomeCtrl = TextEditingController();

  EmploymentStatus? _employment;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prefillName();
  }

  /// Starts the name field with the signed-in user's name, unless they have
  /// already begun typing.
  Future<void> _prefillName() async {
    final name = await AuthService.getUserName();
    if (!mounted || name == null || _nameCtrl.text.isNotEmpty) return;
    _nameCtrl.text = name;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nationalIdCtrl.dispose();
    _incomeCtrl.dispose();
    super.dispose();
  }

  String? _nullIfBlank(String text) {
    final trimmed = text.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// The income as a number, or null when blank or not a number.
  double? _parseIncome(String text) =>
      double.tryParse(text.trim().replaceAll(',', ''));

  String? _validateText(String? value, AppLocalizations l10n,
      {required bool required}) {
    final trimmed = (value ?? '').trim();
    if (required && trimmed.isEmpty) return l10n.applyFullNameRequired;
    if (trimmed.length > ApplicationRequest.maxTextLength) {
      return l10n.applyTooLong(ApplicationRequest.maxTextLength);
    }
    return null;
  }

  String? _validateIncome(String? value, AppLocalizations l10n) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    final income = _parseIncome(text);
    if (income == null || income < 0) return l10n.applyIncomeInvalid;
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });

    final request = ApplicationRequest(
      propertyId: widget.propertyId,
      fullName: _nameCtrl.text.trim(),
      nationalId: _nullIfBlank(_nationalIdCtrl.text),
      employmentStatus: _employment?.value,
      monthlyIncome: _parseIncome(_incomeCtrl.text),
    );
    try {
      await ApplicationService.submit(request);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    }
  }

  InputDecoration _decoration(String label, {String? prefixText}) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      labelText: label,
      prefixText: prefixText,
      labelStyle: const TextStyle(color: AppColors.textSecondary),
      filled: true,
      fillColor: AppColors.surfaceContainer,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(AppColors.surfaceContainerHigh),
      enabledBorder: border(AppColors.surfaceContainerHigh),
      focusedBorder: border(AppColors.white, 1.5),
      errorBorder: border(AppColors.destructive),
      focusedErrorBorder: border(AppColors.destructive, 1.5),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        iconTheme: const IconThemeData(color: AppColors.white),
        title: Text(l10n.applyTitle,
            style: const TextStyle(color: AppColors.white)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.propertyTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.applyIntro,
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 13.5),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _nameCtrl,
                  enabled: !_submitting,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  style: const TextStyle(color: AppColors.white),
                  decoration: _decoration(l10n.applyFullNameLabel),
                  validator: (v) => _validateText(v, l10n, required: true),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nationalIdCtrl,
                  enabled: !_submitting,
                  textInputAction: TextInputAction.next,
                  style: const TextStyle(color: AppColors.white),
                  decoration: _decoration(l10n.applyNationalIdLabel),
                  validator: (v) => _validateText(v, l10n, required: false),
                ),
                const SizedBox(height: 20),
                Text(
                  l10n.applyEmploymentLabel,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final status in EmploymentStatus.values)
                      ChoiceChip(
                        label: Text(status.label(l10n)),
                        selected: _employment == status,
                        onSelected: _submitting
                            ? null
                            : (selected) => setState(
                                () => _employment = selected ? status : null),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _incomeCtrl,
                  enabled: !_submitting,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  style: const TextStyle(color: AppColors.white),
                  decoration: _decoration(
                    l10n.applyIncomeLabel,
                    prefixText: '${CountryService.config.currencySymbol} ',
                  ),
                  validator: (v) => _validateIncome(v, l10n),
                ),
                const SizedBox(height: 24),
                if (_error != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.destructive.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.destructive.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded,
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
                  const SizedBox(height: 16),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _submitting ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.white,
                      foregroundColor: AppColors.black,
                      disabledBackgroundColor: AppColors.grey800,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _submitting
                        ? SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              color: AppColors.white,
                              strokeWidth: 2.5,
                              semanticsLabel: l10n.applySubmitting,
                            ),
                          )
                        : Text(
                            l10n.applySubmit,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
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
