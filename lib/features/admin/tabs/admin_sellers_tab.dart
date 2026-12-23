import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:naurangia_bazaar/core/models/models.dart';
import 'package:naurangia_bazaar/core/providers/app_providers.dart';
import 'package:naurangia_bazaar/core/repositories/repositories.dart';
import 'package:naurangia_bazaar/core/theme/app_theme.dart';
import 'package:naurangia_bazaar/core/widgets/app_states.dart';
import 'package:naurangia_bazaar/features/admin/admin_providers.dart';

class AdminSellersTab extends ConsumerWidget {
  const AdminSellersTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usersAsync = ref.watch(adminUsersProvider);
    final shopsAsync = ref.watch(adminShopsProvider);
    final adminUid = ref.watch(currentUserProfileProvider).value?.uid ?? '';

    final shops = shopsAsync.value ?? const <Shop>[];
    final shopsById = {for (final s in shops) s.shopId: s};

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Seller Accounts (Verified Shop Assignment)',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              FilledButton.icon(
                onPressed: shops.isEmpty
                    ? null
                    : () => _openCreateSellerDialog(
                          context,
                          ref,
                          adminUid: adminUid,
                          shops: shops,
                        ),
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Create Seller'),
              ),
            ],
          ),
        ),
        if (shops.isEmpty && !shopsAsync.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Card(
              color: AppColors.lowStockBg,
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Create at least one shop before creating seller accounts.',
                  style: TextStyle(color: AppColors.lowStock),
                ),
              ),
            ),
          ),
        Expanded(
          child: usersAsync.when(
            loading: () => const AppLoadingState(),
            error: (e, _) => AppErrorState(
              message: 'Failed to load seller accounts: $e',
              onRetry: () => ref.invalidate(adminUsersProvider),
            ),
            data: (users) {
              final sellers =
                  users.where((u) => u.role == UserRole.seller).toList();
              if (sellers.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.badge_outlined,
                  title: 'No seller accounts yet',
                  subtitle:
                      'Create an assigned seller login bound to an approved shop.',
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: sellers.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final seller = sellers[index];
                  final shopName =
                      shopsById[seller.shopId]?.name ?? seller.shopId ?? 'Unassigned';
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      leading: CircleAvatar(
                        backgroundColor: seller.isActive
                            ? AppColors.inStockBg
                            : AppColors.outOfStockBg,
                        child: Icon(
                          Icons.person_outline,
                          color: seller.isActive
                              ? AppColors.inStock
                              : AppColors.outOfStock,
                        ),
                      ),
                      title: Text(
                        seller.displayName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${seller.email} • ${seller.phone}\nShop: $shopName',
                      ),
                      isThreeLine: true,
                      trailing: Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () async {
                              await ref
                                  .read(authRepositoryProvider)
                                  .updateSellerStatus(
                                    adminUid: adminUid,
                                    targetUid: seller.uid,
                                    isActive: !seller.isActive,
                                  );
                            },
                            child: Text(
                              seller.isActive ? 'Suspend' : 'Approve',
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _openCreateSellerDialog(
    BuildContext context,
    WidgetRef ref, {
    required String adminUid,
    required List<Shop> shops,
  }) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passwordCtrl = TextEditingController();
    var selectedShopId = shops.first.shopId;
    var saving = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Create Verified Seller Account'),
              content: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (errorMsg != null) ...[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.outOfStockBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              errorMsg!,
                              style: const TextStyle(color: AppColors.outOfStock),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        DropdownButtonFormField<String>(
                          initialValue: selectedShopId,
                          decoration: const InputDecoration(
                            labelText: 'Assigned Shop *',
                          ),
                          items: shops
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.shopId,
                                  child: Text(s.name),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setDialogState(() => selectedShopId = v);
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: nameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Seller Name *',
                          ),
                          validator: (v) =>
                              (v?.trim().isEmpty ?? true) ? 'Required' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone Number *',
                          ),
                          validator: (v) =>
                              (v?.trim().length ?? 0) < 7 ? 'Valid phone required' : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Login Email *',
                          ),
                          validator: (v) => !(v?.contains('@') ?? false)
                              ? 'Valid email required'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: passwordCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Initial Password (min 6 chars) *',
                          ),
                          validator: (v) => (v?.length ?? 0) < 6
                              ? 'Minimum 6 characters'
                              : null,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Passwords are never saved in the database. Share credentials securely with the shopkeeper.',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      saving ? null : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          if (!(formKey.currentState?.validate() ?? false)) {
                            return;
                          }
                          setDialogState(() {
                            saving = true;
                            errorMsg = null;
                          });
                          try {
                            await ref
                                .read(authRepositoryProvider)
                                .createSellerAccount(
                                  adminUid: adminUid,
                                  email: emailCtrl.text.trim(),
                                  password: passwordCtrl.text,
                                  displayName: nameCtrl.text.trim(),
                                  phone: phoneCtrl.text.trim(),
                                  shopId: selectedShopId,
                                );
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          } on AuthActionException catch (e) {
                            setDialogState(() => errorMsg = e.message);
                          } catch (e) {
                            setDialogState(() => errorMsg = e.toString());
                          } finally {
                            if (context.mounted) {
                              setDialogState(() => saving = false);
                            }
                          }
                        },
                  child: Text(saving ? 'Creating...' : 'Create Account'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
