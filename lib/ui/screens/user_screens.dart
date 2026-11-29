import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/constants.dart';
import '../../state/controllers.dart';
import '../theme/campus_theme.dart';
import '../widgets/unibus_student_card.dart';
import 'messages_and_bot_screens.dart';
import 'navigation_screen.dart';

// ============================================================================
// 1. User Shell (4 tabs: Home, Browse, Messages, Profile)
// ============================================================================
class UserShellScreen extends StatefulWidget {
  const UserShellScreen({super.key});

  @override
  State<UserShellScreen> createState() => _UserShellScreenState();
}

class _UserShellScreenState extends State<UserShellScreen> {
  int _tabIndex = 0;

  String _initials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'CN';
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
        label: prefs.tr('Home', 'Home'),
        badgeCount: 0,
      ),
      (
        icon: Icons.chat_bubble_outline_rounded,
        label: prefs.tr(AppTerms.messages, 'Paighamat'),
        badgeCount: support.totalUnread,
      ),
      (
        icon: Icons.grid_view_rounded,
        label: prefs.tr('Browse', 'Browse'),
        badgeCount: 0,
      ),
      (
        icon: Icons.person_outline_rounded,
        label: prefs.tr('Profile', 'Profile'),
        badgeCount: 0,
      ),
    ];

    final pages = <Widget>[
      UserHomeTab(
        onSeeAllSections: () => setState(() => _tabIndex = 2),
        onOpenProfile: () => setState(() => _tabIndex = 3),
      ),
      const MessagesInboxTab(),
      const UserBrowseTab(),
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
              initials: _initials(auth.user?.fullName ?? 'Campus User'),
              onAvatarTap: () => setState(() => _tabIndex = 3),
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
              centerIcon: Icons.add_rounded,
              centerTooltip: AppTerms.askNavigator,
              onCenterActionTap: () => AskNavigatorSheet.show(context),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 2. User Home Tab (`06_user_home`, `06b_user_home_loading`, `06c_user_home_offline_empty`)
// ============================================================================
class UserHomeTab extends StatelessWidget {
  final VoidCallback onSeeAllSections;
  final VoidCallback onOpenProfile;

  const UserHomeTab({
    super.key,
    required this.onSeeAllSections,
    required this.onOpenProfile,
  });

  String _initials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'CN';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final sectionsCtrl = context.watch<SectionsController>();
    final locationsCtrl = context.watch<LocationsController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isTablet = MediaQuery.of(context).size.width >= 600;

    final firstName =
        (auth.user?.fullName ?? 'Student').trim().split(' ').first;
    final greeting = prefs.tr(
      'Good morning, $firstName',
      'Subah bakhair, $firstName',
    );

    final recentLocations = prefs.recentLocationIds
        .map(locationsCtrl.byId)
        .whereType<Location>()
        .toList();
    if (recentLocations.isEmpty && locationsCtrl.all.isNotEmpty) {
      recentLocations.addAll(locationsCtrl.all.take(3));
    }

    return RefreshIndicator(
      onRefresh: () async {
        await sectionsCtrl.refresh();
        await locationsCtrl.refresh();
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 120),
        children: <Widget>[
          // Wave Gradient Header with Greeting, Controls & Pill Search Bar
          WaveGradientHeader(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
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
                          const SizedBox(height: 2),
                          Text(
                            greeting,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // EN / UR toggle
                    _PillHeaderBtn(
                      label: prefs.isRomanUrdu ? 'UR' : 'EN',
                      onTap: () => prefs.toggleRomanUrdu(),
                    ),
                    const SizedBox(width: 6),
                    // Dark mode toggle
                    _CircleHeaderIconBtn(
                      icon: isDark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                      onTap: () => prefs.toggleDarkMode(),
                    ),
                    const SizedBox(width: 6),
                    // Profile avatar initials
                    InkWell(
                      onTap: onOpenProfile,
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
                          _initials(auth.user?.fullName ?? 'Student'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? CampusColors.lilac
                                : CampusColors.amethyst,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Pill Search Bar (`06_user_home`)
                InkWell(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const UserSearchScreen(),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: CampusColors.cardShadow(isDark: isDark),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: CampusColors.amethyst,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            prefs.tr(
                              'Search rooms, teachers, facilities',
                              'Kamray, asatiza ya sahuliyat talash karein',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              color: CampusColors.blueSlate,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Live Single-Bus Student Tracker & "Missed the Bus?" Catch-Up Helper
          const StudentLiveBusDashboardCard(),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // Offline mode banner (`06c_user_home_offline_empty`)
                if (sectionsCtrl.offline || locationsCtrl.offline) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: CampusColors.camel.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: CampusColors.camel),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.cloud_off_rounded,
                          size: 18,
                          color: CampusColors.camel,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            prefs.tr(
                              'Offline mode · Showing cached campus sections and routes.',
                              'Offline mode · Mehfooz campus data dikhaya ja raha hai.',
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // "Ask Navigator" Entry Card (Required on BOTH User & Admin Home)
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
                                'Instant AI answers about campus navigation & rooms',
                                'Campus raston aur kamron ke baray mein AI madad',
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
                          prefs.tr('Ask', 'Poochein'),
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

                // Sections Grid Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      prefs.tr(AppTerms.sections, 'Hissay (Sections)'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    TextButton(
                      onPressed: onSeeAllSections,
                      child: Text(
                        prefs.tr('See all', 'Sab dekhein'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CampusColors.amethyst,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // Sections 2-col (phone) / 3-col (tablet) Grid (`06_user_home`)
                if (sectionsCtrl.state == LoadState.loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: isTablet ? 3 : 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.25,
                    ),
                    itemCount: sectionsCtrl.sections.length,
                    itemBuilder: (context, index) {
                      final sec = sectionsCtrl.sections[index];
                      final style = CampusColors.styleForSection(
                        sec.name,
                        index,
                        isDark: isDark,
                      );
                      final count = locationsCtrl.inSection(sec.id).length;

                      return Container(
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardTheme.color,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: CampusColors.cardShadow(isDark: isDark),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      SectionDetailScreen(section: sec),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Container(
                                    width: 46,
                                    height: 46,
                                    decoration: BoxDecoration(
                                      color: style.bg,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      style.icon,
                                      color: style.fg,
                                      size: 24,
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        sec.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$count ${prefs.tr("locations", "maqamat")}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 24),

                // Recently Viewed Horizontal List (`06_user_home`)
                if (recentLocations.isNotEmpty) ...<Widget>[
                  Text(
                    prefs.tr('Recently viewed', 'Haal hi mein dekhe gaye'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 88,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: recentLocations.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final loc = recentLocations[index];
                        final style = CampusColors.styleForSection(
                          loc.sectionName,
                          index,
                          isDark: isDark,
                        );
                        return Container(
                          width: 248,
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardTheme.color,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: CampusColors.cardShadow(isDark: isDark),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                prefs.recordViewedLocation(loc.id);
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        LocationDetailsScreen(location: loc),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  children: <Widget>[
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: style.bg,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        style.icon,
                                        color: style.fg,
                                        size: 22,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: <Widget>[
                                          Text(
                                            loc.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            [
                                              loc.building,
                                              loc.floor,
                                              loc.roomNumber,
                                            ]
                                                .whereType<String>()
                                                .where((s) => s.isNotEmpty)
                                                .join(' · '),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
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
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. Browse Tab (`07_browse`) & Section Detail Screen (`08_section_lecture_rooms`, `08b_section_empty`)
// ============================================================================
class UserBrowseTab extends StatefulWidget {
  const UserBrowseTab({super.key});

  @override
  State<UserBrowseTab> createState() => _UserBrowseTabState();
}

class _UserBrowseTabState extends State<UserBrowseTab> {
  String? _selectedSectionId;

  @override
  Widget build(BuildContext context) {
    final sectionsCtrl = context.watch<SectionsController>();
    final locationsCtrl = context.watch<LocationsController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final displayedLocations = _selectedSectionId == null
        ? locationsCtrl.all
        : locationsCtrl.inSection(_selectedSectionId!);

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  prefs.tr('Browse Campus', 'Campus Dekhein'),
                  style: Theme.of(context).textTheme.displayLarge,
                ),
                IconButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const UserSearchScreen(),
                      ),
                    );
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: Theme.of(context).cardTheme.color,
                  ),
                  icon: const Icon(
                    Icons.search_rounded,
                    color: CampusColors.amethyst,
                  ),
                ),
              ],
            ),
          ),

          // Section Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
            child: Row(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(prefs.tr('All', 'Tamam')),
                    selected: _selectedSectionId == null,
                    selectedColor: CampusColors.lilac,
                    onSelected: (_) =>
                        setState(() => _selectedSectionId = null),
                  ),
                ),
                ...sectionsCtrl.sections.map((sec) {
                  final selected = _selectedSectionId == sec.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${sec.name} (${sec.locationCount})'),
                      selected: selected,
                      selectedColor: CampusColors.lilac,
                      onSelected: (_) => setState(
                        () => _selectedSectionId = selected ? null : sec.id,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),

          Expanded(
            child: displayedLocations.isEmpty
                ? _EmptySectionPlaceholder(prefs: prefs)
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                    itemCount: displayedLocations.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final loc = displayedLocations[index];
                      return _LocationListCard(
                        location: loc,
                        index: index,
                        isDark: isDark,
                        prefs: prefs,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class SectionDetailScreen extends StatelessWidget {
  final Section section;

  const SectionDetailScreen({
    super.key,
    required this.section,
  });

  @override
  Widget build(BuildContext context) {
    final locationsCtrl = context.watch<LocationsController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final locations = locationsCtrl.inSection(section.id);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        title: Text(
          section.name,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        actions: <Widget>[
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const UserSearchScreen(),
                ),
              );
            },
            icon: const Icon(Icons.search_rounded),
          ),
        ],
      ),
      body: locations.isEmpty
          ? _EmptySectionPlaceholder(prefs: prefs)
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: locations.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final loc = locations[index];
                return _LocationListCard(
                  location: loc,
                  index: index,
                  isDark: isDark,
                  prefs: prefs,
                );
              },
            ),
    );
  }
}

class _EmptySectionPlaceholder extends StatelessWidget {
  final UiPreferencesController prefs;

  const _EmptySectionPlaceholder({required this.prefs});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: CampusColors.lavenderVeil,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.location_off_outlined,
                size: 36,
                color: CampusColors.amethyst,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              prefs.tr(
                'No locations in this section yet',
                'Is section mein abhi koi maqam nahi hai',
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              prefs.tr(
                'Try searching another section or ask Navigator for help.',
                'Kisi doosray section mein talash karein ya Ask Navigator se poochein.',
              ),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: () => AskNavigatorSheet.show(context),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text(AppTerms.askNavigator),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationListCard extends StatelessWidget {
  final Location location;
  final int index;
  final bool isDark;
  final UiPreferencesController prefs;

  const _LocationListCard({
    required this.location,
    required this.index,
    required this.isDark,
    required this.prefs,
  });

  @override
  Widget build(BuildContext context) {
    final style = CampusColors.styleForSection(
      location.sectionName,
      index,
      isDark: isDark,
    );
    final subtitle = [
      location.building,
      location.floor,
      location.roomNumber,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        boxShadow: CampusColors.cardShadow(isDark: isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            prefs.recordViewedLocation(location.id);
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LocationDetailsScreen(location: location),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Container(
                  width: 46,
                  height: 46,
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
                        location.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (subtitle.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      const SizedBox(height: 6),
                      LocationStatusBadges(
                        location: location,
                        prefs: prefs,
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: CampusColors.blueSlate,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 4. Search Screen (`09_search`, `09b_search_no_results`)
// ============================================================================
class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});

  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  static const List<String> _tryChips = <String>[
    'Dr. Tariq',
    'A-101',
    'LAB-104',
    'Library',
    'Cafeteria',
    'EH-01',
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locationsCtrl = context.watch<LocationsController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final results = locationsCtrl.search(_query);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Top search bar header (`09_search`)
              Row(
                children: <Widget>[
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Theme.of(context).cardTheme.color,
                      minimumSize: const Size(44, 44),
                    ),
                    icon: const Icon(Icons.arrow_back_rounded, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardTheme.color,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: CampusColors.cardShadow(isDark: isDark),
                      ),
                      child: TextField(
                        controller: _searchCtrl,
                        autofocus: true,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: prefs.tr(
                            'Search rooms, teachers, facilities',
                            'Kamray, asatiza ya sahuliyat talash karein',
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: CampusColors.amethyst,
                            size: 20,
                          ),
                          suffixIcon: _query.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() => _query = '');
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 20,
                                  ),
                                )
                              : null,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Try chips
              Text(
                prefs.tr(
                  'Try: Dr. Tariq, LAB-104, Cafeteria',
                  'Misal: Dr. Tariq, LAB-104, Cafeteria',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _tryChips.map((chip) {
                  return ActionChip(
                    backgroundColor: isDark
                        ? CampusColors.darkSurfaceCard
                        : CampusColors.lavenderVeil,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    label: Text(
                      chip,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? CampusColors.darkOnSurface
                            : CampusColors.spaceIndigo,
                      ),
                    ),
                    onPressed: () {
                      _searchCtrl.text = chip;
                      setState(() => _query = chip);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Results or No-results message (`09b_search_no_results`)
              Expanded(
                child: results.isEmpty
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Container(
                                width: 72,
                                height: 72,
                                decoration: BoxDecoration(
                                  color: CampusColors.lavenderVeil,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Icon(
                                  Icons.search_off_rounded,
                                  size: 36,
                                  color: CampusColors.amethyst,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                "No results for '${_query.trim()}'",
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                prefs.tr(
                                  'Check spelling, search by building/teacher name, or ask Navigator.',
                                  'Naam check karein ya Ask Navigator se madad lein.',
                                ),
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 16),
                              FilledButton.tonalIcon(
                                onPressed: () => AskNavigatorSheet.show(context),
                                icon: const Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 18,
                                ),
                                label: const Text(AppTerms.askNavigator),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        itemCount: results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final loc = results[index];
                          return _LocationListCard(
                            location: loc,
                            index: index,
                            isDark: isDark,
                            prefs: prefs,
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 5. Location Details Screen (`10_location_details`, `10b_location_details_no_route`)
// ============================================================================
class LocationDetailsScreen extends StatelessWidget {
  final Location location;

  const LocationDetailsScreen({
    super.key,
    required this.location,
  });

  @override
  Widget build(BuildContext context) {
    final locationsCtrl = context.watch<LocationsController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final liveLoc = locationsCtrl.byId(location.id) ?? location;
    final style = CampusColors.styleForSection(
      liveLoc.sectionName,
      0,
      isDark: isDark,
    );

    return Scaffold(
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: <Widget>[
                // Lavender Veil Hero Header (`10_location_details`)
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                  decoration: BoxDecoration(
                    color: isDark
                        ? CampusColors.darkSurfaceTint
                        : CampusColors.lavenderVeil,
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(28),
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            _CircleHeaderIconBtn(
                              icon: Icons.arrow_back_rounded,
                              onTap: () => Navigator.of(context).pop(),
                            ),
                            Row(
                              children: <Widget>[
                                _PillHeaderBtn(
                                  label: prefs.isRomanUrdu ? 'UR' : 'EN',
                                  onTap: () => prefs.toggleRomanUrdu(),
                                ),
                                const SizedBox(width: 6),
                                _CircleHeaderIconBtn(
                                  icon: isDark
                                      ? Icons.light_mode_rounded
                                      : Icons.dark_mode_rounded,
                                  onTap: () => prefs.toggleDarkMode(),
                                ),
                                const SizedBox(width: 6),
                                _CircleHeaderIconBtn(
                                  icon: Icons.share_rounded,
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(
                                        text:
                                            '${liveLoc.name} (${liveLoc.building ?? "Campus"}) — ${liveLoc.lat.toStringAsFixed(5)}, ${liveLoc.lng.toStringAsFixed(5)}',
                                      ),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Location coordinates copied to clipboard!',
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: <Widget>[
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: CampusColors.camel,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: CampusColors.cardShadow(
                                  isDark: isDark,
                                ),
                              ),
                              child: Icon(
                                style.icon,
                                size: 32,
                                color: CampusColors.onCamel,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).cardTheme.color,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      liveLoc.sectionName.isNotEmpty
                                          ? liveLoc.sectionName
                                          : AppTerms.section,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: CampusColors.amethyst,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    liveLoc.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .displayLarge
                                        ?.copyWith(fontSize: 24),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      // Status Badges (`Route available` / `No route` + `On-site verified` / `Imported`)
                      LocationStatusBadges(
                        location: liveLoc,
                        prefs: prefs,
                      ),
                      const SizedBox(height: 18),

                      // Metadata Card (`Building`, `Floor`, `Room number`)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardTheme.color,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: CampusColors.cardShadow(isDark: isDark),
                        ),
                        child: Column(
                          children: <Widget>[
                            _MetadataRow(
                              icon: Icons.apartment_rounded,
                              label: prefs.tr('Building', 'Imarat (Building)'),
                              value: liveLoc.building ?? 'Main Campus Building',
                            ),
                            const Divider(height: 20),
                            _MetadataRow(
                              icon: Icons.layers_rounded,
                              label: prefs.tr('Floor', 'Manzil (Floor)'),
                              value: liveLoc.floor ?? 'Ground Floor',
                            ),
                            const Divider(height: 20),
                            _MetadataRow(
                              icon: Icons.meeting_room_rounded,
                              label: prefs.tr('Room number', 'Kamra number'),
                              value: liveLoc.roomNumber ?? 'Main Entrance',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Keywords / Teachers chips
                      if (liveLoc.keywords.isNotEmpty) ...<Widget>[
                        Text(
                          prefs.tr(
                            'Keywords & Faculty',
                            'Asatiza aur Keywords',
                          ),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: liveLoc.keywords.map((kw) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? CampusColors.darkSurfaceCard
                                    : CampusColors.lavenderVeil,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                kw,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: isDark
                                      ? CampusColors.darkOnSurface
                                      : CampusColors.spaceIndigo,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 20),
                      ],

                      // Description
                      Text(
                        prefs.tr(
                          'About this location',
                          'Is jagah ke baray mein',
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        liveLoc.description ??
                            'Official campus location pinned on the interactive map.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: CampusColors.blueSlate,
                            ),
                      ),
                      const SizedBox(height: 20),

                      // Interactive Mini-Map Card (`10_location_details`)
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardTheme.color,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: CampusColors.cardShadow(isDark: isDark),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: SizedBox(
                            height: 170,
                            width: double.infinity,
                            child: Stack(
                              children: <Widget>[
                                FlutterMap(
                                  options: MapOptions(
                                    initialCenter: liveLoc.latLng,
                                    initialZoom: 17.2,
                                    interactionOptions:
                                        const InteractionOptions(
                                      flags: InteractiveFlag.none,
                                    ),
                                  ),
                                  children: <Widget>[
                                    TileLayer(
                                      urlTemplate: kOsmTileUrl,
                                      userAgentPackageName:
                                          kUserAgentPackageName,
                                      errorTileCallback: (_, _, _) {},
                                    ),
                                    MarkerLayer(
                                      markers: <Marker>[
                                        Marker(
                                          point: liveLoc.latLng,
                                          width: 44,
                                          height: 44,
                                          child: Container(
                                            decoration: const BoxDecoration(
                                              color: CampusColors.camel,
                                              shape: BoxShape.circle,
                                              boxShadow: <BoxShadow>[
                                                BoxShadow(
                                                  color: Color(0x332E294E),
                                                  blurRadius: 12,
                                                  offset: Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                            child: const Icon(
                                              Icons.location_on_rounded,
                                              color: CampusColors.onCamel,
                                              size: 22,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                Positioned.fill(
                                  child: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) =>
                                                ActiveNavigationScreen(
                                              destination: liveLoc,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 10,
                                  bottom: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .cardTheme
                                          .color
                                          ?.withValues(alpha: 0.95),
                                      borderRadius: BorderRadius.circular(999),
                                      boxShadow: CampusColors.cardShadow(
                                        isDark: isDark,
                                      ),
                                    ),
                                    child: Text(
                                      prefs.tr(
                                        'Tap to expand',
                                        'Naqsha barra karein',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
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

          // Sticky bottom full-width gradient Navigate button (`10_location_details`)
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
                label: prefs.tr(AppTerms.navigate, 'Rasta Shuru Karein'),
                icon: Icons.navigation_rounded,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ActiveNavigationScreen(
                        destination: liveLoc,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetadataRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetadataRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 22, color: CampusColors.amethyst),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                value,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PillHeaderBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PillHeaderBtn({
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

class _CircleHeaderIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleHeaderIconBtn({
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardTheme.color?.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, size: 20),
        ),
      ),
    );
  }
}
