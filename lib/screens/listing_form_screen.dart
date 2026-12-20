import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/listing.dart';
import '../theme.dart';
import '../state/market_state.dart';
import '../widgets/data_status.dart';
import '../widgets/market_ui.dart';

class ListingFormScreen extends StatefulWidget {
  const ListingFormScreen({super.key, this.listing});
  final Listing? listing;

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _photoSectionKey = GlobalKey();
  late final TextEditingController _title;
  late final TextEditingController _price;
  late final TextEditingController _description;
  late final List<String> _photos;
  String? _category;
  String? _condition;
  bool _submitted = false;
  bool _busy = false;
  bool _confirming = false;
  String? _draftId;

  bool get _isEditing => widget.listing != null;

  double? get _enteredPrice =>
      double.tryParse(_price.text.trim().replaceAll(',', '.'));

  @override
  void initState() {
    super.initState();
    final listing = widget.listing;
    _title = TextEditingController(text: listing?.title);
    _price = TextEditingController(text: listing?.price.toString());
    _description = TextEditingController(text: listing?.description);
    _category = listingCategories.contains(listing?.category)
        ? listing?.category
        : null;
    _condition = listingConditions.contains(listing?.condition)
        ? listing?.condition
        : null;
    _photos = List<String>.of(listing?.photos ?? []);
  }

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    if (_busy || _confirming || _photos.length >= 8) return;
    final market = context.read<MarketState>();
    setState(() => _busy = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final url = await market.uploadPhoto(
        await picked.readAsBytes(),
        picked.name,
      );
      if (mounted) setState(() => _photos.add(url));
    } catch (error) {
      if (mounted) {
        marketFeedback(
          context,
          error is FormatException
              ? error.message
              : 'Could not upload the photo. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (_busy || _confirming) return;
    final market = context.read<MarketState>();
    if (!_submitted) setState(() => _submitted = true);
    final invalidFields = _formKey.currentState!.validateGranularly();
    final needsPhoto = market.canUploadPhotos && _photos.isEmpty;
    if (invalidFields.isNotEmpty || needsPhoto) {
      final firstProblem = needsPhoto
          ? _photoSectionKey.currentContext
          : invalidFields.first.context;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || firstProblem == null || !firstProblem.mounted) return;
        Scrollable.ensureVisible(
          firstProblem,
          alignment: .1,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      });
      return;
    }

    FocusScope.of(context).unfocus();
    _confirming = true;
    try {
      final confirmed = await confirmAction(
        context,
        title: _isEditing ? 'Save these changes?' : 'Publish this listing?',
        message: _isEditing
            ? 'Save the changes to your listing.'
            : 'Your listing will appear in the active campus feed.',
        confirmLabel: _isEditing ? 'Save' : 'Publish',
      );
      if (!mounted || !confirmed) return;

      setState(() => _busy = true);
      final original = widget.listing;
      final item = Listing(
        id: original?.id ?? (_draftId ??= market.newListingId()),
        title: _title.text.trim(),
        price: _enteredPrice!,
        description: _description.text.trim(),
        category: _category!,
        condition: _condition!,
        seller: original?.seller ?? market.user.name,
        sellerId: original?.sellerId ?? market.user.id,
        isMine: true,
        isSold: original?.isSold ?? false,
        postedAt: original?.postedAt,
        photos: List<String>.of(_photos),
      );
      if (_isEditing) {
        await market.updateListing(item);
      } else {
        await market.createListing(item);
      }
      if (mounted) Navigator.pop(context, true);
    } on TimeoutException {
      if (mounted) {
        marketFeedback(
          context,
          'Save not confirmed. Check My listings before trying again.',
        );
      }
    } catch (_) {
      if (mounted) {
        marketFeedback(
          context,
          'Could not save the listing. Your changes are still here.',
        );
      }
    } finally {
      _confirming = false;
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _photoEditor(bool canUploadPhotos) {
    final canAdd = !_busy && _photos.length < 8;
    return Container(
      key: _photoSectionKey,
      padding: const EdgeInsets.all(AppSpacing.large),
      decoration: BoxDecoration(
        color: AppColors.soft,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(canUploadPhotos ? 'Photos *' : 'Photos', style: AppText.heading),
          const SizedBox(height: 5),
          Text(
            canUploadPhotos
                ? 'Choose up to eight photos from your device.'
                : 'Photo uploads are unavailable in this Firebase project. '
                      'You can save the listing without photos.',
            style: AppText.note,
          ),
          const SizedBox(height: AppSpacing.medium),
          if (_photos.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var index = 0; index < _photos.length; index++)
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.small),
                      child: Column(
                        children: [
                          ListingImage(
                            source: _photos[index],
                            width: 96,
                            height: 78,
                          ),
                          IconButton(
                            tooltip: 'Remove photo ${index + 1}',
                            onPressed: _busy
                                ? null
                                : () => setState(() => _photos.removeAt(index)),
                            icon: const Icon(Icons.delete_outline_rounded),
                            color: AppColors.navy,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (canUploadPhotos)
            OutlinedButton.icon(
              onPressed: canAdd ? _addPhoto : null,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Add photo'),
            ),
          if (canUploadPhotos && _submitted && _photos.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.small),
              child: Semantics(
                liveRegion: true,
                child: const Text(
                  'Add at least one photo.',
                  style: TextStyle(color: AppColors.error),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canUploadPhotos = context.select(
      (MarketState market) => market.canUploadPhotos,
    );
    return MarketPage(
      title: _isEditing ? 'Edit listing' : 'Create listing',
      child: PopScope(
        canPop: !_busy,
        child: Form(
          key: _formKey,
          autovalidateMode: _submitted
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _photoEditor(canUploadPhotos),
                const SizedBox(height: AppSpacing.extraLarge),
                const Text('Listing details', style: AppText.heading),
                const SizedBox(height: AppSpacing.medium),
                TextFormField(
                  controller: _title,
                  enabled: !_busy,
                  maxLength: 150,
                  decoration: const InputDecoration(labelText: 'Title *'),
                  textInputAction: TextInputAction.next,
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? 'Enter a title.' : null,
                ),
                const SizedBox(height: AppSpacing.large),
                TextFormField(
                  controller: _price,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                    labelText: 'Price (TRY) *',
                    errorMaxLines: 2,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    final price = _enteredPrice;
                    if (price == null || !price.isFinite || price <= 0) {
                      return 'Enter a price greater than 0.';
                    }
                    if (!RegExp(
                      r'^\d+([.,]\d{1,2})?$',
                    ).hasMatch(_price.text.trim())) {
                      return 'Use up to two decimal places, e.g. 25.50 or 25,50.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.large),
                TextFormField(
                  controller: _description,
                  enabled: !_busy,
                  maxLength: 2500,
                  decoration: const InputDecoration(labelText: 'Description *'),
                  minLines: 2,
                  maxLines: 4,
                  validator: (value) => (value ?? '').trim().isEmpty
                      ? 'Enter a description.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.large),
                DropdownButtonFormField<String>(
                  initialValue: _category,
                  decoration: const InputDecoration(labelText: 'Category *'),
                  isExpanded: true,
                  items: [
                    for (final category in listingCategories)
                      DropdownMenuItem(value: category, child: Text(category)),
                  ],
                  onChanged: _busy ? null : (value) => _category = value,
                  validator: (value) =>
                      value == null ? 'Choose a category.' : null,
                ),
                const SizedBox(height: AppSpacing.large),
                DropdownButtonFormField<String>(
                  initialValue: _condition,
                  decoration: const InputDecoration(labelText: 'Condition *'),
                  isExpanded: true,
                  items: [
                    for (final condition in listingConditions)
                      DropdownMenuItem(
                        value: condition,
                        child: Text(condition),
                      ),
                  ],
                  onChanged: _busy ? null : (value) => _condition = value,
                  validator: (value) =>
                      value == null ? 'Choose a condition.' : null,
                ),
                const SizedBox(height: AppSpacing.extraLarge),
                if (_busy) const LinearProgressIndicator(),
                ElevatedButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_isEditing ? 'Save changes' : 'Publish listing'),
                ),
                const SizedBox(height: AppSpacing.small),
                OutlinedButton(
                  onPressed: _busy ? null : () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
