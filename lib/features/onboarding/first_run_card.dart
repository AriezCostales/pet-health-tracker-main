/// First-run onboarding: name the owner and add the first pet.
///
/// Used by the full-screen Welcome route and the empty Home state.
library;

import 'package:flutter/material.dart';

import '../../ui/layout/adaptive_layout.dart';

import '../../app/app_services.dart';
import '../../domain/models/pet.dart';
import '../../domain/rules/pet_validation.dart';
import '../../domain/species.dart';
import '../../ui/kit/app_card.dart';
import '../../ui/kit/primary_button.dart';
import '../../ui/theme/app_theme.dart';
import '../pets/forms/form_fields.dart';

class FirstRunCard extends StatefulWidget {
  const FirstRunCard({super.key, required this.services, required this.onDone});

  final AppServices services;
  final VoidCallback onDone;

  @override
  State<FirstRunCard> createState() => _FirstRunCardState();
}

class _FirstRunCardState extends State<FirstRunCard> {
  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _owner = TextEditingController();
  final TextEditingController _pet = TextEditingController();
  String _species = 'Dog';
  final TextEditingController _weight = TextEditingController();
  DateTime? _birthday;
  String? _birthdayError;
  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);
  static final RegExp _ownerName = RegExp(
    r"^[\p{L}\p{M}\p{Zs}.'’\-]+$",
    unicode: true,
  );
  static final RegExp _petName = RegExp(
    r"^[\p{L}\p{M}\p{N}\p{Zs}.'’\-]+$",
    unicode: true,
  );
  static final RegExp _weightPattern = RegExp(
    r'^(?:[0-9]+(?:[.,][0-9]+)?|[.,][0-9]+)$',
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _owner.dispose();
    _pet.dispose();
    _weight.dispose();
    super.dispose();
  }

  String? _validateName(String? value, {required bool pet}) {
    final String name = value?.trim() ?? '';
    final int limit = pet ? 40 : 60;
    if (name.isEmpty) {
      return pet ? 'Enter your pet’s name.' : 'Enter your name.';
    }
    if (name.length > limit) {
      return 'Use $limit characters or fewer.';
    }
    final RegExp allowed = pet ? _petName : _ownerName;
    if (!_letter.hasMatch(name) || !allowed.hasMatch(name)) {
      return pet
          ? 'Enter a name with letters, like K-9.'
          : 'Enter a name with letters, like Ana María.';
    }
    return null;
  }

  double? _parseWeight(String? value) {
    final String weight = value?.trim() ?? '';
    if (!_weightPattern.hasMatch(weight)) {
      return null;
    }
    return double.tryParse(weight.replaceAll(',', '.'));
  }

  Future<void> _create() async {
    if (_saving) {
      return;
    }
    final bool fieldsValid = _form.currentState!.validate();
    final DateTime? birthday = _birthday;
    if (birthday == null) {
      setState(() => _birthdayError = 'Choose a date of birth.');
      return;
    }
    if (!fieldsValid) {
      return;
    }
    final PetDraft draft = PetDraft(
      name: _pet.text.trim(),
      species: _species,
      sex: PetSex.unknown,
      dateOfBirth: birthday,
      weightKg: _parseWeight(_weight.text)!,
    );
    final PetValidationResult petValidation = validatePetDraft(
      draft,
      today: widget.services.today(),
    );
    if (!petValidation.isValid) {
      setState(() {
        _birthdayError = petValidation[PetField.dateOfBirth];
        _error = _birthdayError == null
            ? petValidation.errors.values.first
            : null;
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.services.createHousehold(_owner.text.trim(), draft);
      if (mounted) {
        widget.onDone();
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _error = 'Could not save that. Please try again.';
      });
    }
  }

  Future<void> _useSampleHousehold() async {
    if (_saving) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.services.setSampleDataEnabled(true);
      if (mounted) {
        widget.onDone();
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _error = 'Could not load the sample household. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool split =
            AppLayout.usesDesktopLayout(context) && constraints.maxWidth >= 900;
        final Widget form = _buildForm(context, split);
        return AppCard(
          padding: split
              ? EdgeInsets.zero
              : const EdgeInsets.all(AppSpacing.lg),
          key: const ValueKey<String>('first-run-card'),
          child: split
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  child: Stack(
                    children: [
                      Positioned(
                        top: 0,
                        bottom: 0,
                        left: 0,
                        width: constraints.maxWidth / 2,
                        child: const ColoredBox(color: AppColors.paper),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.xxl),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _brand(),
                                  const SizedBox(height: AppSpacing.xxl),
                                  Text(
                                    'A calmer way to track every pet’s health.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineLarge,
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                  const Text(
                                    'Keep vaccinations, vet visits, clinical notes and daily care in one household notebook.',
                                  ),
                                  const SizedBox(height: AppSpacing.xl),
                                  for (final item in [
                                    'See which vaccinations need attention',
                                    'Track appointments in your local time',
                                    'Keep your household data on this device',
                                  ])
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: AppSpacing.md,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.check,
                                            color: AppColors.accent,
                                            size: 18,
                                          ),
                                          const SizedBox(width: AppSpacing.sm),
                                          Expanded(child: Text(item)),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.xxl),
                              child: form,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              : form,
        );
      },
    );
  }

  Widget _buildForm(BuildContext context, bool split) {
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!split) ...[_brand(), const SizedBox(height: AppSpacing.xl)],
          Text(
            split ? 'Let’s set up your household' : 'Welcome',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Your household\'s notebook. Start with your name and one pet — '
            'everything else can wait.',
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: AppSpacing.lg),
          TextFormField(
            key: const ValueKey<String>('first-run-owner'),
            controller: _owner,
            enabled: !_saving,
            maxLength: 60,
            textInputAction: TextInputAction.next,
            validator: (String? value) => _validateName(value, pet: false),
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Your name',
              counterText: '',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            key: const ValueKey<String>('first-run-pet'),
            controller: _pet,
            enabled: !_saving,
            maxLength: 40,
            textInputAction: TextInputAction.next,
            validator: (String? value) => _validateName(value, pet: true),
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Pet\'s name',
              counterText: '',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final double available = constraints.maxWidth - AppSpacing.md;
              final double weightWidth = (available * 0.30)
                  .clamp(110.0, 180.0)
                  .clamp(0.0, available * 0.45);
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: const ValueKey<String>('first-run-species'),
                      isExpanded: true,
                      initialValue: _species,
                      decoration: const InputDecoration(labelText: 'Species'),
                      items: <DropdownMenuItem<String>>[
                        for (final String species in kCommonSpecies)
                          DropdownMenuItem<String>(
                            value: species,
                            child: Text(species),
                          ),
                      ],
                      onChanged: _saving
                          ? null
                          : (String? value) {
                              if (value != null) {
                                setState(() => _species = value);
                              }
                            },
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  SizedBox(
                    width: weightWidth,
                    child: TextFormField(
                      key: const ValueKey<String>('first-run-weight'),
                      controller: _weight,
                      enabled: !_saving,
                      maxLength: 10,
                      validator: (String? value) {
                        final double? weight = _parseWeight(value);
                        if (weight == null ||
                            !weight.isFinite ||
                            weight <= 0 ||
                            weight > 300) {
                          return 'Use 0–300 kg, above zero.';
                        }
                        return null;
                      },
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Weight (kg)',
                        counterText: '',
                        errorMaxLines: 3,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
          IgnorePointer(
            ignoring: _saving,
            child: FormDateField(
              key: const ValueKey<String>('first-run-birthday'),
              label: 'Date of birth · approximate is fine',
              value: _birthday,
              firstDate: DateTime(widget.services.today().year - 40),
              initialDate: widget.services.today(),
              lastDate: widget.services.today(),
              errorText: _birthdayError,
              onChanged: (DateTime picked) {
                if (!_saving && mounted) {
                  setState(() {
                    _birthday = picked;
                    _birthdayError = null;
                  });
                }
              },
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _error!,
              style: AppTextStyles.caption.copyWith(color: AppColors.overdue),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            key: const ValueKey<String>('first-run-create'),
            label: _saving ? 'Setting up…' : 'Create my household',
            onPressed: _saving ? null : _create,
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton(
            key: const ValueKey<String>('first-run-sample'),
            onPressed: _saving ? null : _useSampleHousehold,
            child: const Text('Or start with the sample household'),
          ),
        ],
      ),
    );
  }

  Widget _brand() => Row(
    children: <Widget>[
      ClipRRect(
        borderRadius: AppRadii.controlRadius,
        child: Image.asset(
          'assets/brand/petlog_logo.png',
          width: 56,
          height: 56,
          excludeFromSemantics: true,
        ),
      ),
      const SizedBox(width: AppSpacing.md),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('PetLog', style: AppTextStyles.display),
            const Text('Keeping care on record.', style: AppTextStyles.caption),
          ],
        ),
      ),
    ],
  );
}
