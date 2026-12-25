import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/features/admin/admin_shell_screen.dart';
import 'package:naurangia_bazaar/features/seller/ai/seller_ai_assistant_screen.dart';

import 'helpers/fake_repositories.dart';

void main() {
  testWidgets(
      'SellerAiAssistantScreen handles AI Chat, Draft review, Missing/Duplicate alerts, Edit & Submit for Admin Review',
      (tester) async {
    tester.view.physicalSize = const Size(430, 920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const sellerUser = AppUser(
      uid: 'seller-1',
      email: 'seller1@naurangiabazaar.in',
      displayName: 'Ramesh',
      phone: '9876543210',
      role: UserRole.seller,
      shopId: 'shop-1',
      isActive: true,
      verificationStatus: VerificationStatus.approved,
    );

    final initialJob = ProductImportJob(
      jobId: 'job-1',
      sellerUid: 'seller-1',
      shopId: 'shop-1',
      status: ImportJobStatus.draft,
      sourceType: 'xlsx',
      files: const [],
      totalItems: 1,
      draftCount: 1,
      confirmedCount: 0,
      approvedCount: 0,
      publishedCount: 0,
      rejectedCount: 0,
      needsCorrectionCount: 0,
      missingInfoCount: 1,
      duplicateAlertCount: 1,
      retryCount: 0,
      maxRetries: 3,
      errorMessage: '',
      aiModelUsed: 'gemini-helium',
      estimatedTokens: 450,
      estimatedCostUsd: 0.001,
      sellerNotes: '',
      adminReviewNote: '',
      createdAt: DateTime.now(),
    );

    final initialItem = ProductImportItem(
      itemId: 'item-1',
      jobId: 'job-1',
      sellerUid: 'seller-1',
      shopId: 'shop-1',
      status: ImportJobStatus.draft,
      name: 'Sharbati Atta',
      nameHi: 'शरबती आटा',
      brand: 'Aashirvaad',
      categoryId: 'cat-1',
      suggestedCategoryName: 'Grocery',
      categoryConfidence: 0.91,
      price: 245,
      mrp: 280,
      discountPercent: 13,
      quantity: 5,
      unit: 'kg',
      availableStockCount: 15,
      stockStatus: StockStatus.inStock,
      description: '5kg atta pack',
      comparisonKey: 'aashirvaad_sharbati-atta_5_kg',
      originalImagePaths: const ['shops/shop-1/imports/job-1/orig/a.jpg'],
      originalImageUrls: const [],
      enhancedImagePath: '',
      enhancedImageUrl: '',
      selectedImageMode: 'original',
      imageEnhancementStatus: 'none',
      imageMatchConfidence: 0.9,
      imageWidth: 800,
      imageHeight: 800,
      imageSizeBytes: 24000,
      missingFields: const ['image'],
      validationErrors: const [],
      duplicateCandidates: const [
        DuplicateCandidateAlert(
          productId: 'p-existing',
          shopProductName: 'Sharbati Atta',
          brand: 'Aashirvaad',
          price: 240,
          similarityScore: 1.0,
          matchReason: 'Exact match',
        ),
      ],
      sellerConfirmed: false,
      adminApproved: false,
      adminNote: '',
      publishedProductId: '',
      createdAt: DateTime.now(),
    );

    final fakeAi = FakeAiListingRepository(
      initialJobs: [initialJob],
      initialItemsByJob: {
        'job-1': [initialItem],
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(initialProfile: sellerUser),
          ),
          categoryRepositoryProvider.overrideWithValue(
            FakeCategoryRepository(const [
              MarketCategory(
                categoryId: 'cat-1',
                nameEn: 'Grocery',
                nameHi: 'किराना',
                iconKey: 'grocery',
                sortOrder: 1,
                isActive: true,
              ),
            ]),
          ),
          aiListingRepositoryProvider.overrideWithValue(fakeAi),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(sellerUser)),
        ],
        child: const MaterialApp(home: SellerAiAssistantScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Naurangia AI Product Assistant'), findsWidgets);
    expect(find.textContaining('Today Quota:'), findsOneWidget);

    // Switch to AI Chat tab & send message
    await tester.tap(find.text('AI Chat'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      'Amul Gold 1L 68 rupees',
    );
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(find.textContaining('Prepared draft for'), findsOneWidget);

    // Switch to Drafts & Jobs tab
    await tester.tap(find.text('Drafts & Jobs'));
    await tester.pumpAndSettle();
    expect(find.text('Aashirvaad Sharbati Atta'), findsOneWidget);
    expect(find.text('Missing: image'), findsOneWidget);
    expect(find.textContaining('Duplicate Alert:'), findsOneWidget);

    // Confirm and submit for Admin Review
    await tester.tap(find.text('Confirm & Submit for Admin Review'));
    await tester.pumpAndSettle();

    final queueAfter = await fakeAi.watchAdminReviewQueue().first;
    expect(queueAfter.length, 1);
    expect(queueAfter.first.status, ImportJobStatus.pendingAdminReview);
  });

  testWidgets(
      'AdminShellScreen AI Product Review tab displays Pending Queue, Bulk Approve & Publish, Stats, and AI Logs',
      (tester) async {
    tester.view.physicalSize = const Size(1366, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const superAdmin = AppUser(
      uid: 'admin-1',
      email: 'viveksingh02026@gmail.com',
      displayName: 'Super Admin',
      phone: '9876543200',
      role: UserRole.superAdmin,
      shopId: null,
      isActive: true,
      verificationStatus: VerificationStatus.approved,
    );

    final pendingItem = ProductImportItem(
      itemId: 'item-p1',
      jobId: 'job-p1',
      sellerUid: 'seller-1',
      shopId: 'shop-1',
      status: ImportJobStatus.pendingAdminReview,
      name: 'Tata Salt',
      nameHi: 'टाटा नमक',
      brand: 'Tata',
      categoryId: 'cat-1',
      suggestedCategoryName: 'Grocery',
      categoryConfidence: 0.96,
      price: 28,
      mrp: 30,
      discountPercent: 7,
      quantity: 1,
      unit: 'kg',
      availableStockCount: 50,
      stockStatus: StockStatus.inStock,
      description: 'Iodized Salt 1kg',
      comparisonKey: 'tata_tata-salt_1_kg',
      originalImagePaths: const [],
      originalImageUrls: const [],
      enhancedImagePath: '',
      enhancedImageUrl: '',
      selectedImageMode: 'original',
      imageEnhancementStatus: 'none',
      imageMatchConfidence: 0,
      imageWidth: 0,
      imageHeight: 0,
      imageSizeBytes: 0,
      missingFields: const ['image'],
      validationErrors: const [],
      duplicateCandidates: const [],
      sellerConfirmed: true,
      adminApproved: false,
      adminNote: '',
      publishedProductId: '',
    );

    final fakeAi = FakeAiListingRepository(
      initialJobs: [
        ProductImportJob(
          jobId: 'job-p1',
          sellerUid: 'seller-1',
          shopId: 'shop-1',
          status: ImportJobStatus.pendingAdminReview,
          sourceType: 'csv',
          files: const [],
          totalItems: 1,
          draftCount: 0,
          confirmedCount: 0,
          approvedCount: 0,
          publishedCount: 0,
          rejectedCount: 0,
          needsCorrectionCount: 0,
          missingInfoCount: 1,
          duplicateAlertCount: 0,
          retryCount: 0,
          maxRetries: 3,
          errorMessage: '',
          aiModelUsed: 'gemini-helium',
          estimatedTokens: 310,
          estimatedCostUsd: 0.001,
          sellerNotes: '',
          adminReviewNote: '',
        ),
      ],
      initialItemsByJob: {
        'job-p1': [pendingItem],
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(
              initialProfile: superAdmin,
              initialUsers: const [superAdmin],
            ),
          ),
          shopRepositoryProvider.overrideWithValue(
            FakeShopRepository(const [
              Shop(
                shopId: 'shop-1',
                name: 'Verma Kirana',
                ownerName: 'Rajesh',
                phone: '9876543210',
                whatsapp: '9876543210',
                address: 'Naurangia',
                isOpen: true,
                isApproved: true,
                isActive: true,
                verificationStatus: VerificationStatus.approved,
              ),
            ]),
          ),
          categoryRepositoryProvider.overrideWithValue(
            FakeCategoryRepository(const []),
          ),
          productRepositoryProvider.overrideWithValue(
            FakeProductRepository(const []),
          ),
          settingsRepositoryProvider.overrideWithValue(FakeSettingsRepository()),
          auditLogRepositoryProvider.overrideWithValue(FakeAuditLogRepository()),
          areaRepositoryProvider.overrideWithValue(FakeAreaRepository()),
          bannerRepositoryProvider.overrideWithValue(FakeBannerRepository()),
          orderRepositoryProvider.overrideWithValue(FakeOrderRepository()),
          reviewRepositoryProvider.overrideWithValue(FakeReviewRepository()),
          notificationRepositoryProvider
              .overrideWithValue(FakeNotificationRepository()),
          supportTicketRepositoryProvider
              .overrideWithValue(FakeSupportTicketRepository()),
          aiListingRepositoryProvider.overrideWithValue(fakeAi),
          firebaseAuthStateProvider
              .overrideWith((ref) => Stream<User?>.value(null)),
          currentUserProfileProvider
              .overrideWith((ref) => Stream<AppUser?>.value(superAdmin)),
        ],
        child: const MaterialApp(home: AdminShellScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Scroll sidebar cleanly to AI Product Review section and open it
    await tester.scrollUntilVisible(
      find.text('AI Product Review'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('AI Product Review'));
    await tester.pumpAndSettle();

    expect(find.text('AI Product Assistant Control Center'), findsOneWidget);
    expect(find.textContaining('Tata Tata Salt'), findsOneWidget);
    expect(find.text('Missing Info: image'), findsOneWidget);

    // Approve & Publish item atomically
    await tester.tap(find.text('Approve & Publish').first);
    await tester.pumpAndSettle();

    final queueAfter = await fakeAi.watchAdminReviewQueue().first;
    expect(queueAfter, isEmpty);

    // Check AI Processing Logs tab recorded action
    await tester.tap(find.text('AI Processing Logs'));
    await tester.pumpAndSettle();
    expect(find.textContaining('admin_approve_and_publish'), findsOneWidget);
  });
}
