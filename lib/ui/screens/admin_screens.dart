import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/constants.dart';
import '../../core/geo_utils.dart';
import '../../state/controllers.dart';
import '../theme/campus_theme.dart';
import '../widgets/unibus_admin_fleet_card.dart';
import 'messages_and_bot_screens.dart';
import 'navigation_screen.dart';

// ============================================================================
// 1. Admin Shell (5 tabs: Dashboard, Sections, Locations, Messages, Profile)
// ============================================================================
class AdminShellScreen extends StatefulWidget {
  const AdminShellScreen({super.key});

  @override
  State<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends State<AdminShellScreen> {
  int _tabIndex = 0;

  String _initials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'CA';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final support = context.watch<SupportController>();
    final prefs = context.watch<UiPreferencesController>();
    final isTablet = MediaQuery.sizeOf(context).shortestSide >= 600;

    final navItems = <({IconData icon, String label, int badgeCount})>[
      (
        icon: Icons.home_rounded,
        label: prefs.tr('Dashboard', 'Dashboard'),
        badgeCount: 0,
      ),
      (
        icon: Icons.grid_view_rounded,
        label: prefs.tr(AppTerms.sections, 'Hissay'),
        badgeCount: 0,
      ),
      (
        icon: Icons.add_rounded,
        label: prefs.tr(AppTerms.locations, 'Maqamat'),
        badgeCount: 0,
      ),
      (
        icon: Icons.chat_bubble_outline_rounded,
        label: prefs.tr(AppTerms.messages, 'Paighamat'),
        badgeCount: support.totalUnread,
      ),
      (
        icon: Icons.person_outline_rounded,
        label: prefs.tr('Profile', 'Profile'),
        badgeCount: 0,
      ),
    ];

    final pages = <Widget>[
      AdminDashboardTab(
        onOpenTab: (i) => setState(() => _tabIndex = i),
      ),
      const AdminSectionsTab(),
      const AdminLocationsTab(),
      const MessagesInboxTab(),
      const ProfileTab(),
    ];

    if (isTablet) {
      return Scaffold(
        body: Row(
          children: <Widget>[
            TabletNavigationRail(
              currentIndex: _tabIndex,
              onTap: (i) => setState(() => _tabIndex = i),
              items: navItems,
              initials: _initials(auth.user?.fullName ?? 'Campus Admin'),
              onAvatarTap: () => setState(() => _tabIndex = 4),
            ),
            Expanded(child: pages[_tabIndex]),
          ],
        ),
      );
    }

    return Scaffold(
      body: Stack(
        children: <Widget>[
          Positioned.fill(child: pages[_tabIndex]),
          Align(
            alignment: Alignment.bottomCenter,
            child: FloatingPillNavBar(
              currentIndex: _tabIndex,
              onTap: (i) => setState(() => _tabIndex = i),
              items: navItems,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 2. Admin Dashboard Tab (`17_admin_dashboard`)
// ============================================================================
class AdminDashboardTab extends StatelessWidget {
  final ValueChanged<int> onOpenTab;

  const AdminDashboardTab({
    super.key,
    required this.onOpenTab,
  });

  String _initials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'CA';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final sectionsCtrl = context.watch<SectionsController>();
    final locationsCtrl = context.watch<LocationsController>();
    final supportCtrl = context.watch<SupportController>();
    final captureCtrl = context.watch<LocationCaptureController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final allLocs = locationsCtrl.all;
    final routesCount = allLocs.where((l) => l.hasRoute).length;
    final missingRouteLocs = allLocs.where((l) => !l.hasRoute).toList();
    final openThreadsCount = supportCtrl.threads
        .where((t) => t.status == ThreadStatus.open)
        .length;

    return RefreshIndicator(
      onRefresh: () async {
        await sectionsCtrl.refresh();
        await locationsCtrl.refresh();
        await supportCtrl.refresh();
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: <Widget>[
          // Gradient Header with Deep Navy Admin Badge (`17_admin_dashboard`)
          WaveGradientHeader(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const AdminBadgeChip(),
                      const SizedBox(height: 6),
                      Text(
                        prefs.tr('Campus Admin', 'Campus Intizamia'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        auth.currentUniversity.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? CampusColors.lilac
                              : CampusColors.spaceIndigo,
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: <Widget>[
                    _AdminHeaderChip(
                      label: prefs.isRomanUrdu ? 'UR' : 'EN',
                      onTap: () => prefs.toggleRomanUrdu(),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: () => prefs.toggleDarkMode(),
                      style: IconButton.styleFrom(
                        backgroundColor: Theme.of(context).cardTheme.color,
                      ),
                      icon: Icon(
                        isDark
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => onOpenTab(4),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardTheme.color,
                          shape: BoxShape.circle,
                          boxShadow: CampusColors.cardShadow(isDark: isDark),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _initials(auth.user?.fullName ?? 'CA'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: CampusColors.deepNavy,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Live Multi-Bus Admin Fleet Map, Filters, Driver Credentials & Roster
          const AdminLiveFleetDashboardCard(),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // 4 Stat Cards (`17_admin_dashboard`)
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.55,
                  children: <Widget>[
                    _AdminStatCard(
                      label: prefs.tr(AppTerms.sections, 'Hissay'),
                      value: '${sectionsCtrl.sections.length}',
                      valueColor: isDark
                          ? CampusColors.darkOnSurface
                          : CampusColors.spaceIndigo,
                      onTap: () => onOpenTab(1),
                    ),
                    _AdminStatCard(
                      label: prefs.tr(AppTerms.locations, 'Maqamat'),
                      value: '${allLocs.length}',
                      valueColor: isDark
                          ? CampusColors.darkOnSurface
                          : CampusColors.spaceIndigo,
                      onTap: () => onOpenTab(2),
                    ),
                    _AdminStatCard(
                      label: prefs.tr('Routes recorded', 'Rastay darj'),
                      value: '$routesCount',
                      valueColor: CampusColors.success,
                      onTap: () => onOpenTab(2),
                    ),
                    _AdminStatCard(
                      label: prefs.tr('Open messages', 'Khulay paighamat'),
                      value: '$openThreadsCount',
                      valueColor: CampusColors.amethyst,
                      onTap: () => onOpenTab(3),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Quick Actions (`17_admin_dashboard` + Capture Location & Ask Navigator)
                Text(
                  prefs.tr('Quick actions', 'Fauri Iqdamaat'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      _QuickActionPill(
                        icon: Icons.my_location_rounded,
                        label: prefs.tr(
                          AppTerms.captureLocation,
                          'Maqam Capture Karein',
                        ),
                        filled: true,
                        onTap: () {
                          captureCtrl.reset();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const AdminCaptureLocationScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      _QuickActionPill(
                        icon: Icons.add_rounded,
                        label: prefs.tr('Add Section', 'Section Shamil'),
                        outlinedAmethyst: true,
                        onTap: () => AdminSectionsTab.showSectionFormModal(
                          context,
                          sectionsCtrl,
                          prefs,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _QuickActionPill(
                        icon: Icons.add_location_alt_rounded,
                        label: prefs.tr('Add Location', 'Maqam Shamil'),
                        outlinedAmethyst: true,
                        onTap: () {
                          captureCtrl.reset();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const AdminCaptureLocationScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      _QuickActionPill(
                        icon: Icons.auto_awesome_rounded,
                        label: AppTerms.askNavigator,
                        onTap: () => AskNavigatorSheet.show(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Pending Sync Outbox Banner (P1 Offline Outbox)
                if (captureCtrl.pending.isNotEmpty) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: CampusColors.camel.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: CampusColors.camel),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.sync_problem_rounded,
                                  color: CampusColors.camel,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Pending sync (${captureCtrl.pending.length})',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ],
                            ),
                            TextButton.icon(
                              onPressed: () => captureCtrl.syncPendingOutbox(),
                              icon: const Icon(Icons.sync_rounded, size: 16),
                              label: const Text('Retry All'),
                            ),
                          ],
                        ),
                        ...captureCtrl.pending.map(
                          (p) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(p.name),
                            subtitle: Text(
                              '${p.lat.toStringAsFixed(5)}, ${p.lng.toStringAsFixed(5)} · ${p.lastError ?? "Pending"}',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.refresh_rounded),
                              onPressed: () => captureCtrl.retryPending(p.id),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // "Ask Navigator" Card on Admin Home
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: CampusColors.primaryCtaGradient,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: CampusColors.cardShadow(isDark: isDark),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.auto_awesome_rounded,
                          color: CampusColors.onAmethyst,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              AppTerms.askNavigator,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: CampusColors.onAmethyst,
                              ),
                            ),
                            Text(
                              prefs.tr(
                                'Ask about GPS capture, Google Maps link import, or route recording',
                                'GPS capture, Google Maps link ya route recording ke baray mein poochein',
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => AskNavigatorSheet.show(context),
                        style: FilledButton.styleFrom(
                          backgroundColor: CampusColors.lightSurfaceCard,
                          foregroundColor: CampusColors.spaceIndigo,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: Text(
                          prefs.tr('Open', 'Kholein'),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Locations Missing a Route (`17_admin_dashboard`)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      prefs.tr(
                        'Locations missing a route',
                        'Bina rasta maqamat',
                      ),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: missingRouteLocs.isEmpty
                            ? CampusColors.success
                            : CampusColors.camel,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${missingRouteLocs.length}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: missingRouteLocs.isEmpty
                              ? CampusColors.onSuccess
                              : CampusColors.onCamel,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                if (missingRouteLocs.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: CampusColors.cardShadow(isDark: isDark),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.check_circle_rounded,
                          color: CampusColors.success,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            prefs.tr(
                              'Every campus location has a recorded route!',
                              'Har campus maqam ka rasta darj hai!',
                            ),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ...missingRouteLocs.map((loc) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardTheme.color,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: CampusColors.cardShadow(isDark: isDark),
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color:
                                    CampusColors.camel.withValues(alpha: 0.20),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.warning_amber_rounded,
                                color: CampusColors.camel,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    loc.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  Text(
                                    [loc.building, loc.floor]
                                        .whereType<String>()
                                        .where((s) => s.isNotEmpty)
                                        .join(' · '),
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonal(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        AdminRouteEditorScreen(location: loc),
                                  ),
                                );
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: CampusColors.lavenderVeil,
                                foregroundColor: CampusColors.spaceIndigo,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              child: Text(
                                prefs.tr('Record', 'Record'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. Admin Sections Tab (`18_admin_sections`, `19_admin_section_form`, `20_admin_delete_section`)
// ============================================================================
class AdminSectionsTab extends StatelessWidget {
  const AdminSectionsTab({super.key});

  static void showSectionFormModal(
    BuildContext context,
    SectionsController sectionsCtrl,
    UiPreferencesController prefs, {
    Section? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        bool saving = false;
        String? errText;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 40,
                        height: 6,
                        decoration: BoxDecoration(
                          color: CampusColors.paleOak,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          existing == null
                              ? prefs.tr('Create Section', 'Naya Section')
                              : prefs.tr('Rename Section', 'Section Tabdeel'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const AdminBadgeChip(),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (errText != null) ...<Widget>[
                      Text(
                        errText!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: CampusColors.error,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextFormField(
                      controller: nameCtrl,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty)
                              ? 'Section name is required'
                              : null,
                      decoration: InputDecoration(
                        labelText: prefs.tr('Section Name', 'Section ka Naam'),
                        hintText: 'e.g. Lecture Rooms',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: prefs.tr('Description', 'Tafseel'),
                        hintText: 'Brief description of this campus section',
                      ),
                    ),
                    const SizedBox(height: 18),
                    GradientPillButton(
                      label: existing == null
                          ? prefs.tr('Create Section', 'Section Banayein')
                          : prefs.tr('Save Changes', 'Tabdeeli Mehfooz Karein'),
                      busy: saving,
                      onPressed: () async {
                        if (!(formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        setModalState(() {
                          saving = true;
                          errText = null;
                        });
                        final err = existing == null
                            ? await sectionsCtrl.create(
                                nameCtrl.text,
                                description: descCtrl.text,
                              )
                            : await sectionsCtrl.rename(
                                existing.id,
                                nameCtrl.text,
                              );
                        if (!ctx.mounted) return;
                        if (err != null) {
                          setModalState(() {
                            saving = false;
                            errText = err;
                          });
                        } else {
                          Navigator.of(ctx).pop();
                        }
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteSection(
    BuildContext context,
    SectionsController sectionsCtrl,
    LocationsController locationsCtrl,
    Section section,
    UiPreferencesController prefs,
  ) async {
    final locCount = locationsCtrl.inSection(section.id).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          prefs.tr(
            'Delete "${section.name}"?',
            '"${section.name}" ko khatam karein?',
          ),
        ),
        content: Text(
          'Deleting "${section.name}" will permanently delete this section along with its $locCount location(s) and their recorded routes. This action cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(prefs.tr('Cancel', 'Rehne dein')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: CampusColors.error,
              foregroundColor: CampusColors.onError,
            ),
            child: Text(prefs.tr('Delete Section', 'Delete Karein')),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final err = await sectionsCtrl.delete(section.id);
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CampusColors.error,
            content: Text(err),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sectionsCtrl = context.watch<SectionsController>();
    final locationsCtrl = context.watch<LocationsController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const AdminBadgeChip(),
                    const SizedBox(height: 4),
                    Text(
                      prefs.tr(AppTerms.sections, 'Hissay'),
                      style: Theme.of(context).textTheme.displayLarge,
                    ),
                  ],
                ),
                Row(
                  children: <Widget>[
                    _AdminHeaderChip(
                      label: prefs.isRomanUrdu ? 'UR' : 'EN',
                      onTap: () => prefs.toggleRomanUrdu(),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      onPressed: () => prefs.toggleDarkMode(),
                      style: IconButton.styleFrom(
                        backgroundColor: Theme.of(context).cardTheme.color,
                      ),
                      icon: Icon(
                        isDark
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 6),
                    FilledButton.icon(
                      onPressed: () => showSectionFormModal(
                        context,
                        sectionsCtrl,
                        prefs,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: CampusColors.amethyst,
                        foregroundColor: CampusColors.onAmethyst,
                        minimumSize: const Size(84, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: Text(prefs.tr('Add', 'Shamil')),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
              itemCount: sectionsCtrl.sections.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final sec = sectionsCtrl.sections[index];
                final style = CampusColors.styleForSection(
                  sec.name,
                  index,
                  isDark: isDark,
                );
                final locCount = locationsCtrl.inSection(sec.id).length;

                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: CampusColors.cardShadow(isDark: isDark),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.drag_indicator_rounded,
                        color: CampusColors.blueSlate,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: style.bg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(style.icon, color: style.fg, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              sec.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '$locCount ${prefs.tr("locations", "maqamat")}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert_rounded),
                        onSelected: (action) {
                          if (action == 'rename') {
                            showSectionFormModal(
                              context,
                              sectionsCtrl,
                              prefs,
                              existing: sec,
                            );
                          } else if (action == 'delete') {
                            _confirmDeleteSection(
                              context,
                              sectionsCtrl,
                              locationsCtrl,
                              sec,
                              prefs,
                            );
                          }
                        },
                        itemBuilder: (_) => <PopupMenuEntry<String>>[
                          const PopupMenuItem<String>(
                            value: 'rename',
                            child: ListTile(
                              dense: true,
                              leading: Icon(Icons.edit_rounded),
                              title: Text('Rename Section'),
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'delete',
                            child: ListTile(
                              dense: true,
                              leading: Icon(
                                Icons.delete_outline_rounded,
                                color: CampusColors.error,
                              ),
                              title: Text(
                                'Delete Section',
                                style: TextStyle(color: CampusColors.error),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 4. Admin Locations Tab (`21_admin_locations`, `24_admin_delete_location`)
// ============================================================================
class AdminLocationsTab extends StatefulWidget {
  const AdminLocationsTab({super.key});

  @override
  State<AdminLocationsTab> createState() => _AdminLocationsTabState();
}

class _AdminLocationsTabState extends State<AdminLocationsTab> {
  String _query = '';
  String? _filterSectionId;

  Future<void> _confirmDeleteLocation(
    BuildContext context,
    LocationsController locationsCtrl,
    Location loc,
    UiPreferencesController prefs,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete "${loc.name}"?'),
        content: Text(
          'Are you sure you want to delete "${loc.name}" and its recorded route? This action cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(prefs.tr('Cancel', 'Rehne dein')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: CampusColors.error,
              foregroundColor: CampusColors.onError,
            ),
            child: Text(prefs.tr('Delete Location', 'Delete Karein')),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final err = await locationsCtrl.delete(loc.id);
      if (err != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: CampusColors.error,
            content: Text(err),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sectionsCtrl = context.watch<SectionsController>();
    final locationsCtrl = context.watch<LocationsController>();
    final captureCtrl = context.watch<LocationCaptureController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    List<Location> items = _query.trim().isEmpty
        ? locationsCtrl.all
        : locationsCtrl.search(_query);
    if (_filterSectionId != null) {
      items = items.where((l) => l.sectionId == _filterSectionId).toList();
    }

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const AdminBadgeChip(),
                        const SizedBox(height: 4),
                        Text(
                          prefs.tr(AppTerms.locations, 'Maqamat'),
                          style: Theme.of(context).textTheme.displayLarge,
                        ),
                      ],
                    ),
                    Row(
                      children: <Widget>[
                        _AdminHeaderChip(
                          label: prefs.isRomanUrdu ? 'UR' : 'EN',
                          onTap: () => prefs.toggleRomanUrdu(),
                        ),
                        const SizedBox(width: 6),
                        FilledButton.icon(
                          onPressed: () {
                            captureCtrl.reset();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    const AdminCaptureLocationScreen(),
                              ),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: CampusColors.amethyst,
                            foregroundColor: CampusColors.onAmethyst,
                            minimumSize: const Size(92, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          icon: const Icon(
                            Icons.add_location_alt_rounded,
                            size: 18,
                          ),
                          label: Text(prefs.tr('Capture / Add', 'Shamil')),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Search bar (`21_admin_locations`)
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: CampusColors.cardShadow(isDark: isDark),
                  ),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: prefs.tr(
                        'Search locations…',
                        'Maqamat talash karein…',
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: CampusColors.amethyst,
                        size: 20,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Section Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(prefs.tr('All', 'Tamam')),
                          selected: _filterSectionId == null,
                          selectedColor: CampusColors.lilac,
                          onSelected: (_) =>
                              setState(() => _filterSectionId = null),
                        ),
                      ),
                      ...sectionsCtrl.sections.map((sec) {
                        final selected = _filterSectionId == sec.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(sec.name),
                            selected: selected,
                            selectedColor: CampusColors.lilac,
                            onSelected: (_) => setState(
                              () => _filterSectionId = selected ? null : sec.id,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final loc = items[index];
                final style = CampusColors.styleForSection(
                  loc.sectionName,
                  index,
                  isDark: isDark,
                );
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: CampusColors.cardShadow(isDark: isDark),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: style.bg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(style.icon, color: style.fg, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              loc.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              [loc.building, loc.floor, loc.roomNumber]
                                  .whereType<String>()
                                  .where((s) => s.isNotEmpty)
                                  .join(' · '),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: 6),
                            LocationStatusBadges(
                              location: loc,
                              prefs: prefs,
                            ),
                          ],
                        ),
                      ),
                      // Route editor button
                      IconButton(
                        tooltip: 'Record / Edit Route',
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  AdminRouteEditorScreen(location: loc),
                            ),
                          );
                        },
                        style: IconButton.styleFrom(
                          backgroundColor: CampusColors.lavenderVeil,
                        ),
                        icon: const Icon(
                          Icons.route_rounded,
                          color: CampusColors.spaceIndigo,
                          size: 20,
                        ),
                      ),
                      // Edit / Delete menu
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_vert_rounded),
                        onSelected: (action) {
                          if (action == 'edit') {
                            captureCtrl.reset();
                            captureCtrl.setMapPin(loc.latLng);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => AdminCaptureLocationScreen(
                                  editingLocation: loc,
                                ),
                              ),
                            );
                          } else if (action == 'route') {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    AdminRouteEditorScreen(location: loc),
                              ),
                            );
                          } else if (action == 'delete') {
                            _confirmDeleteLocation(
                              context,
                              locationsCtrl,
                              loc,
                              prefs,
                            );
                          }
                        },
                        itemBuilder: (_) => <PopupMenuEntry<String>>[
                          const PopupMenuItem<String>(
                            value: 'edit',
                            child: ListTile(
                              dense: true,
                              leading: Icon(Icons.edit_rounded),
                              title: Text('Edit Location'),
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'route',
                            child: ListTile(
                              dense: true,
                              leading: Icon(Icons.route_rounded),
                              title: Text('Edit Route'),
                            ),
                          ),
                          const PopupMenuItem<String>(
                            value: 'delete',
                            child: ListTile(
                              dense: true,
                              leading: Icon(
                                Icons.delete_outline_rounded,
                                color: CampusColors.error,
                              ),
                              title: Text(
                                'Delete Location',
                                style: TextStyle(color: CampusColors.error),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 5. Admin Capture Location & Edit Location Screen (4 Source Tabs + Sanity Checks)
// ============================================================================
class AdminCaptureLocationScreen extends StatefulWidget {
  final Location? editingLocation;

  const AdminCaptureLocationScreen({
    super.key,
    this.editingLocation,
  });

  @override
  State<AdminCaptureLocationScreen> createState() =>
      _AdminCaptureLocationScreenState();
}

class _AdminCaptureLocationScreenState
    extends State<AdminCaptureLocationScreen> {
  int _sourceTab = 0; // 0: My location, 1: Paste link, 2: Coordinates, 3: Pick on map

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _buildingCtrl;
  late final TextEditingController _floorCtrl;
  late final TextEditingController _roomCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _keywordsCtrl;
  final TextEditingController _linkInputCtrl = TextEditingController();
  final TextEditingController _coordInputCtrl = TextEditingController();

  String? _selectedSectionId;
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingLocation;
    _nameCtrl = TextEditingController(text: edit?.name ?? '');
    _buildingCtrl = TextEditingController(text: edit?.building ?? '');
    _floorCtrl = TextEditingController(text: edit?.floor ?? '');
    _roomCtrl = TextEditingController(text: edit?.roomNumber ?? '');
    _descCtrl = TextEditingController(text: edit?.description ?? '');
    _keywordsCtrl = TextEditingController(
      text: edit?.keywords.join(', ') ?? '',
    );
    _selectedSectionId = edit?.sectionId;
    if (edit != null) {
      _sourceTab = 3; // Pick on map default when editing existing
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _buildingCtrl.dispose();
    _floorCtrl.dispose();
    _roomCtrl.dispose();
    _descCtrl.dispose();
    _keywordsCtrl.dispose();
    _linkInputCtrl.dispose();
    _coordInputCtrl.dispose();
    super.dispose();
  }

  Color _accuracyColor(double? acc) {
    if (acc == null) return CampusColors.blueSlate;
    if (acc <= kGoodAccuracyM) return CampusColors.success;
    if (acc <= kMaxAcceptableAccuracyM) return CampusColors.camel;
    return CampusColors.error;
  }

  Future<void> _handleSave(
    BuildContext context,
    LocationCaptureController captureCtrl,
    LocationsController locationsCtrl,
    SectionsController sectionsCtrl,
    UiPreferencesController prefs,
  ) async {
    setState(() => _saveError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final pt = captureCtrl.point ??
        await captureCtrl.ensurePointFromLiveOrCurrentGps();
    if (!context.mounted) return;
    if (pt == null) {
      setState(
        () => _saveError =
            'Please capture GPS coordinates, resolve a Google Maps link, enter coordinates, or pick a pin on the map first.',
      );
      return;
    }

    final secId =
        _selectedSectionId ?? sectionsCtrl.sections.firstOrNull?.id ?? '';
    if (secId.isEmpty) {
      setState(() => _saveError = 'Please select a Section.');
      return;
    }

    // 1. Check far-from-campus warning (> kCampusWarnRadiusM)
    final distCampus = captureCtrl.distanceFromCampusM ?? 0.0;
    if (distCampus > kCampusWarnRadiusM) {
      final km = (distCampus / 1000.0).toStringAsFixed(1);
      final proceedFar = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Far from campus'),
          content: Text(
            'This point is $km km from campus. Are you sure you want to save it?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save Anyway'),
            ),
          ],
        ),
      );
      if (proceedFar != true || !context.mounted) return;
    }

    // 2. Check low-accuracy GPS confirmation (> kMaxAcceptableAccuracyM)
    if (pt.source == CaptureSource.gps &&
        (pt.accuracyM ?? 0) > kMaxAcceptableAccuracyM) {
      final proceedLowAcc = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Low GPS accuracy'),
          content: Text(
            'Current GPS accuracy is ${pt.accuracyM?.round()} m (> 50 m). This location will be saved as unverified. Save anyway?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Re-capture'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save Anyway'),
            ),
          ],
        ),
      );
      if (proceedLowAcc != true || !context.mounted) return;
    }

    // 3. Check nearby duplicates (<= 15 m) when creating a new location
    if (widget.editingLocation == null) {
      final nearby = captureCtrl.nearbyExisting(radiusM: kDuplicateRadiusM);
      if (nearby.isNotEmpty) {
        final closest = nearby.first;
        final dMeters = GeoUtils.haversineDistance(
          pt.latLng,
          closest.latLng,
        ).round();
        final choice = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Nearby location found'),
            content: Text(
              '"${closest.name}" is only $dMeters m away. Would you like to update its coordinates instead, or save as a new location?',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(ctx).pop('cancel'),
                child: const Text('Cancel'),
              ),
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop('update'),
                child: Text('Update ${closest.name}'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop('new'),
                child: const Text('Save as new anyway'),
              ),
            ],
          ),
        );
        if (choice == null || choice == 'cancel' || !context.mounted) return;
        if (choice == 'update') {
          setState(() => _saving = true);
          final err = await captureCtrl.updateExisting(closest.id);
          if (!context.mounted) return;
          setState(() => _saving = false);
          if (err != null) {
            setState(() => _saveError = err);
          } else {
            Navigator.of(context).pop();
          }
          return;
        }
      }
    }

    final keywords = _keywordsCtrl.text
        .split(',')
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .toList();

    setState(() => _saving = true);
    String? err;

    if (widget.editingLocation != null) {
      final secName =
          sectionsCtrl.byId(secId)?.name ?? widget.editingLocation!.sectionName;
      err = await locationsCtrl.update(
        widget.editingLocation!.copyWith(
          name: _nameCtrl.text.trim(),
          sectionId: secId,
          sectionName: secName,
          building: _buildingCtrl.text.trim(),
          floor: _floorCtrl.text.trim(),
          roomNumber: _roomCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          keywords: keywords,
          lat: pt.lat,
          lng: pt.lng,
          accuracyM: pt.source == CaptureSource.gps ? pt.accuracyM : null,
          captureSource: pt.source.toDbString(),
          capturedAt: DateTime.now(),
        ),
      );
    } else if (captureCtrl.isWalkingToAdd) {
      err = await captureCtrl.arriveAndSaveWalkToAdd(
        name: _nameCtrl.text,
        sectionId: secId,
        building: _buildingCtrl.text,
        floor: _floorCtrl.text,
        roomNumber: _roomCtrl.text,
        description: _descCtrl.text,
        keywords: keywords,
      );
    } else {
      err = await captureCtrl.saveAsNew(
        name: _nameCtrl.text,
        sectionId: secId,
        building: _buildingCtrl.text,
        floor: _floorCtrl.text,
        roomNumber: _roomCtrl.text,
        description: _descCtrl.text,
        keywords: keywords,
      );
    }

    if (!context.mounted) return;
    setState(() => _saving = false);

    if (err != null && !err.startsWith('Offline:')) {
      setState(() => _saveError = err);
      return;
    }

    if (err != null && err.startsWith('Offline:')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CampusColors.camel,
          content: Text(err),
        ),
      );
    }

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final captureCtrl = context.watch<LocationCaptureController>();
    final locationsCtrl = context.watch<LocationsController>();
    final sectionsCtrl = context.watch<SectionsController>();
    final auth = context.watch<AuthController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    _selectedSectionId ??= sectionsCtrl.sections.firstOrNull?.id;
    final currentPoint = captureCtrl.point;
    final mapCenter = currentPoint?.latLng ??
        captureCtrl.livePosition ??
        auth.currentUniversity.center;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          widget.editingLocation != null
              ? prefs.tr('Edit Location', 'Maqam Tabdeel')
              : prefs.tr(AppTerms.captureLocation, 'Maqam Capture Karein'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: AdminBadgeChip()),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: <Widget>[
                // 4 Source Tabs Segmented Control (My location | Paste link | Coordinates | Pick on map)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      _CaptureTabChip(
                        icon: Icons.my_location_rounded,
                        label: prefs.tr('My location', 'Meri jagah'),
                        selected: _sourceTab == 0,
                        onTap: () => setState(() => _sourceTab = 0),
                      ),
                      const SizedBox(width: 8),
                      _CaptureTabChip(
                        icon: Icons.link_rounded,
                        label: prefs.tr('Paste link', 'Link paste'),
                        selected: _sourceTab == 1,
                        onTap: () => setState(() => _sourceTab = 1),
                      ),
                      const SizedBox(width: 8),
                      _CaptureTabChip(
                        icon: Icons.pin_outlined,
                        label: prefs.tr('Coordinates', 'Coordinates'),
                        selected: _sourceTab == 2,
                        onTap: () => setState(() => _sourceTab = 2),
                      ),
                      const SizedBox(width: 8),
                      _CaptureTabChip(
                        icon: Icons.pin_drop_rounded,
                        label: prefs.tr('Pick on map', 'Naqshay par'),
                        selected: _sourceTab == 3,
                        onTap: () => setState(() => _sourceTab = 3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Source-Specific Panel
                _buildSourceTabPanel(context, captureCtrl, prefs, isDark),
                const SizedBox(height: 16),

                // Live Map Preview with Accuracy Circle (`CircleLayer`)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: CampusColors.cardShadow(isDark: isDark),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            prefs.tr('Coordinates Preview', 'Coordinates Preview'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Flexible(
                            child: Text(
                              currentPoint != null
                                  ? '✓ ${currentPoint.lat.toStringAsFixed(5)}°, ${currentPoint.lng.toStringAsFixed(5)}°'
                                  : (captureCtrl.livePosition != null
                                      ? '✓ ${captureCtrl.livePosition!.latitude.toStringAsFixed(5)}°, ${captureCtrl.livePosition!.longitude.toStringAsFixed(5)}°'
                                      : 'Tap map or capture above'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: (currentPoint != null ||
                                        captureCtrl.livePosition != null)
                                    ? CampusColors.success
                                    : CampusColors.amethyst,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          height: 185,
                          width: double.infinity,
                          child: FlutterMap(
                            options: MapOptions(
                              initialCenter: mapCenter,
                              initialZoom: 17.2,
                              onTap: (_, latLng) {
                                captureCtrl.setMapPin(latLng);
                              },
                            ),
                            children: <Widget>[
                              TileLayer(
                                urlTemplate: kOsmTileUrl,
                                userAgentPackageName: kUserAgentPackageName,
                                errorTileCallback: (_, _, _) {},
                              ),
                              if (currentPoint != null &&
                                  currentPoint.accuracyM != null)
                                CircleLayer(
                                  circles: <CircleMarker>[
                                    CircleMarker(
                                      point: currentPoint.latLng,
                                      radius: currentPoint.accuracyM!,
                                      useRadiusInMeter: true,
                                      color: _accuracyColor(
                                        currentPoint.accuracyM,
                                      ).withValues(alpha: 0.22),
                                      borderColor: _accuracyColor(
                                        currentPoint.accuracyM,
                                      ),
                                      borderStrokeWidth: 2,
                                    ),
                                  ],
                                ),
                              if (currentPoint != null)
                                MarkerLayer(
                                  markers: <Marker>[
                                    Marker(
                                      point: currentPoint.latLng,
                                      width: 44,
                                      height: 44,
                                      child: Container(
                                        decoration: const BoxDecoration(
                                          color: CampusColors.amethyst,
                                          shape: BoxShape.circle,
                                          boxShadow: <BoxShadow>[
                                            BoxShadow(
                                              color: Color(0x382E294E),
                                              blurRadius: 12,
                                              offset: Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.location_on_rounded,
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),

                      // Suggested Name Chip from parsed Google Maps link
                      if (currentPoint?.suggestedName != null) ...<Widget>[
                        const SizedBox(height: 10),
                        ActionChip(
                          avatar: const Icon(
                            Icons.auto_fix_high_rounded,
                            size: 16,
                            color: CampusColors.amethyst,
                          ),
                          backgroundColor: CampusColors.lavenderVeil,
                          label: Text(
                            'Use suggested name: "${currentPoint!.suggestedName}"',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: CampusColors.spaceIndigo,
                            ),
                          ),
                          onPressed: () {
                            setState(() {
                              _nameCtrl.text = currentPoint.suggestedName!;
                            });
                          },
                        ),
                      ],

                      // Amber Warning Chips (`currentPoint.warnings`)
                      if (currentPoint != null &&
                          currentPoint.warnings.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: currentPoint.warnings.map((w) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    CampusColors.camel.withValues(alpha: 0.20),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: CampusColors.camel),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const Icon(
                                    Icons.warning_amber_rounded,
                                    size: 14,
                                    color: CampusColors.camel,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      w,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),

                // Error alert
                if (_saveError != null || captureCtrl.error != null) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CampusColors.error.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: CampusColors.error),
                    ),
                    child: Text(
                      _saveError ?? captureCtrl.error!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: CampusColors.error,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Location Metadata Form (`22_admin_location_form`)
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      TextFormField(
                        controller: _nameCtrl,
                        validator: (v) =>
                            (v == null ||
                                    v.trim().isEmpty ||
                                    v.trim().length > 100)
                                ? 'Name is required (1–100 chars)'
                                : null,
                        decoration: InputDecoration(
                          labelText: prefs.tr('Name *', 'Naam *'),
                          hintText: 'e.g. CS Lab 3 or Admin Block',
                        ),
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedSectionId,
                        decoration: InputDecoration(
                          labelText: prefs.tr(AppTerms.section, 'Section'),
                        ),
                        items: sectionsCtrl.sections
                            .map(
                              (s) => DropdownMenuItem<String>(
                                value: s.id,
                                child: Text(s.name),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _selectedSectionId = v),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextFormField(
                              controller: _buildingCtrl,
                              decoration: InputDecoration(
                                labelText: prefs.tr('Building', 'Imarat'),
                                hintText: 'Academic Block A',
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _floorCtrl,
                              decoration: InputDecoration(
                                labelText: prefs.tr('Floor', 'Manzil'),
                                hintText: '2nd Floor',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _roomCtrl,
                        decoration: InputDecoration(
                          labelText: prefs.tr('Room number', 'Kamra number'),
                          hintText: 'Room 204',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _keywordsCtrl,
                        decoration: InputDecoration(
                          labelText: prefs.tr(
                            'Keywords / teacher names (comma-separated)',
                            'Asatiza ke naam / Keywords',
                          ),
                          hintText: 'Dr. Ahmed Khan, Programming Lab',
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _descCtrl,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: prefs.tr('Description', 'Tafseel'),
                          hintText:
                              'Undergraduate computing lab with 48 workstations...',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Sticky bottom Save Location button (`22_admin_location_form`)
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              border: Border(
                top: BorderSide(
                  color: CampusColors.paleOak.withValues(alpha: 0.45),
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: GradientPillButton(
                label: captureCtrl.isWalkingToAdd
                    ? prefs.tr('Arrive & Save Location + Route', 'Arrive & Save')
                    : prefs.tr('Save Location', 'Maqam Mehfooz Karein'),
                icon: Icons.save_rounded,
                busy: _saving,
                onPressed: () => _handleSave(
                  context,
                  captureCtrl,
                  locationsCtrl,
                  sectionsCtrl,
                  prefs,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceTabPanel(
    BuildContext context,
    LocationCaptureController captureCtrl,
    UiPreferencesController prefs,
    bool isDark,
  ) {
    switch (_sourceTab) {
      case 0:
        // Tab 0: My Location (Live GPS + 10s Averaging + Permission/Settings Handling)
        final acc = captureCtrl.liveAccuracyM ?? captureCtrl.point?.accuracyM;
        final accColor = _accuracyColor(acc);
        final needsPermOrGps =
            captureCtrl.status == CaptureStatus.needsPermission ||
                captureCtrl.status == CaptureStatus.servicesOff;

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(20),
            boxShadow: CampusColors.cardShadow(isDark: isDark),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: accColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        acc != null
                            ? 'GPS Accuracy: ±${acc.round()} m'
                            : 'GPS Accuracy: Waiting for fix...',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: CampusColors.lavenderVeil,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${captureCtrl.sampleCount} samples',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: CampusColors.spaceIndigo,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                prefs.tr(
                  'Tip: For best accuracy (<= 15 m green), stand outdoors at the building entrance and tap Capture here.',
                  'Tip: Behtareen accuracy ke liye imarat ke darwazay par bahar kharay ho kar Capture dabayein.',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),

              if (needsPermOrGps) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: CampusColors.error.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: CampusColors.error),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        captureCtrl.error ??
                            'Location access is required for on-site GPS capture.',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CampusColors.error,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          FilledButton.tonalIcon(
                            onPressed: () =>
                                captureCtrl.openMobileLocationSettings(),
                            icon: const Icon(Icons.settings_rounded, size: 16),
                            label: const Text('Open Phone Settings'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => captureCtrl.startLive(),
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Retry Permission'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              Row(
                children: <Widget>[
                  Expanded(
                    child: GradientPillButton(
                      label: captureCtrl.status == CaptureStatus.acquiring
                          ? 'Averaging GPS Fixes...'
                          : prefs.tr('Capture here (GPS)', 'Yahan Capture Karein'),
                      icon: Icons.my_location_rounded,
                      busy: captureCtrl.status == CaptureStatus.acquiring,
                      onPressed: () => captureCtrl.captureAveraged(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Start Walk-to-Add (Record Route while walking)',
                    onPressed: () async {
                      if (captureCtrl.isWalkingToAdd) {
                        captureCtrl.reset();
                      } else {
                        final err = await captureCtrl.startWalkToAdd();
                        if (err != null && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(err)),
                          );
                        }
                      }
                    },
                    icon: Icon(
                      captureCtrl.isWalkingToAdd
                          ? Icons.stop_circle_rounded
                          : Icons.directions_walk_rounded,
                      color: captureCtrl.isWalkingToAdd
                          ? CampusColors.error
                          : CampusColors.amethyst,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

      case 1:
        // Tab 1: Paste Google Maps Link (Short or Full)
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(20),
            boxShadow: CampusColors.cardShadow(isDark: isDark),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                prefs.tr(
                  'Paste Google Maps Link or Shared Text',
                  'Google Maps Link Paste Karein',
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Supports maps.app.goo.gl short links, full place links, Apple Maps, OpenStreetMap, and Waze.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _linkInputCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText:
                      'e.g. Admin Block: https://maps.app.goo.gl/abc123 or full link',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final err = await captureCtrl.pasteFromClipboard();
                        if (captureCtrl.point?.suggestedName != null &&
                            _nameCtrl.text.trim().isEmpty) {
                          _nameCtrl.text = captureCtrl.point!.suggestedName!;
                        }
                        if (err != null && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(err)),
                          );
                        }
                      },
                      icon: const Icon(Icons.content_paste_rounded, size: 18),
                      label: Text(
                        prefs.tr('Paste Clipboard', 'Paste Karein'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: captureCtrl.status == CaptureStatus.resolving
                          ? null
                          : () async {
                              await captureCtrl.parseInput(
                                _linkInputCtrl.text,
                              );
                              if (captureCtrl.point?.suggestedName != null &&
                                  _nameCtrl.text.trim().isEmpty) {
                                _nameCtrl.text =
                                    captureCtrl.point!.suggestedName!;
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: CampusColors.amethyst,
                        foregroundColor: CampusColors.onAmethyst,
                      ),
                      icon: captureCtrl.status == CaptureStatus.resolving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.travel_explore_rounded, size: 18),
                      label: Text(prefs.tr('Resolve Link', 'Resolve')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

      case 2:
        // Tab 2: Coordinates or Plus Code
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardTheme.color,
            borderRadius: BorderRadius.circular(20),
            boxShadow: CampusColors.cardShadow(isDark: isDark),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                prefs.tr(
                  'Enter Coordinates or Plus Code',
                  'Coordinates ya Plus Code likhein',
                ),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Examples: "33.6844, 73.0479", "33°41\'03.8"N 73°02\'52.4"E", "geo:33.6844,73.0479", or Plus Code "8J5MM2MX+X5"',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _coordInputCtrl,
                      onSubmitted: (v) => captureCtrl.parseInput(v),
                      decoration: const InputDecoration(
                        hintText: '33.6844, 73.0479 or M2MX+X5',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: () =>
                        captureCtrl.parseInput(_coordInputCtrl.text),
                    style: FilledButton.styleFrom(
                      backgroundColor: CampusColors.amethyst,
                      foregroundColor: CampusColors.onAmethyst,
                      minimumSize: const Size(84, 48),
                    ),
                    child: const Text('Apply'),
                  ),
                ],
              ),
            ],
          ),
        );

      case 3:
      default:
        // Tab 3: Pick on Map instructions
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: CampusColors.lavenderVeil,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.touch_app_rounded,
                color: CampusColors.amethyst,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  prefs.tr(
                    'Tap anywhere on the map preview below to place or move the location pin.',
                    'Pin laganay ke liye neechay naqshay par tap karein.',
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: CampusColors.spaceIndigo,
                  ),
                ),
              ),
            ],
          ),
        );
    }
  }
}

// ============================================================================
// 6. Admin Route Editor Screen (`25a_admin_route_editor`, `25b_admin_route_recording`)
// ============================================================================
class AdminRouteEditorScreen extends StatefulWidget {
  final Location location;

  const AdminRouteEditorScreen({
    super.key,
    required this.location,
  });

  @override
  State<AdminRouteEditorScreen> createState() => _AdminRouteEditorScreenState();
}

class _AdminRouteEditorScreenState extends State<AdminRouteEditorScreen> {
  final TextEditingController _instructionCtrl = TextEditingController();
  final TextEditingController _originCtrl = TextEditingController(
    text: 'Main Campus Gate',
  );
  int? _selectedWaypointIndex;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final routesCtrl = context.read<RoutesController>();
      routesCtrl.clearRecording();
      final existing = await routesCtrl.routeFor(widget.location.id);
      if (!mounted) return;
      if (existing != null && existing.waypoints.isNotEmpty) {
        _originCtrl.text = existing.originLabel;
        for (final wp in existing.waypoints) {
          routesCtrl.addManualWaypoint(
            wp.latLng,
            instruction: wp.instruction,
          );
        }
        setState(() {
          _selectedWaypointIndex = routesCtrl.recorded.length - 1;
          _instructionCtrl.text =
              routesCtrl.recorded.last.instruction ?? '';
        });
      }
    });
  }

  @override
  void dispose() {
    _instructionCtrl.dispose();
    _originCtrl.dispose();
    super.dispose();
  }

  void _selectWaypoint(int index, List<Waypoint> wps) {
    if (index < 0 || index >= wps.length) return;
    setState(() {
      _selectedWaypointIndex = index;
      _instructionCtrl.text = wps[index].instruction ?? '';
    });
  }

  Future<void> _saveRoute(
    BuildContext context,
    RoutesController routesCtrl,
    UiPreferencesController prefs,
  ) async {
    if (routesCtrl.recorded.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: CampusColors.error,
          content: Text(
            'A route needs at least 2 waypoints. Tap on the map or record a GPS track.',
          ),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final pts = routesCtrl.recorded.map((w) => w.latLng).toList();
    final dist = GeoUtils.polylineLength(pts);
    final err = await routesCtrl.save(
      RouteInfo(
        id: 'route-${widget.location.id}',
        locationId: widget.location.id,
        originLabel: _originCtrl.text.trim().isNotEmpty
            ? _originCtrl.text.trim()
            : 'Main Campus Gate',
        waypoints: List<Waypoint>.from(routesCtrl.recorded),
        distanceMeters: dist,
        method: routesCtrl.isRecording ? 'gps' : 'manual',
      ),
    );
    if (!context.mounted) return;
    setState(() => _saving = false);

    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CampusColors.error,
          content: Text(err),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: CampusColors.success,
          content: Text(
            prefs.tr(
              'Route saved (${routesCtrl.recorded.length} waypoints · ${dist.round()} m)!',
              'Rasta mehfooz ho gaya!',
            ),
          ),
        ),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final routesCtrl = context.watch<RoutesController>();
    final prefs = context.watch<UiPreferencesController>();
    final wps = routesCtrl.recorded;
    final polyPts = wps.map((w) => w.latLng).toList();
    final totalMeters = GeoUtils.polylineLength(polyPts).round();

    return Scaffold(
      body: Stack(
        children: <Widget>[
          // 1. Interactive Route Map (`25a_admin_route_editor`)
          FlutterMap(
            options: MapOptions(
              initialCenter: widget.location.latLng,
              initialZoom: 17.3,
              onTap: (_, latLng) {
                routesCtrl.addManualWaypoint(latLng);
                _selectWaypoint(routesCtrl.recorded.length - 1, routesCtrl.recorded);
              },
            ),
            children: <Widget>[
              TileLayer(
                urlTemplate: kOsmTileUrl,
                userAgentPackageName: kUserAgentPackageName,
                errorTileCallback: (_, _, _) {},
              ),
              if (polyPts.length >= 2)
                PolylineLayer(
                  polylines: <Polyline>[
                    Polyline(
                      points: polyPts,
                      color: CampusColors.amethyst,
                      strokeWidth: 6.0,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: <Marker>[
                  // Numbered Waypoint Markers (Camel start, Amethyst mid, Green last)
                  ...List<Marker>.generate(wps.length, (i) {
                    final wp = wps[i];
                    final isFirst = i == 0;
                    final isLast = i == wps.length - 1 && wps.length > 1;
                    final bg = isFirst
                        ? CampusColors.camel
                        : (isLast
                            ? CampusColors.success
                            : CampusColors.amethyst);
                    return Marker(
                      point: wp.latLng,
                      width: 34,
                      height: 34,
                      child: GestureDetector(
                        onTap: () => _selectWaypoint(i, wps),
                        child: Container(
                          decoration: BoxDecoration(
                            color: bg,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 2.5,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                  // Destination pin reference
                  Marker(
                    point: widget.location.latLng,
                    width: 40,
                    height: 40,
                    child: const Icon(
                      Icons.flag_circle_rounded,
                      color: CampusColors.deepNavy,
                      size: 32,
                    ),
                  ),
                ],
              ),
            ],
          ),

          // 2. Floating Header & Mode Toggle (`25a_admin_route_editor`, `25b_admin_route_recording`)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: CampusColors.cardShadow(),
                    ),
                    child: Row(
                      children: <Widget>[
                        IconButton(
                          onPressed: () {
                            routesCtrl.stopRecording();
                            Navigator.of(context).pop();
                          },
                          style: IconButton.styleFrom(
                            backgroundColor: CampusColors.lavenderVeil,
                          ),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: CampusColors.spaceIndigo,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Route to ${widget.location.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                '${AppTerms.startingPoint}: ${_originCtrl.text}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const AdminBadgeChip(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Mode Toggle Pill: Add waypoints vs Record GPS track
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: CampusColors.cardShadow(),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: InkWell(
                            onTap: () => routesCtrl.stopRecording(),
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 40),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: !routesCtrl.isRecording
                                    ? CampusColors.amethyst
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                prefs.tr('Add waypoints', 'Waypoints lagayein'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: !routesCtrl.isRecording
                                      ? CampusColors.onAmethyst
                                      : CampusColors.blueSlate,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              if (routesCtrl.isRecording) {
                                routesCtrl.stopRecording();
                              } else {
                                final err = await routesCtrl.startRecording();
                                if (err != null && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      backgroundColor: CampusColors.error,
                                      content: Text(err),
                                      action: SnackBarAction(
                                        label: 'Settings',
                                        textColor: Colors.white,
                                        onPressed: () => routesCtrl
                                            .openMobileLocationSettings(),
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 40),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: routesCtrl.isRecording
                                    ? CampusColors.error
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  if (routesCtrl.isRecording) ...<Widget>[
                                    const Icon(
                                      Icons.fiber_manual_record_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(
                                    routesCtrl.isRecording
                                        ? prefs.tr(
                                            'Stop GPS track',
                                            'GPS Rokein',
                                          )
                                        : prefs.tr(
                                            'Record GPS track',
                                            'GPS Track Record',
                                          ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: routesCtrl.isRecording
                                          ? Colors.white
                                          : CampusColors.blueSlate,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. Bottom Waypoint Sheet & 4-Button Toolbar (`25a_admin_route_editor`)
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x382E294E),
                    blurRadius: 24,
                    offset: Offset(0, -6),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 40,
                          height: 6,
                          decoration: BoxDecoration(
                            color: CampusColors.paleOak,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            '${wps.length} ${AppTerms.waypoints} · $totalMeters m',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            prefs.tr(
                              'Tap map to add waypoint',
                              'Naqshay par tap karein',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: CampusColors.amethyst,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Per-waypoint instruction editor (`25a_admin_route_editor`)
                      if (wps.isNotEmpty) ...<Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              width: 28,
                              height: 28,
                              decoration: const BoxDecoration(
                                color: CampusColors.amethyst,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${(_selectedWaypointIndex ?? (wps.length - 1)) + 1}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: CampusColors.onAmethyst,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _instructionCtrl,
                                onChanged: (val) {
                                  final idx = _selectedWaypointIndex ??
                                      (wps.length - 1);
                                  routesCtrl.updateRecordedInstruction(
                                    idx,
                                    val,
                                  );
                                },
                                decoration: InputDecoration(
                                  hintText: prefs.tr(
                                    'Waypoint instruction (e.g. Take the stairs to 2nd floor)',
                                    'Hidayat (maslan: 2nd floor ki seerhiyan lein)',
                                  ),
                                  isDense: true,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],

                      // 4-Button Toolbar: Undo, Clear, Preview, Save (`25a_admin_route_editor`)
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _ToolbarActionBtn(
                              icon: Icons.undo_rounded,
                              label: prefs.tr('Undo', 'Wapas'),
                              onTap: wps.isEmpty
                                  ? null
                                  : () {
                                      routesCtrl.undoRecordedWaypoint();
                                      if (routesCtrl.recorded.isNotEmpty) {
                                        _selectWaypoint(
                                          routesCtrl.recorded.length - 1,
                                          routesCtrl.recorded,
                                        );
                                      }
                                    },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ToolbarActionBtn(
                              icon: Icons.delete_sweep_rounded,
                              label: prefs.tr('Clear', 'Saaf'),
                              onTap: wps.isEmpty
                                  ? null
                                  : () => routesCtrl.clearRecording(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ToolbarActionBtn(
                              icon: Icons.play_arrow_rounded,
                              label: prefs.tr('Preview', 'Preview'),
                              onTap: wps.length < 2
                                  ? null
                                  : () async {
                                      await _saveRoute(
                                        context,
                                        routesCtrl,
                                        prefs,
                                      );
                                      if (!context.mounted) return;
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              ActiveNavigationScreen(
                                            destination: widget.location,
                                          ),
                                        ),
                                      );
                                    },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ToolbarActionBtn(
                              icon: Icons.save_rounded,
                              label: prefs.tr('Save', 'Save'),
                              primary: true,
                              busy: _saving,
                              onTap: () =>
                                  _saveRoute(context, routesCtrl, prefs),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminStatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;
  final VoidCallback onTap;

  const _AdminStatCard({
    required this.label,
    required this.value,
    required this.valueColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        boxShadow: CampusColors.cardShadow(isDark: isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: valueColor,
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

class _QuickActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final bool outlinedAmethyst;
  final VoidCallback onTap;

  const _QuickActionPill({
    required this.icon,
    required this.label,
    this.filled = false,
    this.outlinedAmethyst = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = filled
        ? CampusColors.amethyst
        : Theme.of(context).cardTheme.color;
    final fg = filled
        ? CampusColors.onAmethyst
        : (outlinedAmethyst ? CampusColors.amethyst : CampusColors.spaceIndigo);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: filled
                ? null
                : Border.all(
                    color: outlinedAmethyst
                        ? CampusColors.amethyst
                        : CampusColors.lightOutline,
                  ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CaptureTabChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CaptureTabChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? CampusColors.amethyst
          : Theme.of(context).cardTheme.color,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 42),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: selected
                ? null
                : Border.all(color: CampusColors.lightOutline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: selected
                    ? CampusColors.onAmethyst
                    : CampusColors.amethyst,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? CampusColors.onAmethyst
                      : CampusColors.spaceIndigo,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolbarActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool primary;
  final bool busy;
  final VoidCallback? onTap;

  const _ToolbarActionBtn({
    required this.icon,
    required this.label,
    this.primary = false,
    this.busy = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = primary ? CampusColors.amethyst : CampusColors.lavenderVeil;
    final fg = primary ? CampusColors.onAmethyst : CampusColors.spaceIndigo;

    return Opacity(
      opacity: onTap != null && !busy ? 1.0 : 0.45,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: busy ? null : onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: 18, color: fg),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: fg,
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

class _AdminHeaderChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _AdminHeaderChip({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardTheme.color?.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40, minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
