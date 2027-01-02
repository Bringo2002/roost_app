import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:geolocator/geolocator.dart' show Position;
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:roost_app/models/listing_review.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/models/property_verification.dart';
import 'package:roost_app/utils/gps_verification_message.dart';
import 'package:roost_app/utils/neighbourhood_suggestion.dart';
import 'package:roost_app/utils/publication_errors.dart';
import 'package:roost_app/utils/verification_checklist.dart';
import 'package:roost_app/pages/profile/phone_verification_page.dart';
import 'package:roost_app/pages/search/property_detail_page.dart';
import 'package:roost_app/services/api_error_reporting.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/doc_verification_service.dart';
import 'package:roost_app/services/location_service.dart';
import 'package:roost_app/services/property_document_service.dart';
import 'package:roost_app/services/property_draft_service.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/landlord/amenities_step.dart';
import 'package:roost_app/widgets/landlord/amenity_options.dart';
import 'package:roost_app/widgets/landlord/landlord_input_decoration.dart';
import 'package:roost_app/widgets/landlord/review_step.dart';
import 'package:roost_app/widgets/property/property_card.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:intl/intl.dart';
import 'package:roost_app/services/rent_estimator_service.dart';
import 'package:roost_app/utils/request_key.dart';
import 'package:roost_app/widgets/property/listing_completion_sheet.dart';

part 'add_property/photos_section.dart';
part 'add_property/basics_section.dart';
part 'add_property/location_section.dart';
part 'add_property/verification_section.dart';
part 'add_property/amenities_section.dart';
part 'add_property/contact_section.dart';
part 'add_property/review_section.dart';
part 'add_property/persistence.dart';
part 'add_property/wizard_widgets.dart';

// ─── House type options ────────────────────────────────────────────────────

const _houseTypes = ['BEDSITTER', 'STUDIO', '1BR', '2BR', '3BR+'];

const _houseTypeLabels = {
  'BEDSITTER': 'Bedsitter',
  'STUDIO': 'Studio',
  '1BR': '1 Bed',
  '2BR': '2 Bed',
  '3BR+': '3 Bed+',
};

// ─── Step labels ──────────────────────────────────────────────────────────

const _stepLabels = [
  'Photos',
  'Basics',
  'Location',
  'Amenities',
  'Contact',
  'Review'
];

/// The step index of the Location step in [_stepLabels].
const _locationStep = 2;

const int _minPhotos = 3;
const int _maxPhotos = 30;

// ─── Main widget ──────────────────────────────────────────────────────────

class AddPropertyPage extends StatefulWidget {
  const AddPropertyPage({
    super.key,
    this.editingProperty,
    this.initialStep,
    this.autoPickDocument = false,
  });

  /// When set, the page opens pre-filled with this listing's data and
  /// submits as an update (PUT) instead of creating a new listing.
  final Property? editingProperty;

  /// Optional step index to open the wizard at directly (e.g. 2 for Location & Docs).
  final int? initialStep;

  /// If true, automatically triggers the document picker upon opening.
  final bool autoPickDocument;

  @override
  State<AddPropertyPage> createState() => _AddPropertyPageState();
}

class _AddPropertyPageState extends State<AddPropertyPage> {
  int _step = 0;
  bool _isLoading = false;
  bool _movingForward = true;

  final _titleCtrl = TextEditingController();
  final _buildingNameCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();

  /// The area last suggested from the phone's location and written into the
  /// location field. Tells an untouched suggestion from text the lister typed.
  String? _suggestedLocation;

  /// Whether the quiet lookup on arriving at the Location step has run; it
  /// runs once per visit to the wizard.
  bool _areaLookupStarted = false;

  /// True while the location field still holds the suggested area unchanged.
  bool get _showingAreaSuggestion =>
      _suggestedLocation != null &&
      _locationCtrl.text.trim() == _suggestedLocation;
  final _priceCtrl = TextEditingController();
  final _depositCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  final _waterFeeCtrl = TextEditingController();
  final _garbageFeeCtrl = TextEditingController();
  final _serviceChargeCtrl = TextEditingController();
  int _depositMonths = 1;
  String _electricityType = 'tokens';

  // Stepper-based instead of raw text fields
  int _bedrooms = 1;
  int _bathrooms = 1;

  String _houseType = '1BR';
  RentEstimate? _aiRentEstimate;
  bool _loadingAiEstimate = false;
  double? _latitude;
  double? _longitude;
  bool _locationConfirmed = false;
  bool _gpsVerified = false;

  /// What the backend says is verified about this listing, as of the last
  /// save. Null until the listing has been saved at least once.
  PropertyVerification? _verification;
  bool _checkingGps = false;

  // Amenity toggles — keyed by AmenityOption.key
  final Map<String, bool> _amenityState = {
    'furnished': false,
    'parking': false,
    'wifi': false,
    'water': true,
    'security': true,
    'balcony': false,
    'petFriendly': false,
  };
  final List<String> _customAmenities = [];

  final List<String> _imageUrls = [];
  String? _videoUrl;
  final ImagePicker _picker = ImagePicker();
  bool _uploadingPhotos = false;
  int _uploadDone = 0;
  int _uploadTotal = 0;
  bool _uploadingVideo = false;
  bool _autosaving = false;
  int? _draftId;

  /// The listing as the backend returned it from the latest save.
  Property? _savedListing;

  /// The form as last loaded or saved, to tell whether leaving would lose work.
  String? _savedForm;

  /// Identifies this wizard's create request. Sent with every save that has to
  /// create the listing, so a first save that timed out after the server made
  /// the listing is recognised on retry instead of creating a second one.
  final String _clientRequestId = newRequestKey();

  // Document Upload & Verification Checkpoints
  final List<String> _documentUrls = [];

  /// The type the lister picked for each document reference in this session.
  /// A reference carries no name, so this is what the list shows; a restored
  /// draft has none and shows a plain fallback.
  final Map<String, String> _documentLabels = {};
  final List<DocVerificationResult> _docResults = [];
  String _selectedDocType = 'Title Deed / Ownership';
  bool _uploadingDocument = false;
  bool _analyzingDocument = false;

  // Management Role
  String _managerRole = 'LANDLORD'; // 'LANDLORD' | 'CARETAKER' | 'AGENT'
  bool _caretakerLivesOnSite = true;
  bool _noViewingFeePledge = false;
  final _caretakerNameCtrl = TextEditingController();
  final _caretakerPhoneCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _ownerPhoneCtrl = TextEditingController();

  // The checklist and badge come from what the backend says is verified, not
  // from the wizard's own flags: a typed phone number is not a verified one,
  // and an uploaded document is not an accepted one.
  VerificationChecklist get _checklist => VerificationChecklist(_verification);

  int get _verificationScore => _checklist.stepsDone;

  bool get _isEarnedVerified => _checklist.badgeEarned;

  final Map<String, String> _errors = {};

  void _clearError(String key) {
    if (_errors.containsKey(key)) setState(() => _errors.remove(key));
  }

  bool get _busy =>
      _isLoading || _uploadingPhotos || _uploadingVideo || _autosaving;

  bool get _isEditing => widget.editingProperty != null;

  /// Status for non-publishing saves; keeps a live listing live while editing.
  String get _progressStatus {
    final editing = widget.editingProperty;
    return PropertyDraftService.statusForProgressSave(editing?.status);
  }

  // ── Lifecycle ──────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    if (widget.initialStep != null) {
      _step = widget.initialStep!.clamp(0, _stepLabels.length - 1);
    }
    if (_step == _locationStep) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _suggestAreaOnEntry();
      });
    }
    if (widget.autoPickDocument) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _pickVerificationDocument();
      });
    }
    _draftId = widget.editingProperty?.id;
    final p = widget.editingProperty;
    if (p == null) return;

    _titleCtrl.text = p.title;
    _buildingNameCtrl.text = p.buildingName ?? '';
    _locationCtrl.text = p.location;
    _priceCtrl.text = p.price == p.price.roundToDouble()
        ? p.price.toInt().toString()
        : p.price.toString();
    _waterFeeCtrl.text = p.waterFee > 0 ? (p.waterFee == p.waterFee.roundToDouble() ? p.waterFee.toInt().toString() : p.waterFee.toString()) : '';
    _garbageFeeCtrl.text = p.garbageFee > 0 ? (p.garbageFee == p.garbageFee.roundToDouble() ? p.garbageFee.toInt().toString() : p.garbageFee.toString()) : '';
    _serviceChargeCtrl.text = p.serviceCharge > 0 ? (p.serviceCharge == p.serviceCharge.roundToDouble() ? p.serviceCharge.toInt().toString() : p.serviceCharge.toString()) : '';
    _depositMonths = p.depositMonths;
    _electricityType = p.electricityType;
    _bedrooms = p.bedrooms;
    _bathrooms = p.bathrooms;
    _descriptionCtrl.text = p.description;
    _phoneCtrl.text = p.landlordPhone;
    _houseType = p.houseType;

    if (p.latitude != null && p.longitude != null) {
      _latitude = p.latitude;
      _longitude = p.longitude;
      _locationConfirmed = true;
    }
    _gpsVerified = p.gpsVerified;
    _verification = p.verification;
    _amenityState['furnished'] = p.furnished;
    _amenityState['parking'] = p.parking;
    _amenityState['wifi'] = p.wifi;
    _amenityState['water'] = p.water;
    _amenityState['security'] = p.security;
    _amenityState['balcony'] = p.balcony;
    _amenityState['petFriendly'] = p.petFriendly;

    _imageUrls.addAll(p.imageUrls);
    _documentUrls.addAll(p.documentUrls);
    _customAmenities.addAll(p.customAmenities);
    _videoUrl = p.videoUrl;

    // Management role fields
    _managerRole = p.managerRole;
    _caretakerLivesOnSite = p.caretakerLivesOnSite;
    _caretakerNameCtrl.text = p.caretakerName ?? '';
    _caretakerPhoneCtrl.text = p.caretakerPhone ?? '';
    _ownerNameCtrl.text = p.ownerVerifyName ?? '';
    _ownerPhoneCtrl.text = p.ownerVerifyPhone ?? '';

    _savedForm = _formSnapshot(_buildPayload(status: _progressStatus));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _buildingNameCtrl.dispose();
    _locationCtrl.dispose();
    _priceCtrl.dispose();
    _depositCtrl.dispose();
    _descriptionCtrl.dispose();
    _phoneCtrl.dispose();
    _caretakerNameCtrl.dispose();
    _caretakerPhoneCtrl.dispose();
    _ownerNameCtrl.dispose();
    _ownerPhoneCtrl.dispose();
    super.dispose();
  }

  // ── Validation ─────────────────────────────────────────────────────────

  bool _validateStep(int step) {
    final errors = <String, String>{};
    switch (step) {
      case 0:
        if (_imageUrls.length < _minPhotos) {
          errors['photos'] = 'Add at least $_minPhotos photos to continue';
        }
        break;
      case 1:
        if (_titleCtrl.text.trim().isEmpty) {
          errors['title'] = 'Give your listing a title';
        }
        final price = double.tryParse(_priceCtrl.text.trim());
        if (_priceCtrl.text.trim().isEmpty) {
          errors['price'] = 'Enter the monthly rent';
        } else if (price == null || price <= 0) {
          errors['price'] = 'Enter a valid amount';
        }
        break;
      case 2:
        if (_locationCtrl.text.trim().isEmpty) {
          errors['locationText'] = 'Add a neighborhood or street';
        }
        if (!_locationConfirmed) {
          errors['gps'] = 'Use your current location to continue';
        }
        break;
      case 3:
        break;
      case 4:
        if (_phoneCtrl.text.trim().isEmpty) {
          errors['phone'] = 'Add a contact phone number';
        }
        if (_managerRole != 'LANDLORD') {
          if (_caretakerNameCtrl.text.trim().isEmpty) {
            errors['caretakerName'] = 'Enter the name of the on-site contact';
          }
          if (_caretakerPhoneCtrl.text.trim().isEmpty) {
            errors['caretakerPhone'] = 'Enter their phone number';
          }
        }
        break;
    }
    setState(() {
      _errors
        ..clear()
        ..addAll(errors);
    });
    return errors.isEmpty;
  }

  Future<void> _submitProperty() async {
    for (var s = 0; s <= 4; s++) {
      if (!_validateStep(s)) {
        if (!mounted) return;
        setState(() => _step = s);
        return;
      }
    }
    // Busy before the phone check, not after it: the check can take seconds on
    // a poor connection, and each further tap would publish again.
    setState(() => _isLoading = true);
    try {
      if (!await _ensurePhoneVerified() || !mounted) return;
      await _persist(_buildPayload(status: 'PUBLISHED'));
      if (!mounted) return;
      setState(() => _isLoading = false);
      await _showSuccessDialog();
    } catch (e) {
      if (mounted) {
        if (e is ApiException && e.violations.isNotEmpty) {
          _showPublicationErrors(WizardPublicationErrors.from(e.violations));
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to publish listing: $e')),
          );
        }
      }
    } finally {
      if (mounted && _isLoading) setState(() => _isLoading = false);
    }
  }

  /// Shows what the backend says is missing on the inputs it belongs to and
  /// jumps to the earliest step with something to fix.
  void _showPublicationErrors(WizardPublicationErrors result) {
    setState(() {
      _errors
        ..clear()
        ..addAll(result.errors);
      final step = result.firstStep;
      if (step != null) {
        _step = step;
      }
    });
    final message = result.unplacedMessages.isEmpty
        ? 'Fix the highlighted fields to publish.'
        : result.unplacedMessages.join(' ');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _showSuccessDialog() async {
    // What the server stored, so the preview matches the live listing. The
    // form's own copy stands in only if the save returned none.
    final listing =
        _savedListing ?? _buildPreviewProperty().copyWith(id: _draftId);

    final choice = await ListingCompletionSheet.show(
      context,
      property: listing,
      isEditing: _isEditing,
    );
    if (!mounted) return;
    if (choice == ListingCompletionChoice.preview) {
      // Replacing the wizard, rather than pushing over it and then popping,
      // leaves the preview on screen. The result still tells whoever opened
      // the wizard that the listing was saved.
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => PropertyDetailPage(property: listing)),
        result: true,
      );
    } else {
      Navigator.pop(context, true);
    }
  }

  void _nextStep() {
    if (_busy) return;
    final lastFieldStep = _stepLabels.length - 2;
    if (_step <= lastFieldStep && !_validateStep(_step)) return;
    HapticFeedback.lightImpact();
    if (_step < _stepLabels.length - 1) {
      _autosaveDraft();
      setState(() {
        _movingForward = true;
        _step++;
      });
      if (_step == _locationStep) _suggestAreaOnEntry();
    } else {
      _submitProperty();
    }
  }

  void _prevStep() {
    if (_step > 0 && !_busy) {
      HapticFeedback.selectionClick();
      setState(() {
        _movingForward = false;
        _step--;
      });
      if (_step == _locationStep) _suggestAreaOnEntry();
    }
  }

  void _jumpToStep(int step) {
    if (_busy) return;
    setState(() {
      _movingForward = false;
      _step = step;
    });
    if (_step == _locationStep) _suggestAreaOnEntry();
  }

  /// Whether saving progress leaves the listing unpublished. When it does not,
  /// the wording must not call the edits a draft: they are saved onto a
  /// listing that may already be public.
  bool get _savesAsDraft => _progressStatus == 'DRAFT';

  String get _saveLabel => _savesAsDraft ? 'Save Draft' : 'Save';

  String get _savedMessage {
    switch (_progressStatus) {
      case 'DRAFT':
        return 'Draft saved. Resume it anytime from your listings.';
      case 'PUBLISHED':
        return 'Changes saved to your published listing.';
      default:
        return 'Changes saved.';
    }
  }

  Future<void> _saveDraft() async {
    setState(() => _isLoading = true);
    try {
      await _persist(_buildPayload(status: _progressStatus));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_savedMessage)),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Could not save ${_savesAsDraft ? 'draft' : 'changes'}: $e'),
        ),
      );
    }
  }

  // ── Leaving ────────────────────────────────────────────────────────────

  /// Closes the wizard on back, asking first if edits would be lost. Only for
  /// listings that do not autosave; drafts close straight away.
  Future<void> _onBack(bool didPop, Object? result) async {
    if (didPop) return;
    final unsaved =
        _formSnapshot(_buildPayload(status: _progressStatus)) != _savedForm;
    if (unsaved) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('Your edits have not been saved.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }
    if (mounted) Navigator.pop(context);
  }

  // ── Build ──────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: _savesAsDraft,
      onPopInvokedWithResult: _onBack,
      child: _buildScaffold(context),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          _isEditing ? 'Edit Listing' : 'List a Property',
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : _saveDraft,
            child: Text(_saveLabel,
                style: TextStyle(
                    color: _busy ? Colors.white24 : Colors.white60,
                    fontSize: 14)),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Column(
            children: [
              _buildProgressSection(),
              const SizedBox(height: 20),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, animation) {
                    final offsetTween = Tween<Offset>(
                      begin: Offset(_movingForward ? 0.20 : -0.20, 0),
                      end: Offset.zero,
                    );
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: animation.drive(offsetTween
                            .chain(CurveTween(curve: Curves.easeOutCubic))),
                        child: child,
                      ),
                    );
                  },
                  child: SingleChildScrollView(
                    key: ValueKey(_step),
                    child: _buildStepContent(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildNavButtons(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ── Progress bar + step label ─────────────────────────────────────────

  Widget _buildProgressSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(_stepLabels.length, (idx) {
            final active = idx == _step;
            final complete = idx < _step;
            return Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(99),
                  color: complete
                      ? Colors.white
                      : active
                          ? Colors.white
                          : AppColors.surfaceContainerHigh,
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: Colors.white.withValues(alpha: 0.3),
                            blurRadius: 6,
                          )
                        ]
                      : null,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
              'Step ${_step + 1} of ${_stepLabels.length}',
              style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2),
            ),
            const SizedBox(width: 8),
            Container(
              width: 3,
              height: 3,
              decoration: BoxDecoration(
                  color: Colors.grey[700], shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Text(
              _stepLabels[_step],
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5),
            ),
          ],
        ),
      ],
    );
  }

  // ── Navigation buttons ────────────────────────────────────────────────

  Widget _buildNavButtons() {
    final isLastStep = _step == _stepLabels.length - 1;
    final nextLabel = isLastStep
        ? (_isEditing ? 'Save Changes' : 'Publish Listing')
        : 'Continue';

    return Row(
      children: [
        if (_step > 0) ...[
          SizedBox(
            width: 80,
            child: GestureDetector(
              onTap: _busy ? null : _prevStep,
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: AppColors.surfaceContainerHigh, width: 1.2),
                ),
                child: Center(
                  child: Icon(Icons.arrow_back_rounded,
                      color: _busy ? Colors.white24 : Colors.white, size: 20),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: GestureDetector(
            onTap: _busy ? null : _nextStep,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: _busy ? Colors.white54 : Colors.white,
              ),
              child: Center(
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.5, color: Colors.black54),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            nextLabel,
                            style: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              letterSpacing: -0.2,
                            ),
                          ),
                          if (!isLastStep) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.arrow_forward_rounded,
                                color: Colors.black, size: 18),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Step content dispatcher ──────────────────────────────────────────

  Widget _buildStepContent() {
    switch (_step) {
      case 0:
        return _buildPhotosStep();
      case 1:
        return _buildBasicsStep();
      case 2:
        return _buildLocationStep();
      case 3:
        return _buildAmenitiesStep();
      case 4:
        return _buildContactStep();
      default:
        return _buildReviewStep();
    }
  }

  // ── Shared input decoration ──────────────────────────────────────────

  InputDecoration _inputDecoration(
    String label, {
    String? errorText,
    Widget? prefixIcon,
    String? counterText,
  }) {
    return landlordInputDecoration(
      label,
      errorText: errorText,
      prefixIcon: prefixIcon,
      counterText: counterText,
    );
  }
}
