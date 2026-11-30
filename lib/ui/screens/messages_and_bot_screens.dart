import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../core/constants.dart';
import '../../state/controllers.dart';
import '../theme/campus_theme.dart';

// ============================================================================
// 1. Ask Navigator RAG Assistant Sheet (Reachable from BOTH User & Admin Home)
// ============================================================================
class AskNavigatorSheet extends StatefulWidget {
  const AskNavigatorSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => const FractionallySizedBox(
        heightFactor: 0.88,
        child: AskNavigatorSheet(),
      ),
    );
  }

  @override
  State<AskNavigatorSheet> createState() => _AskNavigatorSheetState();
}

class _AskNavigatorSheetState extends State<AskNavigatorSheet> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _escalating = false;

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendQuestion(
    NavigatorChatController botCtrl, [
    String? preset,
  ]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty || botCtrl.sending) return;
    if (preset == null) _inputCtrl.clear();
    _scrollToBottom();
    await botCtrl.ask(text);
    _scrollToBottom();
  }

  Future<void> _handleEscalate(
    BuildContext context,
    NavigatorChatController botCtrl,
    UiPreferencesController prefs,
  ) async {
    setState(() => _escalating = true);
    final err = await botCtrl.escalate();
    if (!context.mounted) return;
    setState(() => _escalating = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            err == null ? CampusColors.success : CampusColors.error,
        content: Text(
          err ??
              prefs.tr(
                'Support thread created! Check the Messages tab for Admin replies.',
                'Support thread ban gaya! Messages tab mein Admin ka jawab dekhein.',
              ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final botCtrl = context.watch<NavigatorChatController>();
    final auth = context.watch<AuthController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      child: Column(
        children: <Widget>[
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 6,
            decoration: BoxDecoration(
              color: CampusColors.paleOak,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: CampusColors.primaryCtaGradient,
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
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              AppTerms.askNavigator,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          if (auth.isAdmin) ...<Widget>[
                            const SizedBox(width: 8),
                            const AdminBadgeChip(),
                          ],
                        ],
                      ),
                      Text(
                        prefs.tr(
                          'AI Campus Guide · Grounded in official docs',
                          'AI Campus Guide · Official guide se jawab',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Clear chat',
                  onPressed: () => botCtrl.clear(),
                  icon: const Icon(Icons.refresh_rounded, size: 20),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 22),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Suggested question chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: AppTerms.suggestedQuestions.map((q) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    backgroundColor: isDark
                        ? CampusColors.darkSurfaceCard
                        : CampusColors.lavenderVeil,
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    label: Text(
                      q,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? CampusColors.darkOnSurface
                            : CampusColors.spaceIndigo,
                      ),
                    ),
                    onPressed: () => _sendQuestion(botCtrl, q),
                  ),
                );
              }).toList(),
            ),
          ),

          // Chat messages list
          Expanded(
            child: ListView.separated(
              controller: _scrollCtrl,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              itemCount: botCtrl.messages.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, index) {
                final msg = botCtrl.messages[index];
                if (!msg.fromBot) {
                  // User bubble (right)
                  return Align(
                    alignment: Alignment.centerRight,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 310),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: const BoxDecoration(
                          color: CampusColors.amethyst,
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(20),
                            topRight: Radius.circular(20),
                            bottomLeft: Radius.circular(20),
                            bottomRight: Radius.circular(6),
                          ),
                        ),
                        child: Text(
                          msg.text,
                          style: const TextStyle(
                            fontSize: 14,
                            color: CampusColors.onAmethyst,
                          ),
                        ),
                      ),
                    ),
                  );
                }

                // Bot bubble (left)
                return Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 340),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardTheme.color,
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(20),
                          topRight: Radius.circular(20),
                          bottomRight: Radius.circular(20),
                          bottomLeft: Radius.circular(6),
                        ),
                        boxShadow: CampusColors.cardShadow(isDark: isDark),
                      ),
                      child: msg.pending
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: CampusColors.amethyst,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  prefs.tr(
                                    'Navigator is thinking...',
                                    'Navigator soch raha hai...',
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: CampusColors.blueSlate,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                MarkdownBody(
                                  data: msg.text,
                                  styleSheet: MarkdownStyleSheet.fromTheme(
                                    Theme.of(context),
                                  ).copyWith(
                                    p: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ),
                                if (msg.sources.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: msg.sources.map((src) {
                                      return Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: CampusColors.lavenderVeil,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            const Icon(
                                              Icons.menu_book_rounded,
                                              size: 12,
                                              color: CampusColors.amethyst,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              src,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: CampusColors.spaceIndigo,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                                if (msg.suggestEscalation) ...<Widget>[
                                  const SizedBox(height: 10),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton.tonalIcon(
                                      onPressed: _escalating
                                          ? null
                                          : () => _handleEscalate(
                                                context,
                                                botCtrl,
                                                prefs,
                                              ),
                                      icon: const Icon(
                                        Icons.support_agent_rounded,
                                        size: 18,
                                      ),
                                      label: Text(
                                        auth.isAdmin
                                            ? 'Contact Platform Support'
                                            : AppTerms.contactAdmin,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Bottom Contact Admin bar + Question input
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              MediaQuery.of(context).viewInsets.bottom + 12,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color,
              border: Border(
                top: BorderSide(
                  color: CampusColors.paleOak.withValues(alpha: 0.5),
                ),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _inputCtrl,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendQuestion(botCtrl),
                        decoration: InputDecoration(
                          hintText: prefs.tr(
                            'Ask how the app works...',
                            'App ke baray mein sawaal poochein...',
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: const BorderSide(
                              color: CampusColors.lightOutline,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: botCtrl.sending
                          ? null
                          : () => _sendQuestion(botCtrl),
                      style: IconButton.styleFrom(
                        backgroundColor: CampusColors.amethyst,
                        foregroundColor: CampusColors.onAmethyst,
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _escalating
                        ? null
                        : () => _handleEscalate(context, botCtrl, prefs),
                    icon: const Icon(
                      Icons.support_agent_rounded,
                      size: 16,
                      color: CampusColors.amethyst,
                    ),
                    label: Text(
                      auth.isAdmin
                          ? 'Contact Platform Support (Escalate to Support)'
                          : '${AppTerms.contactAdmin} (Escalate to Messages)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CampusColors.amethyst,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 2. Messages Inbox Tab (`13_messages_user` & `26_admin_messages_inbox`)
// ============================================================================
class MessagesInboxTab extends StatefulWidget {
  const MessagesInboxTab({super.key});

  @override
  State<MessagesInboxTab> createState() => _MessagesInboxTabState();
}

class _MessagesInboxTabState extends State<MessagesInboxTab> {
  String _filter = 'all'; // 'all' | 'open' | 'resolved'

  void _showNewMessageModal(
    BuildContext context,
    SupportController supportCtrl,
    UiPreferencesController prefs,
  ) {
    final auth = context.read<AuthController>();
    final isAdmin = auth.isAdmin;
    final subjectCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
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
        String? errorMsg;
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
                    Text(
                      isAdmin
                          ? prefs.tr(
                              'Contact UniBus Platform Support',
                              'Platform Support se rabta karein',
                            )
                          : prefs.tr(
                              AppTerms.contactAdmin,
                              'Admin se rabta karein',
                            ),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isAdmin
                          ? prefs.tr(
                              'Contact our technical support team ($kSupportEmail) for university fleet, driver provisioning, or billing support.',
                              'Platform support team se rabta karein.',
                            )
                          : prefs.tr(
                              'Message your University Transport Admin about bus routes, stops, or schedule updates.',
                              'Bus route, stop ya schedule ke baray mein Admin se poochein.',
                            ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    if (errorMsg != null) ...<Widget>[
                      Text(
                        errorMsg!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: CampusColors.error,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextFormField(
                      controller: subjectCtrl,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty)
                              ? 'Please enter a subject'
                              : null,
                      decoration: InputDecoration(
                        labelText: prefs.tr('Subject', 'Unwaan (Subject)'),
                        hintText: isAdmin
                            ? 'e.g. Fleet / Driver Provisioning Support'
                            : 'e.g. Bus 12 Stop Schedule Question',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: bodyCtrl,
                      maxLines: 4,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty)
                              ? 'Please enter your message'
                              : null,
                      decoration: InputDecoration(
                        labelText: prefs.tr('Message', 'Paigham'),
                        hintText: isAdmin
                            ? 'Write your message for UniBus Platform Support...'
                            : 'Write your question for the Transport Admin...',
                      ),
                    ),
                    const SizedBox(height: 18),
                    GradientPillButton(
                      label: isAdmin
                          ? prefs.tr(
                              'Send to Platform Support',
                              'Support ko Paigham Bhejein',
                            )
                          : prefs.tr('Send Message', 'Paigham Bhejein'),
                      icon: Icons.send_rounded,
                      busy: saving,
                      onPressed: () async {
                        if (!(formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        setModalState(() {
                          saving = true;
                          errorMsg = null;
                        });
                        final err = await supportCtrl.createThread(
                          subjectCtrl.text,
                          bodyCtrl.text,
                        );
                        if (!ctx.mounted) return;
                        if (err != null) {
                          setModalState(() {
                            saving = false;
                            errorMsg = err;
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

  @override
  Widget build(BuildContext context) {
    final supportCtrl = context.watch<SupportController>();
    final auth = context.watch<AuthController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filtered = supportCtrl.threads.where((t) {
      if (_filter == 'open') return t.status == ThreadStatus.open;
      if (_filter == 'resolved') return t.status == ThreadStatus.resolved;
      return true;
    }).toList();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (auth.isAdmin) ...<Widget>[
                        const AdminBadgeChip(),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        prefs.tr(AppTerms.messages, 'Paighamat'),
                        style: Theme.of(context).textTheme.displayLarge,
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _HeaderActionChip(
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
                      onPressed: () => _showNewMessageModal(
                        context,
                        supportCtrl,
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
                      icon: const Icon(Icons.edit_rounded, size: 16),
                      label: Text(prefs.tr('New', 'Naya')),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Role-Aware Direct Contact Bar:
          // - Admin: Contact Platform Support (Email, WhatsApp, Call)
          // - Student: Contact Transport Admin AND Assigned Bus Driver (Call, WhatsApp, Message)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Builder(
              builder: (ctx) {
                final unibus = ctx.watch<UniBusController>();
                if (auth.isAdmin) {
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CampusColors.lavenderVeil.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'UniBus Platform Support (For University Admins)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: CampusColors.spaceIndigo,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: <Widget>[
                            ActionChip(
                              avatar: const Icon(Icons.email_outlined, size: 16),
                              label: const Text('Email Support'),
                              onPressed: () => launchUrl(
                                Uri.parse(
                                  'mailto:$kSupportEmail?subject=${Uri.encodeComponent("UniBus Admin Support - ${auth.currentUniversity.name}")}',
                                ),
                              ),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.chat_rounded, size: 16),
                              label: const Text('WhatsApp Support'),
                              onPressed: () => launchUrl(
                                Uri.parse(
                                  'https://wa.me/$kSupportWhatsApp?text=${Uri.encodeComponent("Hello UniBus Platform Support, Admin of ${auth.currentUniversity.name} here.")}',
                                ),
                                mode: LaunchMode.externalApplication,
                              ),
                            ),
                            ActionChip(
                              avatar: const Icon(Icons.call_rounded, size: 16),
                              label: const Text('Call Support'),
                              onPressed: () =>
                                  launchUrl(Uri.parse('tel:$kSupportPhone')),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }

                final studentBus = auth.user != null
                    ? (unibus.busForStudent(auth.user!) ??
                        unibus.busesForOrg(auth.currentUniversityId).firstOrNull)
                    : null;
                final driverPhone =
                    studentBus?.assignedDriverPhone ?? '+923005112233';
                final driverName =
                    studentBus?.assignedDriverName ?? 'Bus Driver';

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: CampusColors.lavenderVeil.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Quick Contact • Transport Admin & $driverName (Bus ${studentBus?.busNumber ?? "12"})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: CampusColors.spaceIndigo,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          ActionChip(
                            avatar: const Icon(Icons.call_rounded, size: 16),
                            label: const Text('Call Driver'),
                            onPressed: () =>
                                launchUrl(Uri.parse('tel:$driverPhone')),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.chat_rounded, size: 16),
                            label: const Text('WhatsApp Driver'),
                            onPressed: () {
                              final digits = driverPhone.replaceAll(
                                RegExp(r'[^0-9]'),
                                '',
                              );
                              launchUrl(
                                Uri.parse(
                                  'https://wa.me/$digits?text=${Uri.encodeComponent("Assalam o Alaikum, Student on Bus ${studentBus?.busNumber ?? "12"} here.")}',
                                ),
                                mode: LaunchMode.externalApplication,
                              );
                            },
                          ),
                          ActionChip(
                            avatar: const Icon(
                              Icons.support_agent_rounded,
                              size: 16,
                            ),
                            label: const Text('Message Transport Admin'),
                            onPressed: () => _showNewMessageModal(
                              context,
                              supportCtrl,
                              prefs,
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

          // Filter chips (`26_admin_messages_inbox`)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                ChoiceChip(
                  label: Text(prefs.tr('All', 'Tamam')),
                  selected: _filter == 'all',
                  selectedColor: CampusColors.lilac,
                  onSelected: (_) => setState(() => _filter = 'all'),
                ),
                ChoiceChip(
                  label: Text(prefs.tr('Open', 'Khula')),
                  selected: _filter == 'open',
                  selectedColor: CampusColors.lilac,
                  onSelected: (_) => setState(() => _filter = 'open'),
                ),
                ChoiceChip(
                  label: Text(prefs.tr('Resolved', 'Hal Shuda')),
                  selected: _filter == 'resolved',
                  selectedColor: CampusColors.lilac,
                  onSelected: (_) => setState(() => _filter = 'resolved'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          Expanded(
            child: filtered.isEmpty
                ? Center(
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
                              Icons.mark_chat_unread_outlined,
                              size: 36,
                              color: CampusColors.amethyst,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            prefs.tr(
                              'No message threads yet',
                              'Abhi koi paigham nahi hai',
                            ),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            auth.isAdmin
                                ? prefs.tr(
                                    'Need technical or fleet provisioning help? Contact UniBus Platform Support ($kSupportEmail) or reply to student threads here.',
                                    'Platform Support se rabta karein ya talaba ke paighamat dekhein.',
                                  )
                                : prefs.tr(
                                    'Need help with your bus route, boarding stop, or schedule? Message your University Transport Admin or contact your bus driver above.',
                                    'Bus route ya stop ke baray mein Admin ya Driver se rabta karein.',
                                  ),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 16),
                          GradientPillButton(
                            label: auth.isAdmin
                                ? prefs.tr(
                                    'Contact Platform Support',
                                    'Platform Support se rabta karein',
                                  )
                                : prefs.tr(
                                    AppTerms.contactAdmin,
                                    'Admin se rabta karein',
                                  ),
                            icon: Icons.support_agent_rounded,
                            onPressed: () => _showNewMessageModal(
                              context,
                              supportCtrl,
                              prefs,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: supportCtrl.refresh,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 120),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final thread = filtered[index];
                        final timeFormatted = DateFormat('h:mm a').format(
                          thread.lastMessageAt,
                        );
                        final isResolved =
                            thread.status == ThreadStatus.resolved;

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
                                    builder: (_) => MessageThreadScreen(
                                      thread: thread,
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        if (thread.unreadCount > 0) ...<Widget>[
                                          Container(
                                            width: 10,
                                            height: 10,
                                            decoration: const BoxDecoration(
                                              color: CampusColors.error,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                        ],
                                        Expanded(
                                          child: Text(
                                            thread.subject,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          timeFormatted,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall,
                                        ),
                                      ],
                                    ),
                                    if (auth.isAdmin) ...<Widget>[
                                      const SizedBox(height: 2),
                                      Text(
                                        'Student: ${thread.userName}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: CampusColors.amethyst,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Text(
                                      thread.lastPreview ??
                                          'Tap to view conversation',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: CampusColors.blueSlate,
                                          ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: <Widget>[
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isResolved
                                                ? CampusColors.success
                                                : CampusColors.lavenderVeil,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            isResolved
                                                ? prefs.tr(
                                                    'Resolved',
                                                    'Hal Shuda',
                                                  )
                                                : prefs.tr('Open', 'Khula'),
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: isResolved
                                                  ? CampusColors.onSuccess
                                                  : CampusColors.spaceIndigo,
                                            ),
                                          ),
                                        ),
                                        if (thread.unreadCount > 0)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: CampusColors.error,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              '${thread.unreadCount} new',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: CampusColors.onError,
                                              ),
                                            ),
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
                  ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 3. Message Thread Screen (`15_message_thread_user` & `27_admin_message_thread`)
// ============================================================================
class MessageThreadScreen extends StatefulWidget {
  final SupportThread thread;

  const MessageThreadScreen({
    super.key,
    required this.thread,
  });

  @override
  State<MessageThreadScreen> createState() => _MessageThreadScreenState();
}

class _MessageThreadScreenState extends State<MessageThreadScreen> {
  final TextEditingController _replyCtrl = TextEditingController();
  late final SupportController _supportCtrl;

  @override
  void initState() {
    super.initState();
    _supportCtrl = context.read<SupportController>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _supportCtrl.openThread(widget.thread.id);
    });
  }

  @override
  void dispose() {
    _supportCtrl.closeThread();
    _replyCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendReply(SupportController ctrl) async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) return;
    _replyCtrl.clear();
    await ctrl.send(widget.thread.id, text);
  }

  @override
  Widget build(BuildContext context) {
    final supportCtrl = context.watch<SupportController>();
    final auth = context.watch<AuthController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final liveThread = supportCtrl.threads
            .where((t) => t.id == widget.thread.id)
            .firstOrNull ??
        widget.thread;
    final messages = supportCtrl.messagesOf(widget.thread.id);
    final isResolved = liveThread.status == ThreadStatus.resolved;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).cardTheme.color,
        elevation: 0,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            style: IconButton.styleFrom(
              backgroundColor: CampusColors.lavenderVeil,
            ),
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: CampusColors.spaceIndigo,
              size: 20,
            ),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              liveThread.subject,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (auth.isAdmin)
              Text(
                liveThread.userName,
                style: const TextStyle(
                  fontSize: 12,
                  color: CampusColors.blueSlate,
                ),
              ),
          ],
        ),
        actions: <Widget>[
          if (auth.isAdmin)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton.icon(
                onPressed: () {
                  supportCtrl.setStatus(
                    liveThread.id,
                    isResolved ? ThreadStatus.open : ThreadStatus.resolved,
                  );
                },
                style: TextButton.styleFrom(
                  backgroundColor: isResolved
                      ? CampusColors.lavenderVeil
                      : CampusColors.success,
                  foregroundColor: isResolved
                      ? CampusColors.spaceIndigo
                      : CampusColors.onSuccess,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                icon: Icon(
                  isResolved
                      ? Icons.replay_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 16,
                ),
                label: Text(
                  isResolved
                      ? prefs.tr('Reopen', 'Dobara Kholein')
                      : prefs.tr('Resolve', 'Hal Karein'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isResolved
                        ? CampusColors.success
                        : CampusColors.lavenderVeil,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isResolved
                        ? prefs.tr('Resolved', 'Hal Shuda')
                        : prefs.tr('Open', 'Khula'),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isResolved
                          ? CampusColors.onSuccess
                          : CampusColors.spaceIndigo,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: messages.length,
              separatorBuilder: (_, _) => const SizedBox(height: 16),
              itemBuilder: (_, index) {
                final msg = messages[index];
                final isMine = auth.isAdmin ? msg.fromAdmin : !msg.fromAdmin;
                final timeStr = DateFormat('h:mm a').format(msg.createdAt);

                return Align(
                  alignment:
                      isMine ? Alignment.centerRight : Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 310),
                    child: Column(
                      crossAxisAlignment: isMine
                          ? CrossAxisAlignment.end
                          : CrossAxisAlignment.start,
                      children: <Widget>[
                        if (msg.fromAdmin && !isMine) ...<Widget>[
                          const AdminBadgeChip(),
                          const SizedBox(height: 4),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isMine
                                ? CampusColors.amethyst
                                : Theme.of(context).cardTheme.color,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(20),
                              topRight: const Radius.circular(20),
                              bottomLeft: Radius.circular(isMine ? 20 : 4),
                              bottomRight: Radius.circular(isMine ? 4 : 20),
                            ),
                            boxShadow: CampusColors.cardShadow(isDark: isDark),
                          ),
                          child: Text(
                            msg.body,
                            style: TextStyle(
                              fontSize: 14,
                              color: isMine
                                  ? CampusColors.onAmethyst
                                  : (isDark
                                      ? CampusColors.darkOnSurface
                                      : CampusColors.spaceIndigo),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              '$timeStr${isMine ? (msg.read ? " · Read" : " · Sent") : ""}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: CampusColors.blueSlate,
                              ),
                            ),
                            if (msg.failed) ...<Widget>[
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => supportCtrl.send(
                                  widget.thread.id,
                                  msg.body,
                                ),
                                child: const Text(
                                  'Failed · Tap to retry',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: CampusColors.error,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // Reply Input Footer (`15_message_thread_user`)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            decoration: BoxDecoration(
              color: Theme.of(context).cardTheme.color,
              border: Border(
                top: BorderSide(
                  color: CampusColors.paleOak.withValues(alpha: 0.5),
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _replyCtrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendReply(supportCtrl),
                      decoration: InputDecoration(
                        hintText: prefs.tr(
                          'Write a reply…',
                          'Jawab likhein…',
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: const BorderSide(
                            color: CampusColors.lightOutline,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    onPressed: () => _sendReply(supportCtrl),
                    style: IconButton.styleFrom(
                      backgroundColor: CampusColors.amethyst,
                      foregroundColor: CampusColors.onAmethyst,
                      minimumSize: const Size(48, 48),
                    ),
                    icon: const Icon(Icons.send_rounded, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 4. Profile Tab (`16_profile_user` & `28_admin_profile`)
// ============================================================================
class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  String _initialsFor(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'CN';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    AuthController auth,
    UiPreferencesController prefs,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(prefs.tr('Sign out?', 'Sign out karein?')),
        content: Text(
          prefs.tr(
            'Are you sure you want to sign out of Campus Navigator?',
            'Kya aap waqai Campus Navigator se sign out karna chahte hain?',
          ),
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
            child: Text(prefs.tr('Sign out', 'Sign out')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await auth.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final prefs = context.watch<UiPreferencesController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = auth.user;
    final name = user?.fullName ?? 'Campus User';
    final email = user?.email ?? 'student@campus.edu';

    return ListView(
      padding: const EdgeInsets.only(bottom: 120),
      children: <Widget>[
        WaveGradientHeader(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          child: Column(
            children: <Widget>[
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  shape: BoxShape.circle,
                  boxShadow: CampusColors.cardShadow(isDark: isDark),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initialsFor(name),
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    color: CampusColors.amethyst,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                email,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  if (auth.isAdmin)
                    const AdminBadgeChip()
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: CampusColors.lightSurfaceCard,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        auth.isVisitor ? 'Visitor' : 'User',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CampusColors.amethyst,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: CampusColors.lightSurfaceCard
                          .withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      auth.currentUniversity.name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CampusColors.spaceIndigo,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Column(
            children: <Widget>[
              // Settings Card
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: CampusColors.cardShadow(isDark: isDark),
                ),
                child: Column(
                  children: <Widget>[
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.dark_mode_rounded,
                        color: CampusColors.amethyst,
                      ),
                      title: Text(
                        prefs.tr(
                          'Dark Mode',
                          'Dark Mode (Raat ka Rang)',
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      value: prefs.isDark,
                      activeThumbColor: CampusColors.amethyst,
                      onChanged: (v) => prefs.toggleDarkMode(v),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      secondary: const Icon(
                        Icons.translate_rounded,
                        color: CampusColors.amethyst,
                      ),
                      title: Text(
                        prefs.tr('Roman Urdu', 'Roman Urdu (Zaban)'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      value: prefs.isRomanUrdu,
                      activeThumbColor: CampusColors.amethyst,
                      onChanged: (v) => prefs.toggleRomanUrdu(v),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.account_balance_rounded,
                        color: CampusColors.amethyst,
                      ),
                      title: Text(
                        prefs.tr('University Campus', 'University Campus'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        auth.isAdmin
                            ? '${auth.currentUniversity.name} (Locked to Admin role)'
                            : auth.currentUniversity.name,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      trailing: auth.isAdmin
                          ? const Icon(
                              Icons.lock_outline_rounded,
                              size: 18,
                              color: CampusColors.blueSlate,
                            )
                          : PopupMenuButton<String>(
                              onSelected: (uniId) =>
                                  auth.selectUniversity(uniId),
                              itemBuilder: (_) => auth.universities
                                  .map(
                                    (u) => PopupMenuItem<String>(
                                      value: u.id,
                                      child: Text(u.name),
                                    ),
                                  )
                                  .toList(),
                              child: const Icon(Icons.swap_horiz_rounded),
                            ),
                    ),
                    const Divider(height: 1),
                    if (auth.isAdmin) ...<Widget>[
                      ListTile(
                        leading: const Icon(
                          Icons.support_agent_rounded,
                          color: CampusColors.amethyst,
                        ),
                        title: Text(
                          prefs.tr(
                            'Contact UniBus Platform Support',
                            'Platform Support se rabta karein',
                          ),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        subtitle: const Text(kSupportEmail),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => launchUrl(
                          Uri.parse(
                            'mailto:$kSupportEmail?subject=${Uri.encodeComponent("UniBus Admin Support - ${auth.currentUniversity.name}")}',
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                    ListTile(
                      leading: const Icon(
                        Icons.auto_awesome_rounded,
                        color: CampusColors.amethyst,
                      ),
                      title: Text(
                        AppTerms.askNavigator,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => AskNavigatorSheet.show(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Sign out button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _confirmSignOut(context, auth, prefs),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: CampusColors.error,
                    side: const BorderSide(
                      color: CampusColors.error,
                      width: 1.4,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 20),
                  label: Text(
                    prefs.tr('Sign out', 'Sign out karein'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeaderActionChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _HeaderActionChip({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardTheme.color,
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
