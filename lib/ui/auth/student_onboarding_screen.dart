import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../state/controllers.dart';
import '../intro/widgets/pastel_wave_backdrop.dart';
import '../theme/campus_theme.dart';
import 'widgets/auth_components.dart';

/// 4-step Student Onboarding Wizard shown after first phone OTP verification:
/// Step 1: Full Name
/// Step 2: Search & Choose University + Enter University JOIN CODE (admin-managed, rotatable)
/// Step 3: Choose Bus (number, plate, route summary, capacity)
/// Step 4: Choose Boarding Stop (ordered route timeline with scheduled offsets)
class StudentOnboardingWizardScreen extends StatefulWidget {
  const StudentOnboardingWizardScreen({super.key});

  @override
  State<StudentOnboardingWizardScreen> createState() =>
      _StudentOnboardingWizardScreenState();
}

class _StudentOnboardingWizardScreenState
    extends State<StudentOnboardingWizardScreen> {
  int _step = 0;
  final _nameCtrl = TextEditingController();
  final _uniSearchCtrl = TextEditingController();
  final _joinCodeCtrl = TextEditingController();

  String? _selectedOrgId;
  String? _selectedBusId;
  String? _selectedStopId;
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthController>();
      final unibus = context.read<UniBusController>();
      if (auth.user != null && auth.user!.fullName.isNotEmpty) {
        _nameCtrl.text = auth.user!.fullName;
      }
      final orgs = unibus.organizations;
      if (orgs.isNotEmpty) {
        setState(() {
          _selectedOrgId = orgs.first.id;
          _joinCodeCtrl.text = orgs.first.joinCode ?? 'CUIWAH2026';
          final buses = unibus.busesForOrg(orgs.first.id);
          if (buses.isNotEmpty) {
            _selectedBusId = buses.first.id;
            final route = unibus.routeForBus(buses.first.id);
            if (route != null && route.stops.isNotEmpty) {
              _selectedStopId = route.stops.first.id;
            }
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _uniSearchCtrl.dispose();
    _joinCodeCtrl.dispose();
    super.dispose();
  }

  void _selectOrg(Organization org, UniBusController unibus) {
    final buses = unibus.busesForOrg(org.id);
    final firstBus = buses.isNotEmpty ? buses.first : null;
    final firstRoute =
        firstBus != null ? unibus.routeForBus(firstBus.id) : null;
    setState(() {
      _selectedOrgId = org.id;
      _selectedBusId = firstBus?.id;
      _selectedStopId = (firstRoute != null && firstRoute.stops.isNotEmpty)
          ? firstRoute.stops.first.id
          : null;
      _error = null;
    });
  }

  void _selectBus(Bus bus, UniBusController unibus) {
    final route = unibus.routeForBus(bus.id);
    setState(() {
      _selectedBusId = bus.id;
      _selectedStopId = (route != null && route.stops.isNotEmpty)
          ? route.stops.first.id
          : null;
      _error = null;
    });
  }

  Future<void> _nextOrComplete() async {
    setState(() => _error = null);
    final unibus = context.read<UniBusController>();
    final auth = context.read<AuthController>();

    if (_step == 0) {
      if (_nameCtrl.text.trim().length < 2) {
        setState(() => _error = 'Please enter your full name.');
        return;
      }
      setState(() => _step = 1);
      return;
    }

    if (_step == 1) {
      final orgId = _selectedOrgId;
      if (orgId == null) {
        setState(() => _error = 'Please select your university.');
        return;
      }
      final org = unibus.organizationById(orgId);
      final code = _joinCodeCtrl.text.trim().toUpperCase();
      if (code.length < 4) {
        setState(() => _error = 'Please enter your university join code.');
        return;
      }
      if (org?.joinCode != null && org!.joinCode!.toUpperCase() != code) {
        setState(
          () => _error =
              'Invalid join code for ${org.name}. (Demo hint: ${org.joinCode})',
        );
        return;
      }
      setState(() => _step = 2);
      return;
    }

    if (_step == 2) {
      if (_selectedBusId == null) {
        setState(() => _error = 'Please choose your assigned bus.');
        return;
      }
      setState(() => _step = 3);
      return;
    }

    if (_step == 3) {
      if (_selectedStopId == null) {
        setState(() => _error = 'Please select your boarding stop.');
        return;
      }
      setState(() => _submitting = true);
      try {
        final orgId = _selectedOrgId!;
        final org = unibus.organizationById(orgId)!;
        final user = auth.user;
        await unibus.completeStudentOnboarding(
          profileId: user?.id ?? 'u-demo-user',
          fullName: _nameCtrl.text.trim(),
          phoneE164: user?.phone ?? '+923001234567',
          orgId: orgId,
          joinCode: _joinCodeCtrl.text.trim(),
          busId: _selectedBusId!,
          boardingStopId: _selectedStopId!,
        );
        await auth.finishStudentOnboarding(
          fullName: _nameCtrl.text.trim(),
          orgId: orgId,
          orgName: org.name,
          busId: _selectedBusId!,
          boardingStopId: _selectedStopId!,
        );
      } catch (e) {
        if (mounted) {
          setState(() => _error = e.toString().replaceFirst('Bad state: ', ''));
        }
      } finally {
        if (mounted) {
          setState(() => _submitting = false);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final unibus = context.watch<UniBusController>();
    final auth = context.watch<AuthController>();
    final stepTitles = <String>[
      'Your Profile',
      'University & Join Code',
      'Choose Your Bus',
      'Choose Boarding Stop',
    ];

    return Scaffold(
      backgroundColor: CampusColors.lightSurface,
      body: PastelWaveBackdrop(
        role: UserRole.user,
        waveHeightFraction: 0.28,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: CampusColors.surfaceCard,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: CampusColors.ambientShadow(0.14),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const RoleBadgeChip(role: UserRole.user),
                          Text(
                            'Step ${_step + 1} of 4',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: CampusColors.amethyst,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Progress bar
                      Row(
                        children: List<Widget>.generate(4, (idx) {
                          final active = idx <= _step;
                          return Expanded(
                            child: Container(
                              height: 5,
                              margin: EdgeInsets.only(right: idx < 3 ? 6 : 0),
                              decoration: BoxDecoration(
                                color: active
                                    ? CampusColors.amethyst
                                    : CampusColors.paleOak.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        stepTitles[_step],
                        key: const Key('onboarding_step_title'),
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontSize: 22),
                      ),
                      const SizedBox(height: 14),
                      if (_step == 0) _buildStepName(),
                      if (_step == 1) _buildStepUniversity(unibus),
                      if (_step == 2) _buildStepBus(unibus),
                      if (_step == 3) _buildStepStop(unibus),
                      if (_error != null) ...<Widget>[
                        const SizedBox(height: 12),
                        Container(
                          key: const Key('onboarding_error_banner'),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: CampusColors.error,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: <Widget>[
                          if (_step > 0) ...<Widget>[
                            OutlinedButton(
                              key: const Key('onboarding_back_btn'),
                              onPressed: _submitting
                                  ? null
                                  : () => setState(() {
                                        _step--;
                                        _error = null;
                                      }),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(96, 50),
                                shape: const StadiumBorder(),
                              ),
                              child: const Text('Back'),
                            ),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: AuthGradientPillButton(
                              key: const Key('onboarding_next_btn'),
                              label: _step == 3
                                  ? 'Finish & Track My Bus'
                                  : 'Continue',
                              loadingLabel: 'Saving…',
                              role: UserRole.user,
                              loading: _submitting,
                              onPressed: _nextOrComplete,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Center(
                        child: TextButton(
                          onPressed: _submitting ? null : auth.signOut,
                          child: const Text(
                            'Sign out',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepName() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'Welcome to UniBus! Enter your full name so your university transport office can identify you on the bus roster.',
          style: TextStyle(fontSize: 13.5, color: CampusColors.blueSlate),
        ),
        const SizedBox(height: 14),
        LabeledInputField(
          fieldKey: const Key('onboarding_name_field'),
          label: 'Full name',
          hintText: 'Ahad Khan',
          icon: Icons.person_outline_rounded,
          controller: _nameCtrl,
          textCapitalization: TextCapitalization.words,
        ),
      ],
    );
  }

  Widget _buildStepUniversity(UniBusController unibus) {
    final query = _uniSearchCtrl.text.trim().toLowerCase();
    final orgs = unibus.organizations.where((o) {
      if (query.isEmpty) return true;
      return o.name.toLowerCase().contains(query) ||
          o.city.toLowerCase().contains(query) ||
          o.slug.toLowerCase().contains(query);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        LabeledInputField(
          fieldKey: const Key('onboarding_uni_search_field'),
          label: 'Search university',
          hintText: 'COMSATS Wah, FAST Islamabad…',
          icon: Icons.search_rounded,
          controller: _uniSearchCtrl,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        ...orgs.map((org) {
          final selected = org.id == _selectedOrgId;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              key: Key('onboarding_org_${org.slug}'),
              onTap: () {
                _selectOrg(org, unibus);
                if (org.joinCode != null) {
                  _joinCodeCtrl.text = org.joinCode!;
                }
              },
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: selected
                      ? CampusColors.lavenderVeil
                      : CampusColors.lightSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selected
                        ? CampusColors.amethyst
                        : CampusColors.paleOak,
                    width: selected ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_off_rounded,
                      color: selected
                          ? CampusColors.amethyst
                          : CampusColors.blueSlate,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            org.name,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: CampusColors.spaceIndigo,
                            ),
                          ),
                          Text(
                            '${org.city} • Demo join code: ${org.joinCode ?? 'CUIWAH2026'}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: CampusColors.blueSlate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        LabeledInputField(
          fieldKey: const Key('onboarding_join_code_field'),
          label: 'University Join Code',
          hintText: 'e.g. CUIWAH2026',
          icon: Icons.vpn_key_outlined,
          controller: _joinCodeCtrl,
          textCapitalization: TextCapitalization.characters,
          helperText: 'Issued by your university transport office',
        ),
      ],
    );
  }

  Widget _buildStepBus(UniBusController unibus) {
    final orgId = _selectedOrgId ?? unibus.organizations.first.id;
    final buses = unibus.busesForOrg(orgId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'Select the bus route you ride. You will see ONLY your selected bus and its live stop ETAs. (Bus changes are allowed once every 7 days.)',
          style: TextStyle(fontSize: 12.5, color: CampusColors.blueSlate),
        ),
        const SizedBox(height: 12),
        ...buses.map((bus) {
          final selected = bus.id == _selectedBusId;
          final route = unibus.routeForBus(bus.id);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              key: Key('onboarding_bus_${bus.busNumber}'),
              onTap: () => _selectBus(bus, unibus),
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: selected
                      ? CampusColors.lavenderVeil
                      : CampusColors.lightSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: selected
                        ? CampusColors.amethyst
                        : CampusColors.paleOak,
                    width: selected ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: CampusColors.spaceIndigo,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'BUS ${bus.busNumber}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            route?.name ?? 'Bus ${bus.busNumber}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: CampusColors.spaceIndigo,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Plate: ${bus.numberPlate} • ${route?.stops.length ?? 0} stops',
                            style: const TextStyle(
                              fontSize: 12,
                              color: CampusColors.blueSlate,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: selected
                          ? CampusColors.amethyst
                          : CampusColors.blueSlate,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStepStop(UniBusController unibus) {
    final route =
        _selectedBusId != null ? unibus.routeForBus(_selectedBusId!) : null;
    final stops = route?.stops ?? const <RouteStop>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Text(
          'Pick your regular morning boarding stop. We will highlight your stop ETA at the top of the tracker and alert you when the bus is 1 stop away.',
          style: TextStyle(fontSize: 12.5, color: CampusColors.blueSlate),
        ),
        const SizedBox(height: 12),
        ...stops.map((stop) {
          final selected = stop.id == _selectedStopId;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              key: Key('onboarding_stop_${stop.seq}'),
              onTap: () => setState(() => _selectedStopId = stop.id),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? CampusColors.lavenderVeil
                      : CampusColors.lightSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? CampusColors.amethyst
                        : CampusColors.paleOak,
                    width: selected ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 13,
                      backgroundColor: selected
                          ? CampusColors.amethyst
                          : CampusColors.spaceIndigo.withValues(alpha: 0.14),
                      child: Text(
                        '${stop.seq}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : CampusColors.spaceIndigo,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        stop.name,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: CampusColors.spaceIndigo,
                        ),
                      ),
                    ),
                    Text(
                      '+${stop.offsetMin} min',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: CampusColors.amethyst,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
