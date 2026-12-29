import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/config/app_config.dart';
import 'package:naurangia_bazaar/core/l10n/app_localizations.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/utils/formatters.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/core/widgets/bazaar_image.dart';
import 'package:naurangia_bazaar/features/seller/seller_providers.dart';

class SellerAiAssistantScreen extends ConsumerStatefulWidget {
  const SellerAiAssistantScreen({
    super.key,
    this.embedded = false,
    this.overrideSellerUid,
    this.overrideShopId,
  });

  final bool embedded;
  final String? overrideSellerUid;
  final String? overrideShopId;

  @override
  ConsumerState<SellerAiAssistantScreen> createState() =>
      _SellerAiAssistantScreenState();
}

class _SellerAiAssistantScreenState
    extends ConsumerState<SellerAiAssistantScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String? _selectedJobId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentUserProfileProvider).value;
    final sellerUid = widget.overrideSellerUid ?? profile?.uid ?? '';
    final shopId = widget.overrideShopId ?? profile?.shopId ?? '';
    final strings = ref.watch(appStringsProvider);
    final controls =
        ref.watch(uiControlsProvider).value ?? UiControlsConfig.defaults();

    AppBar buildAssistantAppBar() => AppBar(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          iconTheme: const IconThemeData(color: Colors.white),
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
          title: Text(
            strings.isHindi
                ? 'नौरंगिया AI उत्पाद सहायक'
                : 'Naurangia AI Product Assistant',
          ),
        );

    if (sellerUid.isEmpty || shopId.isEmpty) {
      return Scaffold(
        appBar: buildAssistantAppBar(),
        body: const AppEmptyState(
          icon: Icons.verified_user_outlined,
          title: 'Verified seller shop required',
        ),
      );
    }

    if (!controls.isFeatureEnabled('seller.ai_assist', shopId: shopId)) {
      final disabledView = AppEmptyState(
        icon: Icons.auto_awesome_outlined,
        title: strings.isHindi
            ? 'AI उत्पाद सहायक अभी बंद है'
            : 'AI Product Assistant Disabled',
        subtitle: controls.noticeFor(
          'seller.ai_assist',
          fallback:
              'Super Admin has temporarily disabled AI Assist for sellers.',
        ),
      );
      if (widget.embedded) return disabledView;
      return Scaffold(
        appBar: buildAssistantAppBar(),
        body: disabledView,
      );
    }

    final quota = ref.watch(sellerAiQuotaProvider(shopId)).value;
    final config = ref.watch(sellerAiConfigProvider).value ??
        const AiRuntimeConfigModel();

    final content = Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          decoration: const BoxDecoration(
            color: AppColors.primarySoft,
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.primary,
                    child: Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.isHindi
                              ? 'नौरंगिया AI उत्पाद सहायक'
                              : 'Naurangia AI Product Assistant',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        Text(
                          strings.isHindi
                              ? 'बल्क अपलोड • AI ड्राफ़्ट • एडमिन अनुमोदन के बाद लाइव'
                              : 'Bulk Upload • AI Extraction • Admin Review before Live',
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  strings.isHindi
                      ? 'आज का कोटा: ${quota?.jobsToday ?? 0}/${config.maxSellerDailyJobs} जॉब • ${quota?.aiItemsToday ?? 0}/${config.maxSellerDailyAiItems} उत्पाद'
                      : 'Today Quota: ${quota?.jobsToday ?? 0}/${config.maxSellerDailyJobs} jobs • ${quota?.aiItemsToday ?? 0}/${config.maxSellerDailyAiItems} items',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
        ),
        Material(
          color: AppColors.surface,
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(
                icon: const Icon(Icons.upload_file_rounded, size: 19),
                text: strings.isHindi ? 'बल्क अपलोड' : 'Bulk Upload',
              ),
              Tab(
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 19),
                text: strings.isHindi ? 'AI चैट सहायक' : 'AI Chat',
              ),
              Tab(
                icon: const Icon(Icons.fact_check_outlined, size: 19),
                text: strings.isHindi ? 'ड्राफ़्ट और जॉब्स' : 'Drafts & Jobs',
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _BulkUploadSubtab(
                shopId: shopId,
                onJobCreated: (jobId) {
                  setState(() => _selectedJobId = jobId);
                  _tabController.animateTo(2);
                },
              ),
              _AiChatSubtab(
                shopId: shopId,
                onJobCreated: (jobId) {
                  setState(() => _selectedJobId = jobId);
                  _tabController.animateTo(2);
                },
              ),
              _DraftsAndJobsSubtab(
                sellerUid: sellerUid,
                shopId: shopId,
                selectedJobId: _selectedJobId,
                onSelectJob: (id) => setState(() => _selectedJobId = id),
              ),
            ],
          ),
        ),
      ],
    );

    if (widget.embedded) return content;

    return Scaffold(
      appBar: buildAssistantAppBar(),
      body: content,
    );
  }
}

class _BulkUploadSubtab extends ConsumerStatefulWidget {
  const _BulkUploadSubtab({
    required this.shopId,
    required this.onJobCreated,
  });

  final String shopId;
  final ValueChanged<String> onJobCreated;

  @override
  ConsumerState<_BulkUploadSubtab> createState() => _BulkUploadSubtabState();
}

class _BulkUploadSubtabState extends ConsumerState<_BulkUploadSubtab> {
  final _notesCtrl = TextEditingController();
  final _picker = ImagePicker();
  final List<AiUploadFileInput> _files = <AiUploadFileInput>[];
  bool _enhanceImages = true;
  bool _whiteBackground = true;
  bool _useAiBgRemoval = false;
  bool _submitting = false;
  double _progress = 0;
  String? _errorBanner;

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  String _guessMime(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    return switch (ext) {
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'csv' => 'text/csv',
      'pdf' => 'application/pdf',
      'txt' => 'text/plain',
      'zip' => 'application/zip',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };
  }

  Future<void> _pickDocumentsAndZips() async {
    try {
      final pickedFiles = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'xlsx',
          'csv',
          'pdf',
          'txt',
          'zip',
          'jpg',
          'jpeg',
          'png',
          'webp',
        ],
      );
      if (pickedFiles.isEmpty) return;
      final added = <AiUploadFileInput>[];
      for (final f in pickedFiles) {
        final bytes = await f.readAsBytes();
        if (bytes.isEmpty) continue;
        added.add(
          AiUploadFileInput(
            fileName: f.name,
            mimeType: _guessMime(f.name),
            bytes: bytes,
          ),
        );
      }
      if (added.isNotEmpty) {
        setState(() {
          _errorBanner = null;
          _files.addAll(added);
        });
      }
    } catch (err) {
      setState(() => _errorBanner = 'Could not read picked files: $err');
    }
  }

  Future<void> _pickImages({required ImageSource source}) async {
    try {
      if (source == ImageSource.gallery) {
        final list = await _picker.pickMultiImage(imageQuality: 88);
        if (list.isEmpty) return;
        for (final xf in list) {
          final bytes = await xf.readAsBytes();
          _files.add(
            AiUploadFileInput(
              fileName: xf.name,
              mimeType: _guessMime(xf.name),
              bytes: bytes,
            ),
          );
        }
      } else {
        final shot = await _picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 88,
        );
        if (shot == null) return;
        final bytes = await shot.readAsBytes();
        _files.add(
          AiUploadFileInput(
            fileName: shot.name,
            mimeType: _guessMime(shot.name),
            bytes: bytes,
          ),
        );
      }
      if (mounted) {
        setState(() => _errorBanner = null);
      }
    } catch (err) {
      setState(() => _errorBanner = 'Image picker failed: $err');
    }
  }

  Future<void> _startProcessing() async {
    if (_files.isEmpty) {
      setState(() => _errorBanner = 'Please select at least one file or photo.');
      return;
    }
    setState(() {
      _submitting = true;
      _progress = 0.05;
      _errorBanner = null;
    });
    try {
      final res = await ref
          .read(aiListingRepositoryProvider)
          .createAndProcessImportJob(
            shopId: widget.shopId,
            files: List<AiUploadFileInput>.from(_files),
            sellerNotes: _notesCtrl.text.trim(),
            enhanceImages: _enhanceImages,
            whiteBackground: _whiteBackground,
            useAiBackgroundRemoval: _useAiBgRemoval,
            onProgress: (p) {
              if (mounted) setState(() => _progress = p);
            },
          );
      if (!mounted) return;
      _files.clear();
      _notesCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Extracted ${res.totalItems} draft item(s). Review & confirm below.',
          ),
          backgroundColor: AppColors.secondaryDark,
        ),
      );
      widget.onJobCreated(res.jobId);
    } catch (err) {
      if (!mounted) return;
      setState(() => _errorBanner = err.toString());
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.isHindi
                      ? 'मल्टी-फ़ॉर्मेट उत्पाद अपलोड'
                      : 'Upload Catalog Files or Product Photos',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.isHindi
                      ? 'समर्थित फ़ाइलें: Excel (XLSX), CSV, PDF, TXT, ZIP (इमेज बंडल), JPG, PNG, WEBP।'
                      : 'Supported: Excel (XLSX), CSV, PDF, TXT, ZIP image packs, JPG, JPEG, PNG & WEBP.',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: _submitting ? null : _pickDocumentsAndZips,
                      icon: const Icon(Icons.folder_open_rounded),
                      label: Text(
                        strings.isHindi
                            ? 'फ़ाइल / ZIP चुनें'
                            : 'Select XLSX / CSV / PDF / ZIP',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => _pickImages(source: ImageSource.gallery),
                      icon: const Icon(Icons.collections_outlined),
                      label: Text(
                        strings.isHindi ? 'कई फ़ोटो चुनें' : 'Multiple Photos',
                      ),
                    ),
                    if (!kIsWeb)
                      OutlinedButton.icon(
                        onPressed: _submitting
                            ? null
                            : () => _pickImages(source: ImageSource.camera),
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: Text(
                          strings.isHindi ? 'कैमरा फ़ोटो' : 'Live Camera',
                        ),
                      ),
                  ],
                ),
                if (_files.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text(
                    'Selected Files (${_files.length})',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  for (int i = 0; i < _files.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.canvas,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.insert_drive_file_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${_files[i].fileName} (${(_files[i].bytes.length / 1024).toStringAsFixed(1)} KB)',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: _submitting
                                ? null
                                : () => setState(() => _files.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: strings.isHindi
                        ? 'AI के लिए अतिरिक्त निर्देश (वैकल्पिक)'
                        : 'Extra instructions for AI (optional)',
                    hintText: strings.isHindi
                        ? 'जैसे: सभी दाम किराना थोक दर में हैं'
                        : 'e.g. All items are Fortune & Aashirvaad grocery packs',
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _enhanceImages,
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _enhanceImages = v),
                  title: Text(
                    strings.isHindi
                        ? 'इमेज ऑप्टिमाइज़ और WebP कन्वर्ज़न'
                        : 'Optimize Product Images (Crop & WebP)',
                  ),
                  subtitle: Text(
                    strings.isHindi
                        ? 'मूल फ़ोटो सुरक्षित और अपरिवर्तित रहती है'
                        : 'Original uploaded photo stays immutable.',
                  ),
                ),
                if (_enhanceImages) ...[
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _whiteBackground,
                    onChanged: _submitting
                        ? null
                        : (v) => setState(() => _whiteBackground = v),
                    title: Text(
                      strings.isHindi
                          ? 'सफ़ेद स्टूडियो बैकग्राउंड जोड़ें'
                          : 'Pure White Studio Background',
                    ),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    value: _useAiBgRemoval,
                    onChanged: _submitting
                        ? null
                        : (v) => setState(() => _useAiBgRemoval = v),
                    title: Text(
                      strings.isHindi
                          ? 'AI बैकग्राउंड रिमूवल (Nano Banana)'
                          : 'AI Background Removal (Gemini Nano Banana)',
                    ),
                  ),
                ],
                if (_errorBanner != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.redSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _errorBanner!,
                      style: const TextStyle(
                        color: AppColors.redDark,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
                if (_submitting) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: _progress),
                  const SizedBox(height: 6),
                  Text(
                    strings.isHindi
                        ? 'फ़ाइल सत्यापन और AI निष्कर्षण चल रहा है...'
                        : 'Validating files and extracting products with Gemini AI...',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _submitting ? null : _startProcessing,
                    icon: const Icon(Icons.auto_awesome_rounded),
                    label: Text(
                      _submitting
                          ? (strings.isHindi ? 'प्रोसेस हो रहा है...' : 'Processing...')
                          : (strings.isHindi
                              ? 'AI से उत्पाद ड्राफ़्ट बनाएँ'
                              : 'Extract & Build AI Product Drafts'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChatBubbleMessage {
  const _ChatBubbleMessage({
    required this.isUser,
    required this.text,
    this.jobId,
  });

  final bool isUser;
  final String text;
  final String? jobId;
}

class _AiChatSubtab extends ConsumerStatefulWidget {
  const _AiChatSubtab({
    required this.shopId,
    required this.onJobCreated,
  });

  final String shopId;
  final ValueChanged<String> onJobCreated;

  @override
  ConsumerState<_AiChatSubtab> createState() => _AiChatSubtabState();
}

class _AiChatSubtabState extends ConsumerState<_AiChatSubtab> {
  final _msgCtrl = TextEditingController();
  final _picker = ImagePicker();
  final List<_ChatBubbleMessage> _messages = <_ChatBubbleMessage>[];
  final List<AiUploadFileInput> _attachedImages = <AiUploadFileInput>[];
  bool _sending = false;
  bool _autoCreateDraftJob = true;

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _attachPhotos() async {
    final picked = await _picker.pickMultiImage(imageQuality: 85);
    if (picked.isEmpty) return;
    for (final shot in picked.take(4)) {
      final bytes = await shot.readAsBytes();
      _attachedImages.add(
        AiUploadFileInput(
          fileName: shot.name,
          mimeType: shot.name.toLowerCase().endsWith('.png')
              ? 'image/png'
              : 'image/jpeg',
          bytes: bytes,
        ),
      );
    }
    if (mounted) setState(() {});
  }

  Future<void> _send() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty && _attachedImages.isEmpty) return;
    final imgs = List<AiUploadFileInput>.from(_attachedImages);
    setState(() {
      _sending = true;
      _messages.add(
        _ChatBubbleMessage(
          isUser: true,
          text: text.isNotEmpty
              ? text
              : '[Attached ${imgs.length} product photo(s)]',
        ),
      );
      _msgCtrl.clear();
      _attachedImages.clear();
    });

    try {
      final res = await ref.read(aiListingRepositoryProvider).sendSellerAiChat(
            message: text,
            createDraftJob: _autoCreateDraftJob,
            images: imgs,
          );
      final strings = ref.read(appStringsProvider);
      if (!mounted) return;
      final reply = strings.isHindi && res.replyHi.isNotEmpty
          ? res.replyHi
          : (res.replyEn.isNotEmpty ? res.replyEn : res.replyHi);
      setState(() {
        _messages.add(
          _ChatBubbleMessage(
            isUser: false,
            text: reply,
            jobId: res.createdJobId,
          ),
        );
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _ChatBubbleMessage(isUser: false, text: 'Error: $err'),
        );
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);

    return Column(
      children: [
        SwitchListTile.adaptive(
          dense: true,
          value: _autoCreateDraftJob,
          onChanged: (v) => setState(() => _autoCreateDraftJob = v),
          title: Text(
            strings.isHindi
                ? 'चैट उत्पादों से सीधे ड्राफ़्ट जॉब बनाएँ'
                : 'Auto-create Draft Import Job from chat messages/photos',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _messages.isEmpty
              ? AppEmptyState(
                  icon: Icons.smart_toy_outlined,
                  title: strings.isHindi
                      ? 'अपने सामान की सूची बोलकर या लिखकर दें'
                      : 'Tell AI what products to list',
                  subtitle: strings.isHindi
                      ? 'उदाहरण: "Aashirvaad Atta 5kg ₹245, Amul Gold 1L ₹68" लिखें या फ़ोटो जोड़ें।'
                      : 'Example: "Aashirvaad Atta 5kg 245, Fortune Mustard Oil 1L 155" or attach packaging photos.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: _messages.length,
                  itemBuilder: (context, idx) {
                    final m = _messages[idx];
                    return Align(
                      alignment: m.isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        constraints: const BoxConstraints(maxWidth: 460),
                        decoration: BoxDecoration(
                          color: m.isUser
                              ? AppColors.primary
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: m.isUser
                              ? null
                              : Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.text,
                              style: TextStyle(
                                color: m.isUser
                                    ? Colors.white
                                    : AppColors.textPrimary,
                              ),
                            ),
                            if (m.jobId != null && m.jobId!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              FilledButton.tonalIcon(
                                onPressed: () => widget.onJobCreated(m.jobId!),
                                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                                label: Text(
                                  strings.isHindi
                                      ? 'ड्राफ़्ट खोलें'
                                      : 'Open Drafts',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (_attachedImages.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            color: AppColors.primarySoft,
            child: Text(
              'Attached photos: ${_attachedImages.map((e) => e.fileName).join(", ")}',
              style: const TextStyle(fontSize: 12, color: AppColors.primaryDark),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Attach product photos',
                onPressed: _sending ? null : _attachPhotos,
                icon: const Icon(Icons.add_photo_alternate_outlined),
              ),
              Expanded(
                child: TextField(
                  controller: _msgCtrl,
                  decoration: InputDecoration(
                    hintText: strings.isHindi
                        ? 'उत्पाद का नाम, वजन और कीमत लिखें...'
                        : 'Type items, weights & prices...',
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _sending ? null : _send,
                child: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DraftsAndJobsSubtab extends ConsumerWidget {
  const _DraftsAndJobsSubtab({
    required this.sellerUid,
    required this.shopId,
    required this.selectedJobId,
    required this.onSelectJob,
  });

  final String sellerUid;
  final String shopId;
  final String? selectedJobId;
  final ValueChanged<String?> onSelectJob;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final jobsAsync = ref.watch(sellerImportJobsProvider(shopId));

    return jobsAsync.when(
      loading: () => AppLoadingState(message: strings.loading),
      error: (e, _) => AppErrorState(
        message: 'Failed to load AI import jobs: $e',
        retryLabel: strings.retry,
        onRetry: () => ref.invalidate(sellerImportJobsProvider(shopId)),
      ),
      data: (jobs) {
        if (jobs.isEmpty) {
          return AppEmptyState(
            icon: Icons.inventory_2_outlined,
            title: strings.isHindi
                ? 'अभी कोई AI अपलोड जॉब नहीं है'
                : 'No AI Import Jobs Yet',
            subtitle: strings.isHindi
                ? 'बल्क अपलोड या AI चैट से पहला उत्पाद ड्राफ़्ट बनाएँ।'
                : 'Start in Bulk Upload or AI Chat to generate product drafts.',
          );
        }

        final activeJob = jobs.firstWhere(
          (j) => j.jobId == selectedJobId,
          orElse: () => jobs.first,
        );

        return Column(
          children: [
            SizedBox(
              height: 122,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                scrollDirection: Axis.horizontal,
                itemCount: jobs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final j = jobs[idx];
                  final selected = j.jobId == activeJob.jobId;
                  return SizedBox(
                    width: 240,
                    child: Card(
                      color: selected ? AppColors.primarySoft : AppColors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: selected ? AppColors.primary : AppColors.border,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => onSelectJob(j.jobId),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${j.sourceType.toUpperCase()} • ${j.totalItems} items',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  _StatusPill(
                                    status: j.status,
                                    lang: strings.languageCode,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Published: ${j.publishedCount} • Pending: ${j.confirmedCount} • Missing: ${j.missingInfoCount}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const Spacer(),
                              if (j.canRetry)
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () => ref
                                      .read(aiListingRepositoryProvider)
                                      .retryFailedImportJob(jobId: j.jobId),
                                  icon: const Icon(Icons.refresh_rounded, size: 15),
                                  label: const Text('Retry Job'),
                                )
                              else if (j.errorMessage.isNotEmpty)
                                Text(
                                  j.errorMessage,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.red,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _JobItemsList(
                sellerUid: sellerUid,
                job: activeJob,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _JobItemsList extends ConsumerStatefulWidget {
  const _JobItemsList({
    required this.sellerUid,
    required this.job,
  });

  final String sellerUid;
  final ProductImportJob job;

  @override
  ConsumerState<_JobItemsList> createState() => _JobItemsListState();
}

class _JobItemsListState extends ConsumerState<_JobItemsList> {
  bool _submittingReview = false;

  Future<void> _submitAllConfirmed(List<ProductImportItem> items) async {
    final eligible = items
        .where(
          (it) =>
              it.status == ImportJobStatus.sellerConfirmed ||
              it.status == ImportJobStatus.draft ||
              it.status == ImportJobStatus.needsCorrection,
        )
        .map((it) => it.itemId)
        .toList();
    if (eligible.isEmpty) return;

    setState(() => _submittingReview = true);
    try {
      final res = await ref.read(aiListingRepositoryProvider).submitJobForReview(
            jobId: widget.job.jobId,
            itemIds: eligible,
          );
      if (!mounted) return;
      final extra = res.rejectedSummaries.isNotEmpty
          ? ' (${res.rejectedSummaries.length} item(s) need price/fields fixed)'
          : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Submitted ${res.submittedCount} confirmed product(s) to Admin Review$extra.',
          ),
          backgroundColor: res.submittedCount > 0
              ? AppColors.secondaryDark
              : AppColors.orangeDark,
        ),
      );
    } catch (err) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Submission failed: $err'),
          backgroundColor: AppColors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _submittingReview = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final itemsAsync = ref.watch(sellerImportJobItemsProvider(widget.job.jobId));
    final categories =
        ref.watch(activeCategoriesProvider).value ?? const <MarketCategory>[];

    return itemsAsync.when(
      loading: () => AppLoadingState(message: strings.loading),
      error: (e, _) => AppErrorState(
        message: 'Could not load items: $e',
        retryLabel: strings.retry,
        onRetry: () =>
            ref.invalidate(sellerImportJobItemsProvider(widget.job.jobId)),
      ),
      data: (items) {
        if (items.isEmpty) {
          return AppEmptyState(
            icon: Icons.hourglass_top_rounded,
            title: widget.job.status == ImportJobStatus.failed
                ? 'Import job failed — tap Retry'
                : 'No extracted items in this job yet',
            subtitle: widget.job.errorMessage,
          );
        }

        final hasSubmittable = items.any((it) => it.canSellerEdit);

        return Column(
          children: [
            if (hasSubmittable)
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: AppColors.secondarySoft,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      strings.isHindi
                          ? 'सभी ड्राफ़्ट जांचें और एडमिन अनुमोदन के लिए भेजें'
                          : 'Review drafts & submit to Admin for approval & publishing',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                        color: AppColors.secondaryDark,
                      ),
                    ),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.secondaryDark,
                      ),
                      onPressed: _submittingReview
                          ? null
                          : () => _submitAllConfirmed(items),
                      icon: const Icon(Icons.send_and_archive_rounded, size: 17),
                      label: Text(
                        _submittingReview
                            ? 'Submitting...'
                            : (strings.isHindi
                                ? 'पुष्टि करें और एडमिन को भेजें'
                                : 'Confirm & Submit for Admin Review'),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final item = items[idx];
                  return _SellerDraftItemCard(
                    sellerUid: widget.sellerUid,
                    item: item,
                    categories: categories,
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SellerDraftItemCard extends ConsumerWidget {
  const _SellerDraftItemCard({
    required this.sellerUid,
    required this.item,
    required this.categories,
  });

  final String sellerUid;
  final ProductImportItem item;
  final List<MarketCategory> categories;

  Future<void> _openEditDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _EditDraftItemDialog(
        sellerUid: sellerUid,
        item: item,
        categories: categories,
      ),
    );
  }

  Future<void> _safeUpdateItem(
    BuildContext context,
    WidgetRef ref,
    ProductImportItem next,
  ) async {
    final missingRequired = next.name.trim().isEmpty ||
        next.brand.trim().isEmpty ||
        next.categoryId.trim().isEmpty ||
        next.price <= 0 ||
        next.quantity <= 0;
    if (missingRequired) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please fill Brand, Product Name, Category, Price (> 0), and Quantity (> 0) first.',
          ),
        ),
      );
      await _openEditDialog(context, ref);
      return;
    }
    try {
      await ref.read(aiListingRepositoryProvider).updateDraftItem(
            sellerUid: sellerUid,
            previous: item,
            item: next,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update item: $e')),
        );
      }
    }
  }

  Future<void> _safeEnhanceImage(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(aiListingRepositoryProvider).enhanceImportItemImage(
            jobId: item.jobId,
            itemId: item.itemId,
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image enhanced to clean white studio WebP.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Image enhancement failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final origUrl =
        item.originalImageUrls.isNotEmpty ? item.originalImageUrls.first : '';
    final enhUrl = item.enhancedImageUrl;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BazaarImage(
                  imageUrl: item.displayImageUrl,
                  width: 66,
                  height: 66,
                  borderRadius: 12,
                  fallbackIcon: Icons.shopping_bag_outlined,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item.brand} ${item.name}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      if (item.nameHi.isNotEmpty)
                        Text(
                          item.nameHi,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        '${AppFormatters.formatPrice(item.price)} • ${item.quantity} ${item.unit} • ${item.suggestedCategoryName.isNotEmpty ? item.suggestedCategoryName : item.categoryId}',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                _StatusPill(status: item.status, lang: strings.languageCode),
              ],
            ),
            if (origUrl.isNotEmpty && enhUrl.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text(
                    'Image Version:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Original', style: TextStyle(fontSize: 11)),
                    selected: item.selectedImageMode == 'original',
                    onSelected: item.canSellerEdit
                        ? (_) => _safeUpdateItem(
                              context,
                              ref,
                              item.copyWith(selectedImageMode: 'original'),
                            )
                        : null,
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label:
                        const Text('Enhanced WebP', style: TextStyle(fontSize: 11)),
                    selected: item.selectedImageMode != 'original',
                    onSelected: item.canSellerEdit
                        ? (_) => _safeUpdateItem(
                              context,
                              ref,
                              item.copyWith(selectedImageMode: 'enhanced'),
                            )
                        : null,
                  ),
                ],
              ),
            ],
            if (item.missingFields.isNotEmpty || item.validationErrors.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final mf in item.missingFields)
                    Chip(
                      backgroundColor: AppColors.orangeSoft,
                      label: Text(
                        'Missing: $mf',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.orangeDark,
                        ),
                      ),
                    ),
                  for (final err in item.validationErrors)
                    Chip(
                      backgroundColor: AppColors.redSoft,
                      label: Text(
                        err,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.redDark,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (item.duplicateCandidates.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.orangeSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Duplicate Alert: Similar to "${item.duplicateCandidates.first.brand} ${item.duplicateCandidates.first.shopProductName}" (₹${item.duplicateCandidates.first.price.toStringAsFixed(0)})',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.orangeDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            if (item.adminNote.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Admin Note: ${item.adminNote}',
                style: const TextStyle(
                  color: AppColors.redDark,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (item.canSellerEdit) ...[
                  OutlinedButton.icon(
                    onPressed: () => _openEditDialog(context, ref),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: Text(
                      strings.isHindi ? 'संपादित करें' : 'Edit Fields',
                    ),
                  ),
                  if (item.originalImagePaths.isNotEmpty && enhUrl.isEmpty)
                    OutlinedButton.icon(
                      onPressed: () => _safeEnhanceImage(context, ref),
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                      label: const Text('Enhance Image'),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: () => _safeUpdateItem(
                      context,
                      ref,
                      item.copyWith(
                        sellerConfirmed: !item.sellerConfirmed,
                        status: !item.sellerConfirmed
                            ? ImportJobStatus.sellerConfirmed
                            : ImportJobStatus.draft,
                      ),
                    ),
                    icon: Icon(
                      item.sellerConfirmed
                          ? Icons.check_circle_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 16,
                    ),
                    label: Text(
                      item.sellerConfirmed
                          ? (strings.isHindi ? 'पुष्ट हो गया' : 'Confirmed')
                          : (strings.isHindi ? 'पुष्टि करें' : 'Mark Confirmed'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EditDraftItemDialog extends ConsumerStatefulWidget {
  const _EditDraftItemDialog({
    required this.sellerUid,
    required this.item,
    required this.categories,
  });

  final String sellerUid;
  final ProductImportItem item;
  final List<MarketCategory> categories;

  @override
  ConsumerState<_EditDraftItemDialog> createState() =>
      _EditDraftItemDialogState();
}

class _EditDraftItemDialogState extends ConsumerState<_EditDraftItemDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _nameHiCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _mrpCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _stockCtrl;
  late final TextEditingController _descCtrl;
  late String _categoryId;
  late String _unit;
  late StockStatus _stockStatus;
  late bool _confirmed;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _nameCtrl = TextEditingController(text: it.name);
    _nameHiCtrl = TextEditingController(text: it.nameHi);
    _brandCtrl = TextEditingController(text: it.brand);
    _priceCtrl = TextEditingController(
      text: it.price > 0 ? it.price.toString() : '',
    );
    _mrpCtrl = TextEditingController(
      text: it.mrp != null ? it.mrp.toString() : '',
    );
    _qtyCtrl = TextEditingController(text: it.quantity.toString());
    _stockCtrl = TextEditingController(text: it.availableStockCount.toString());
    _descCtrl = TextEditingController(text: it.description);
    _categoryId = widget.categories.any((c) => c.categoryId == it.categoryId)
        ? it.categoryId
        : (widget.categories.isNotEmpty
            ? widget.categories.first.categoryId
            : it.categoryId);
    _unit = AppConfig.supportedUnits.contains(it.unit)
        ? it.unit
        : AppConfig.supportedUnits.first;
    _stockStatus = it.stockStatus;
    _confirmed = it.sellerConfirmed;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _nameHiCtrl.dispose();
    _brandCtrl.dispose();
    _priceCtrl.dispose();
    _mrpCtrl.dispose();
    _qtyCtrl.dispose();
    _stockCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final price = double.tryParse(_priceCtrl.text.trim()) ?? 0;
      final mrpRaw = double.tryParse(_mrpCtrl.text.trim());
      final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 1;
      final stockCount = int.tryParse(_stockCtrl.text.trim()) ?? 10;

      final updated = widget.item.copyWith(
        name: _nameCtrl.text.trim(),
        nameHi: _nameHiCtrl.text.trim(),
        brand: _brandCtrl.text.trim(),
        categoryId: _categoryId,
        price: price,
        mrp: (mrpRaw != null && mrpRaw >= price) ? mrpRaw : null,
        clearMrp: mrpRaw == null,
        quantity: qty,
        unit: _unit,
        availableStockCount: stockCount,
        stockStatus: _stockStatus,
        description: _descCtrl.text.trim(),
        sellerConfirmed: _confirmed,
        status: _confirmed
            ? ImportJobStatus.sellerConfirmed
            : ImportJobStatus.draft,
      );

      await ref.read(aiListingRepositoryProvider).updateDraftItem(
            sellerUid: widget.sellerUid,
            item: updated,
            previous: widget.item,
          );
      if (mounted) Navigator.of(context).pop();
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save edit: $err')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit AI Draft Product'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Product Name *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _nameHiCtrl,
                  decoration: const InputDecoration(labelText: 'Hindi Name'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _brandCtrl,
                  decoration: const InputDecoration(labelText: 'Brand *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                if (widget.categories.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _categoryId,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      for (final c in widget.categories)
                        DropdownMenuItem(
                          value: c.categoryId,
                          child: Text(c.nameEn),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _categoryId = v);
                    },
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _priceCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Price (₹) *'),
                        validator: (v) {
                          final d = double.tryParse((v ?? '').trim());
                          if (d == null || d <= 0) return 'Price > 0';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _mrpCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'MRP (₹)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Quantity *'),
                        validator: (v) {
                          final d = double.tryParse((v ?? '').trim());
                          if (d == null || d <= 0) return 'Qty > 0';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _unit,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: [
                          for (final u in AppConfig.supportedUnits)
                            DropdownMenuItem(value: u, child: Text(u)),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _unit = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _stockCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Available Stock'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _confirmed,
                  onChanged: (v) => setState(() => _confirmed = v ?? false),
                  title: const Text('Confirm product details are accurate'),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving...' : 'Save Draft'),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.lang});

  final ImportJobStatus status;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      ImportJobStatus.published => (AppColors.secondarySoft, AppColors.inStock),
      ImportJobStatus.approved => (AppColors.secondarySoft, AppColors.secondaryDark),
      ImportJobStatus.pendingAdminReview =>
        (AppColors.orangeSoft, AppColors.orangeDark),
      ImportJobStatus.sellerConfirmed => (AppColors.blueSoft, AppColors.blueDark),
      ImportJobStatus.needsCorrection => (AppColors.blueSoft, AppColors.blue),
      ImportJobStatus.rejected || ImportJobStatus.failed =>
        (AppColors.redSoft, AppColors.redDark),
      _ => (AppColors.surfaceMuted, AppColors.primary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.localizedLabel(lang),
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
