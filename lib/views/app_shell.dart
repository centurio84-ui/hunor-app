import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config.dart';
import '../features/event_quiz/device_hash_helper.dart';
import '../features/event_quiz/event_quiz_admin_screen.dart';
import '../features/event_quiz/event_quiz_models.dart';
import '../features/event_quiz/event_quiz_repository.dart';
import '../models/member.dart';
import '../services/app_store.dart';
import '../services/local_notification_service.dart';
import '../theme/hunor_theme.dart';
import 'alerts_page.dart';
import 'availability_dialog.dart';
import 'calendar_page.dart';
import 'chat_page.dart';
import 'excon_dashboard_screen.dart';
import 'excon_screen.dart';
import 'home_page.dart';
import 'news_feed_page.dart';
import 'organization_switcher_view.dart';
import 'participant_evaluation_hub_screen.dart';
import 'profile_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  Timer? _timer;
  Timer? _quizHourlyTimer;
  RealtimeChannel? _quizHourlyChannel;
  final Set<String> _seenQuizHourlyIds = <String>{};
  bool _quizHourlySeeded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await Permission.notification.request();
      } catch (_) {}
      _startAdminQuizHourlyWatcher();
    });
    if (kReleaseMode) {
      _timer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) context.read<AppStore>().syncPendingResponses();
      });
    }
  }

  void _startAdminQuizHourlyWatcher() {
    _quizHourlyTimer = Timer.periodic(
      const Duration(seconds: 55),
      (_) => _pollAdminQuizHourly(),
    );
    Future<void>.delayed(
      const Duration(seconds: 5),
      _pollAdminQuizHourly,
    );
    try {
      _quizHourlyChannel = Supabase.instance.client
          .channel('app_shell_quiz_hourly_leaders')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'quiz_event_hourly_notifications',
            callback: (payload) {
              if (!mounted) return;
              final store = context.read<AppStore>();
              if (!store.isAdmin || store.isGuest) return;
              if (index == 10) return; // EventQuizAdminScreen handles it directly when open
              final rec = payload.newRecord;
              if (rec.isNotEmpty) {
                _deliverAdminQuizHourly(
                  QuizHourlyNotification.fromJson(
                    Map<String, dynamic>.from(rec),
                  ),
                );
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  Future<void> _pollAdminQuizHourly() async {
    if (!mounted) return;
    final store = context.read<AppStore>();
    if (!store.isAdmin || store.isGuest) return;
    if (index == 10) return;
    try {
      final repo = EventQuizRepository(Supabase.instance.client);
      final res = await repo.syncAndFetchHourlyNotifications(forceNow: false);
      if (!_quizHourlySeeded) {
        _quizHourlySeeded = true;
        for (final n in res.recent) {
          _seenQuizHourlyIds.add(n.id);
        }
      }
      for (final emitted in res.newlyEmitted) {
        _deliverAdminQuizHourly(emitted);
      }
    } catch (_) {}
  }

  void _deliverAdminQuizHourly(QuizHourlyNotification notif) {
    if (notif.id.isEmpty || _seenQuizHourlyIds.contains(notif.id)) return;
    _seenQuizHourlyIds.add(notif.id);
    if (!mounted) return;
    context.read<AppStore>().triggerNotificationChime();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 10),
        backgroundColor: const Color(0xFF0F172A),
        content: Text(
          notif.summaryText,
          style: const TextStyle(
            color: Color(0xFFFDE68A),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
    unawaited(
      showBrowserLeaderNotification(
        title: '🏆 Óránkénti Kvíz Ranglista',
        body: notif.summaryText,
      ),
    );
    unawaited(
      LocalNotificationService.instance.showUnreadChatNotification(
        unreadCount: 1,
        title: '🏆 Óránkénti Kvíz Ranglista',
        body: notif.summaryText,
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _quizHourlyTimer?.cancel();
    if (_quizHourlyChannel != null) {
      try {
        Supabase.instance.client.removeChannel(_quizHourlyChannel!);
      } catch (_) {}
    }
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed)context.read<AppStore>().syncPendingResponses();}
  int index = 0;

  int _bottomNavIndex(int pageIndex) {
    switch (pageIndex) {
      case 0:
        return 0; // Főoldal
      case 9:
        return 1; // Chat
      case 1:
        return 2; // Riasztások
      case 2:
        return 3; // Naptár
      case 3:
        return 4; // Hírek
      default:
        return 0;
    }
  }

  int _pageIndexFromNav(int navIndex) {
    switch (navIndex) {
      case 0:
        return 0; // Főoldal
      case 1:
        return 9; // Chat
      case 2:
        return 1; // Riasztások
      case 3:
        return 2; // Naptár
      case 4:
        return 3; // Hírek
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final currentOrg = store.currentOrganization;
    final coin = store.coinBalance;
    final canExcon = store.canAccessExcon;
    final canManageEventQuiz = store.isAuthenticated && !store.isGuest;

    if (!canExcon && (index == 4 || index == 5 || index == 6)) {
      index = 0;
    }
    if (!canManageEventQuiz && index == 10) {
      index = 0;
    }

    final pages = <Widget>[
      const HomePage(),
      const AlertsPage(),
      const CalendarPage(),
      const NewsFeedPage(),
      if (canExcon) const ExconScreen() else const SizedBox.shrink(),
      if (canExcon) const ExconDashboardScreen() else const SizedBox.shrink(),
      if (canExcon) const ParticipantEvaluationHubScreen() else const SizedBox.shrink(),
      const ProfilePage(),
      OrganizationSwitcherView(
        api: store.api,
        onOrganizationChanged: () => store.loadData(),
      ),
      const ChatPage(),
      if (canManageEventQuiz)
        const EventQuizAdminScreen(embedded: true)
      else
        const SizedBox.shrink(),
    ];

    return Scaffold(
      drawer: Drawer(
        backgroundColor: HunorColors.graphite,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: const BoxDecoration(
                color: HunorColors.surface1,
                border: Border(bottom: BorderSide(color: HunorColors.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: HunorColors.surface2,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Image.asset(
                          'assets/images/hunor_badge.png',
                          width: 38,
                          height: 38,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(Icons.shield_outlined, color: Colors.white, size: 28),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              currentOrg?.name ?? 'HUNOR USAR',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                            ),
                            const Text(
                              'Műveleti Rendszer',
                              style: TextStyle(color: HunorColors.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.home_rounded, color: HunorColors.muted),
              title: const Text('Főoldal'),
              selected: index == 0,
              onTap: () {
                Navigator.pop(context);
                setState(() => index = 0);
              },
            ),
            // Szolgálati állapot menüpont
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: HunorColors.surface2,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: switch (store.currentUser?.status) {
                    AvailabilityStatus.available => HunorColors.success.withOpacity(0.4),
                    AvailabilityStatus.sick => HunorColors.red.withOpacity(0.4),
                    AvailabilityStatus.vacation => HunorColors.blue.withOpacity(0.4),
                    AvailabilityStatus.training => HunorColors.exercise.withOpacity(0.4),
                    _ => HunorColors.border,
                  },
                ),
              ),
              child: ListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                leading: Icon(
                  switch (store.currentUser?.status) {
                    AvailabilityStatus.available => Icons.check_circle_rounded,
                    AvailabilityStatus.sick => Icons.medical_services_rounded,
                    AvailabilityStatus.vacation => Icons.beach_access_rounded,
                    AvailabilityStatus.training => Icons.school_rounded,
                    _ => Icons.do_not_disturb_on_rounded,
                  },
                  color: switch (store.currentUser?.status) {
                    AvailabilityStatus.available => HunorColors.success,
                    AvailabilityStatus.sick => HunorColors.red,
                    AvailabilityStatus.vacation => HunorColors.blue,
                    AvailabilityStatus.training => HunorColors.exercise,
                    _ => HunorColors.muted,
                  },
                ),
                title: Text(
                  store.currentUser?.status.shortLabel ?? 'Elérhető',
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                ),
                subtitle: Text(
                  store.currentUser?.statusPeriodFormatted ?? 'Folyamatosan elérhető',
                  style: const TextStyle(fontSize: 11, color: HunorColors.muted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.edit_outlined, size: 18, color: HunorColors.gold),
                onTap: () {
                  Navigator.pop(context);
                  showAvailabilityDialog(context);
                },
              ),
            ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_rounded, color: HunorColors.muted),
              title: const Text('Csapat Chat'),
              trailing: store.unreadChatCount > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: HunorColors.red,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${store.unreadChatCount}',
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    )
                  : null,
              selected: index == 9,
              onTap: () {
                Navigator.pop(context);
                setState(() => index = 9);
              },
            ),
            ListTile(
              leading: const Icon(Icons.warning_amber_rounded, color: HunorColors.muted),
              title: const Text('Riasztások'),
              selected: index == 1,
              onTap: () {
                Navigator.pop(context);
                setState(() => index = 1);
              },
            ),
            ListTile(
              leading: const Icon(Icons.calendar_month_rounded, color: HunorColors.muted),
              title: const Text('Naptár'),
              selected: index == 2,
              onTap: () {
                Navigator.pop(context);
                setState(() => index = 2);
              },
            ),
            ListTile(
              leading: const Icon(Icons.newspaper_rounded, color: HunorColors.muted),
              title: const Text('Hírek'),
              selected: index == 3,
              onTap: () {
                Navigator.pop(context);
                setState(() => index = 3);
              },
            ),
            if (store.canAccessExcon) ...[
              const Divider(color: HunorColors.border),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Text(
                  'ÉRTÉKELÉS & ELEMZÉS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: HunorColors.muted,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.fact_check_outlined, color: HunorColors.red),
                title: const Text('EXCON Értékelő'),
                selected: index == 4,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => index = 4);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_calendar_outlined, color: HunorColors.gold),
                title: const Text('Gyakorlat tervezés'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/planning');
                },
              ),
              ListTile(
                leading: const Icon(Icons.insert_chart_rounded, color: HunorColors.blue),
                title: const Text(
                  'Értékelő Műszerfal',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Élő KPI-k és grafikonok (/dashboard)',
                  style: TextStyle(fontSize: 11, color: HunorColors.muted),
                ),
                selected: index == 5,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => index = 5);
                },
              ),
              ListTile(
                leading: const Icon(Icons.assignment_rounded, color: HunorColors.success),
                title: const Text(
                  'T0 / T1 Űrlapok',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Beavatkozói önértékelés (/t0, /t1)',
                  style: TextStyle(fontSize: 11, color: HunorColors.muted),
                ),
                selected: index == 6,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => index = 6);
                },
              ),
            ],
            if (canManageEventQuiz) ...[
              if (!store.canAccessExcon) const Divider(color: HunorColors.border),
              ListTile(
                leading: const Icon(Icons.qr_code_2_rounded, color: Color(0xFFF59E0B)),
                title: const Text(
                  'Rendezvény kvízek',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'QR plakát, 5 témakör & élő statisztika',
                  style: TextStyle(fontSize: 11, color: HunorColors.muted),
                ),
                selected: index == 10,
                onTap: () {
                  Navigator.pop(context);
                  setState(() => index = 10);
                },
              ),
            ],
            const Divider(color: HunorColors.border),
            ListTile(
              leading: const Icon(Icons.person_rounded, color: HunorColors.muted),
              title: const Text('Profil'),
              selected: index == 7,
              onTap: () {
                Navigator.pop(context);
                setState(() => index = 7);
              },
            ),
            ListTile(
              leading: const Icon(Icons.business_rounded, color: HunorColors.muted),
              title: const Text('Szervezetek'),
              selected: index == 8,
              onTap: () {
                Navigator.pop(context);
                setState(() => index = 8);
              },
            ),
            ListTile(
              leading: const Icon(Icons.privacy_tip_outlined, color: HunorColors.gold),
              title: const Text('Adatkezelési tájékoztató'),
              subtitle: const Text(
                'Privacy Policy (hun01usar.hu/privacy)',
                style: TextStyle(fontSize: 11, color: HunorColors.muted),
              ),
              onTap: () async {
                Navigator.pop(context);
                await launchUrl(
                  Uri.parse(AppConfig.privacyPolicyUrl),
                  mode: LaunchMode.externalApplication,
                );
              },
            ),
          ],
        ),
      ),
      appBar: AppBar(
        titleSpacing: 16,
        title: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => index = 5), // Szervezetválasztó
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: HunorColors.gold,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'HUNOR',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      letterSpacing: 0.8,
                      color: HunorColors.navy,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    currentOrg?.name ?? 'HUNOR USAR',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                ),
                const Icon(Icons.arrow_drop_down, color: HunorColors.gold),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Csapat Chat',
            icon: store.unreadChatCount > 0
                ? Badge.count(
                    count: store.unreadChatCount,
                    backgroundColor: HunorColors.red,
                    child: const Icon(Icons.chat_bubble_rounded),
                  )
                : const Icon(Icons.chat_bubble_outline_rounded),
            onPressed: () => setState(() => index = 9),
          ),
          if (store.isGuest)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: ActionChip(
                avatar: const Icon(Icons.login_rounded, size: 14, color: HunorColors.gold),
                label: const Text('Belépés', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: HunorColors.gold)),
                backgroundColor: HunorColors.navyCard,
                side: BorderSide(color: HunorColors.gold.withOpacity(0.5)),
                onPressed: () => store.signOut(),
              ),
            )
          else if (store.showRescueCoins && coin != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Chip(
                avatar: const Icon(Icons.monetization_on_outlined, size: 16, color: HunorColors.warning),
                label: Text(
                  '${coin.balance} ${coin.unit}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
                backgroundColor: HunorColors.surface2,
                side: BorderSide.none,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
            ),
        ],
      ),
      body: Column(children:[
        if (store.isGuest)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            color: HunorColors.gold.withOpacity(0.12),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.visibility_outlined, size: 14, color: HunorColors.gold),
                SizedBox(width: 6),
                Text(
                  'Vendég előnézet · Teljes hozzáféréshez jelentkezz be',
                  style: TextStyle(color: HunorColors.gold, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        if(store.isStaging) const MaterialBanner(content:Text('STAGING TESZT · fiktív adatok · nincs valódi riasztásküldés'),actions:[SizedBox.shrink()]),
        if(store.errorMessage!=null) Padding(padding:const EdgeInsets.all(8),child:Text(store.errorMessage!,style:const TextStyle(color:HunorColors.warning))),
        if(store.isStaging) Row(mainAxisAlignment:MainAxisAlignment.center,children:[Text('Várakozó válaszok: ${store.pendingResponses.length}'),TextButton(onPressed:store.syncPendingResponses,child:const Text('Szinkronizálás'))]),
        for(final q in store.pendingResponses) ListTile(dense:true,title:Text(q['blocked']==true?'Nem küldhető: ${q['error']}':'Szerveres megerősítésre vár'),trailing:TextButton(onPressed:()=>store.discardPendingResponse(q['key'] as String),child:const Text('Elvetés'))),
        Expanded(child:IndexedStack(index:index,children:pages)),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _bottomNavIndex(index),
        onDestinationSelected: (i) {
          final targetPage = _pageIndexFromNav(i);
          if (targetPage == 9) store.markChatAsRead();
          if (targetPage == 3) store.markNewsAsRead();
          setState(() => index = targetPage);
        },
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Főoldal',
          ),
          NavigationDestination(
            icon: store.unreadChatCount > 0
                ? Badge.count(
                    count: store.unreadChatCount,
                    backgroundColor: HunorColors.red,
                    child: const Icon(Icons.chat_bubble_outline_rounded),
                  )
                : const Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: store.unreadChatCount > 0
                ? Badge.count(
                    count: store.unreadChatCount,
                    backgroundColor: HunorColors.red,
                    child: const Icon(Icons.chat_bubble_rounded),
                  )
                : const Icon(Icons.chat_bubble_rounded),
            label: 'Chat',
          ),
          const NavigationDestination(
            icon: Icon(Icons.warning_amber_outlined),
            selectedIcon: Icon(Icons.warning_amber_rounded),
            label: 'Riasztások',
          ),
          const NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Naptár',
          ),
          NavigationDestination(
            icon: store.unreadNewsCount > 0
                ? Badge.count(
                    count: store.unreadNewsCount,
                    backgroundColor: HunorColors.red,
                    child: const Icon(Icons.newspaper_outlined),
                  )
                : const Icon(Icons.newspaper_outlined),
            selectedIcon: store.unreadNewsCount > 0
                ? Badge.count(
                    count: store.unreadNewsCount,
                    backgroundColor: HunorColors.red,
                    child: const Icon(Icons.newspaper_rounded),
                  )
                : const Icon(Icons.newspaper_rounded),
            label: 'Hírek',
          ),
        ],
      ),
    );
  }
}
