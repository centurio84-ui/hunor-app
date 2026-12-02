import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/supabase_rescue_platform_api.dart';
import '../../models/member.dart';
import '../../services/app_store.dart';
import '../event_quiz/event_quiz_admin_screen.dart';
import 'container_3d_planner_tab.dart';
import 'planning_board.dart';
import 'planning_injects_board.dart';
import 'planning_models.dart';
import 'planning_obstacles_board.dart';
import 'planning_real_timeline.dart';
import 'planning_repository.dart';
import 'planning_timeline_planner.dart';
import 'planning_victims_board.dart';

enum _PlanningTab {
  board,
  obstacles,
  victims,
  injects,
  timeline,
  realTimeline,
  container3d,
}

class ExercisePlanningScreen extends StatelessWidget {
  const ExercisePlanningScreen({super.key, this.onReturnToPortal});

  final VoidCallback? onReturnToPortal;

  void _openEventQuizzes(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EventQuizAdminScreen(
          onReturnToPortal: onReturnToPortal,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final api = store.api;
    final organizationId = store.currentOrganization?.id;
    final showQuizzesButton = store.isAuthenticated && !store.isGuest;

    if (store.initialized &&
        store.isAuthenticated &&
        api is SupabaseRescuePlatformApi &&
        organizationId != null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        body: SafeArea(
          bottom: false,
          child: _PlanningWorkspace(
            key: ValueKey((api.client, organizationId, api.currentUserId)),
            repository: PlanningRepository(
              api.client,
              organizationId: organizationId,
            ),
            isAdmin: store.isAdmin,
            canCreateExercises: store.isAdmin || store.canAccessExcon,
            currentUserId: api.currentUserId,
            members: store.members,
            onReturnToPortal: onReturnToPortal,
            onOpenEventQuizzes:
                showQuizzesButton ? () => _openEventQuizzes(context) : null,
          ),
        ),
      );
    }

    final Widget body;
    if (!store.initialized) {
      body = const Center(child: CircularProgressIndicator());
    } else if (!store.isAuthenticated && onReturnToPortal != null) {
      body = Center(
        child: TextButton(
          onPressed: onReturnToPortal,
          child: const Text('Bejelentkezés a csapatportálon'),
        ),
      );
    } else if (!store.isAuthenticated) {
      body = const Center(child: Text('Nincs jogosultságod a tervezéshez.'));
    } else {
      body = const Center(child: Text('A tervezés jelenleg nem érhető el.'));
    }

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(50),
        child: AppBar(
          toolbarHeight: 50,
          backgroundColor: const Color(0xFF0F172A),
          title: const Text(
            'Gyakorlat tervezés',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          leading: onReturnToPortal == null
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back, size: 20),
                  tooltip: 'Vissza a csapatportálra',
                  onPressed: onReturnToPortal,
                ),
          actions: [
            if (showQuizzesButton)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton.icon(
                  onPressed: () => _openEventQuizzes(context),
                  icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                  label: const Text('Rendezvény kvízek'),
                ),
              ),
          ],
        ),
      ),
      body: body,
    );
  }
}

class _PlanningWorkspace extends StatefulWidget {
  const _PlanningWorkspace({
    super.key,
    required this.repository,
    required this.isAdmin,
    required this.canCreateExercises,
    required this.currentUserId,
    required this.members,
    this.onReturnToPortal,
    this.onOpenEventQuizzes,
  });

  final PlanningRepository repository;
  final bool isAdmin;
  final bool canCreateExercises;
  final String? currentUserId;
  final List<Member> members;
  final VoidCallback? onReturnToPortal;
  final VoidCallback? onOpenEventQuizzes;

  @override
  State<_PlanningWorkspace> createState() => _PlanningWorkspaceState();
}

class _PlanningWorkspaceState extends State<_PlanningWorkspace> {
  late Future<List<Exercise>> _exercises;
  String? _selectedId;
  bool _creating = false;
  bool _savingBoard = false;
  _PlanningTab _activeTab = _PlanningTab.container3d;
  PlannerTimelineJumpRequest? _pendingTimelineJump;
  Planner3DFocusTarget? _pending3DFocus;

  void _handleOpenInTimeline(PlannerTimelineJumpRequest req) {
    if (_selectedId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Válassz ki egy gyakorlatot a felső sávban az idővonal megnyitásához!',
          ),
        ),
      );
      return;
    }
    setState(() {
      _pendingTimelineJump = req;
      _activeTab = _PlanningTab.timeline;
    });
  }

  void _handleFocusIn3D(Planner3DFocusTarget target) {
    setState(() {
      _pending3DFocus = target;
      _activeTab = _PlanningTab.container3d;
    });
  }

  @override
  void initState() {
    super.initState();
    _exercises = widget.repository.listExercises();
  }

  String _tabLabel(_PlanningTab tab) => switch (tab) {
        _PlanningTab.board => '1. Tervezőasztal & Pályák',
        _PlanningTab.obstacles => '2. Akadályok',
        _PlanningTab.victims => '3. Sérültek felvétele',
        _PlanningTab.injects => '4. Injektek',
        _PlanningTab.timeline => '5. Idővonal tervezés',
        _PlanningTab.realTimeline => '6. Valós idővonal',
        _PlanningTab.container3d => '3D Konténerváz tervező',
      };

  IconData _tabIcon(_PlanningTab tab) => switch (tab) {
        _PlanningTab.board => Icons.dashboard_customize_outlined,
        _PlanningTab.obstacles => Icons.construction_rounded,
        _PlanningTab.victims => Icons.medical_services_outlined,
        _PlanningTab.injects => Icons.bolt_rounded,
        _PlanningTab.timeline => Icons.schedule_rounded,
        _PlanningTab.realTimeline => Icons.play_circle_outline_rounded,
        _PlanningTab.container3d => Icons.view_in_ar_rounded,
      };

  Future<void> _createExercise(List<Exercise> exercises) async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const _NewExerciseDialog(),
    );
    if (!mounted || title == null) return;

    setState(() => _creating = true);
    try {
      final exercise = await widget.repository.createExercise(title);
      if (!mounted) return;
      setState(() {
        _exercises = Future.value([exercise, ...exercises]);
        _selectedId = exercise.id;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A gyakorlat létrehozása nem sikerült.')),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _managePlanners(Exercise exercise) async {
    final currentIds =
        await widget.repository.fetchExercisePlanners(exercise.id);
    if (!mounted) return;
    final nextIds = await showDialog<Set<String>>(
      context: context,
      builder: (_) => _ExercisePlannersDialog(
        exerciseTitle: exercise.title,
        members: widget.members,
        initialSelected: currentIds,
      ),
    );
    if (!mounted || nextIds == null) return;
    setState(() => _creating = true);
    try {
      await widget.repository.setExercisePlanners(
        exerciseId: exercise.id,
        previousIds: currentIds,
        nextIds: nextIds,
        assignedBy: widget.currentUserId,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'EXCON hozzáférések mentve (${nextIds.length} kijelölt tag).',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Az EXCON hozzáférések mentése nem sikerült.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Widget _buildCompactTopBar(
    BuildContext context, {
    required List<Exercise> exercises,
    required Exercise? selectedExercise,
  }) {
    final availableTabs = <_PlanningTab>[
      _PlanningTab.container3d,
      if (_selectedId != null) ...[
        _PlanningTab.board,
        _PlanningTab.obstacles,
        _PlanningTab.victims,
        _PlanningTab.injects,
        _PlanningTab.timeline,
        _PlanningTab.realTimeline,
      ],
    ];
    final effectiveTab =
        availableTabs.contains(_activeTab) ? _activeTab : _PlanningTab.container3d;

    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: Color(0xFF0F172A), // slate-900
        border: Border(
          bottom: BorderSide(color: Color(0x1AFFFFFF), width: 1),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < 860;
          final isVeryNarrow = constraints.maxWidth < 620;

          return Row(
            children: [
              // BAL OLDAL: Vissza gomb (←), modul cím (Gyakorlat tervezés),
              // gyakorlatválasztó <select> (max-width: 260px) és + Új gyakorlat gomb
              if (widget.onReturnToPortal != null) ...[
                SizedBox(
                  width: 32,
                  height: 32,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      size: 18,
                      color: Color(0xFFE2E8F0),
                    ),
                    tooltip: 'Vissza a csapatportálra',
                    onPressed: widget.onReturnToPortal,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (!isVeryNarrow) ...[
                const Text(
                  'Gyakorlat tervezés',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 1,
                  height: 20,
                  color: const Color(0x1FFFFFFF),
                ),
                const SizedBox(width: 12),
              ],

              // Gyakorlatválasztó dropdown (max-width: 260px)
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 260),
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B), // slate-800
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0x1AFFFFFF),
                        width: 1,
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        isDense: true,
                        dropdownColor: const Color(0xFF1E293B),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: Color(0xFF94A3B8),
                        ),
                        value: _selectedId,
                        hint: const Text(
                          'Gyakorlat kiválasztása...',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF94A3B8),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                        items: [
                          for (final exercise in exercises)
                            DropdownMenuItem<String>(
                              value: exercise.id,
                              child: Text(
                                exercise.title,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged:
                            _creating || _savingBoard || exercises.isEmpty
                                ? null
                                : (id) {
                                    if (id != null) {
                                      setState(() => _selectedId = id);
                                    }
                                  },
                      ),
                    ),
                  ),
                ),
              ),

              if (widget.canCreateExercises) ...[
                const SizedBox(width: 8),
                SizedBox(
                  height: 34,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xFF059669), // emerald-600
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 8 : 11,
                      ),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _creating || _savingBoard
                        ? null
                        : () => _createExercise(exercises),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: Text(
                      isCompact ? 'Új' : 'Új gyakorlat',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],

              if (widget.isAdmin && selectedExercise != null) ...[
                const SizedBox(width: 6),
                SizedBox(
                  width: 34,
                  height: 34,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: 'EXCON hozzáférés kezelése',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF1E293B),
                      side: const BorderSide(color: Color(0x1AFFFFFF)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: _creating || _savingBoard
                        ? null
                        : () => _managePlanners(selectedExercise),
                    icon: const Icon(
                      Icons.group_add_outlined,
                      size: 16,
                      color: Color(0xFFCBD5E1),
                    ),
                  ),
                ),
              ],

              const Spacer(),

              // JOBB OLDAL: Rendezvény kvízek gomb és kompakt nézetváltó (3D Konténerváz tervező)
              if (widget.onOpenEventQuizzes != null) ...[
                SizedBox(
                  height: 34,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE2E8F0),
                      backgroundColor: const Color(0xFF1E293B),
                      side: const BorderSide(color: Color(0x1AFFFFFF)),
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompact ? 8 : 11,
                      ),
                      minimumSize: Size.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: widget.onOpenEventQuizzes,
                    icon: const Icon(
                      Icons.qr_code_2_rounded,
                      size: 16,
                      color: Color(0xFFF59E0B),
                    ),
                    label: Text(
                      isCompact ? 'Kvízek' : 'Rendezvény kvízek',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],

              // Kompakt nézetváltó
              PopupMenuButton<_PlanningTab>(
                tooltip: 'Tervező nézet váltása',
                enabled: !_savingBoard && !_creating,
                color: const Color(0xFF1E293B),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: Color(0x26FFFFFF)),
                ),
                offset: const Offset(0, 38),
                onSelected: (tab) => setState(() => _activeTab = tab),
                itemBuilder: (context) => [
                  for (final tab in availableTabs)
                    PopupMenuItem<_PlanningTab>(
                      value: tab,
                      height: 38,
                      child: Row(
                        children: [
                          Icon(
                            _tabIcon(tab),
                            size: 16,
                            color: tab == effectiveTab
                                ? const Color(0xFF38BDF8)
                                : const Color(0xFF94A3B8),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _tabLabel(tab),
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: tab == effectiveTab
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: tab == effectiveTab
                                    ? Colors.white
                                    : const Color(0xFFCBD5E1),
                              ),
                            ),
                          ),
                          if (tab == effectiveTab)
                            const Icon(
                              Icons.check_rounded,
                              size: 15,
                              color: Color(0xFF38BDF8),
                            ),
                        ],
                      ),
                    ),
                ],
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: effectiveTab == _PlanningTab.container3d
                        ? const Color(0xFF0284C7).withValues(alpha: 0.22)
                        : const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: effectiveTab == _PlanningTab.container3d
                          ? const Color(0xFF38BDF8).withValues(alpha: 0.55)
                          : const Color(0x1AFFFFFF),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _tabIcon(effectiveTab),
                        size: 16,
                        color: const Color(0xFF38BDF8),
                      ),
                      if (!isVeryNarrow) ...[
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isCompact ? 135 : 190,
                          ),
                          child: Text(
                            _tabLabel(effectiveTab),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.unfold_more_rounded,
                        size: 15,
                        color: Color(0xFF94A3B8),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Exercise>>(
      future: _exercises,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Column(
            children: [
              _buildCompactTopBar(
                context,
                exercises: const [],
                selectedExercise: null,
              ),
              const Expanded(
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          );
        }
        if (snapshot.hasError) {
          return Column(
            children: [
              _buildCompactTopBar(
                context,
                exercises: const [],
                selectedExercise: null,
              ),
              Expanded(
                child: _LoadError(
                  message: 'A gyakorlatok betöltése nem sikerült.',
                  onRetry: () => setState(() {
                    _exercises = widget.repository.listExercises();
                  }),
                ),
              ),
            ],
          );
        }

        final exercises = snapshot.requireData;
        if (!widget.canCreateExercises && exercises.isEmpty) {
          return Column(
            children: [
              _buildCompactTopBar(
                context,
                exercises: exercises,
                selectedExercise: null,
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Card(
                      margin: const EdgeInsets.all(24),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock_outline_rounded, size: 42),
                            const SizedBox(height: 12),
                            Text(
                              'Zárt EXCON tervezőfelület',
                              style: Theme.of(context).textTheme.titleLarge,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'A gyakorlatok tartalmát csak az Adminisztrátor, a gyakorlathoz EXCON-ként hozzárendelt tagok, valamint az eseményeknél Admin által jóváhagyott EXCON tagok láthatják.',
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final selectedExercise = _selectedId == null
            ? null
            : exercises.where((e) => e.id == _selectedId).firstOrNull;

        final effectiveTab =
            (_selectedId == null && _activeTab != _PlanningTab.container3d)
                ? _PlanningTab.container3d
                : _activeTab;

        return Column(
          children: [
            _buildCompactTopBar(
              context,
              exercises: exercises,
              selectedExercise: selectedExercise,
            ),
            if (_creating) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: effectiveTab == _PlanningTab.container3d
                  ? Container3DPlannerTab(
                      key: ValueKey(
                        'container3d-${_selectedId ?? "standalone"}',
                      ),
                      exerciseId: _selectedId,
                      exerciseTitle: selectedExercise?.title,
                      repository: widget.repository,
                      focusTarget: _pending3DFocus,
                      onOpenInTimeline: _handleOpenInTimeline,
                      onSavingChanged: (saving) =>
                          setState(() => _savingBoard = saving),
                    )
                  : _selectedId == null
                      ? Center(
                          child: Text(
                            exercises.isEmpty
                                ? 'Még nincs rögzített gyakorlat.'
                                : 'Válassz egy gyakorlatot.',
                          ),
                        )
                      : switch (effectiveTab) {
                          _PlanningTab.board => PlanningBoard(
                              key: ValueKey('board-${_selectedId!}'),
                              exerciseId: _selectedId!,
                              repository: widget.repository,
                              onSavingChanged: (saving) =>
                                  setState(() => _savingBoard = saving),
                            ),
                          _PlanningTab.victims => PlanningVictimsBoard(
                              key: ValueKey('victims-${_selectedId!}'),
                              exerciseId: _selectedId!,
                              repository: widget.repository,
                              onSavingChanged: (saving) =>
                                  setState(() => _savingBoard = saving),
                            ),
                          _PlanningTab.injects => PlanningInjectsBoard(
                              key: ValueKey('injects-${_selectedId!}'),
                              exerciseId: _selectedId!,
                              repository: widget.repository,
                              onSavingChanged: (saving) =>
                                  setState(() => _savingBoard = saving),
                            ),
                          _PlanningTab.obstacles => PlanningObstaclesBoard(
                              key: ValueKey('obstacles-${_selectedId!}'),
                              exerciseId: _selectedId!,
                              repository: widget.repository,
                              onSavingChanged: (saving) =>
                                  setState(() => _savingBoard = saving),
                            ),
                          _PlanningTab.timeline => PlanningTimelinePlanner(
                              key: ValueKey('timeline-${_selectedId!}'),
                              exerciseId: _selectedId!,
                              repository: widget.repository,
                              jumpRequest: _pendingTimelineJump,
                              onFocusIn3D: _handleFocusIn3D,
                              onSavingChanged: (saving) =>
                                  setState(() => _savingBoard = saving),
                            ),
                          _PlanningTab.realTimeline => PlanningRealTimeline(
                              key: ValueKey('real-${_selectedId!}'),
                              exerciseId: _selectedId!,
                              repository: widget.repository,
                              onFocusIn3D: _handleFocusIn3D,
                              onSavingChanged: (saving) =>
                                  setState(() => _savingBoard = saving),
                            ),
                          _PlanningTab.container3d => Container3DPlannerTab(
                              key: ValueKey(
                                'container3d-${_selectedId ?? "standalone"}',
                              ),
                              exerciseId: _selectedId,
                              exerciseTitle: selectedExercise?.title,
                              repository: widget.repository,
                              focusTarget: _pending3DFocus,
                              onOpenInTimeline: _handleOpenInTimeline,
                              onSavingChanged: (saving) =>
                                  setState(() => _savingBoard = saving),
                            ),
                        },
            ),
          ],
        );
      },
    );
  }
}

class _NewExerciseDialog extends StatefulWidget {
  const _NewExerciseDialog();

  @override
  State<_NewExerciseDialog> createState() => _NewExerciseDialogState();
}

class _NewExerciseDialogState extends State<_NewExerciseDialog> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _submit() {
    if (_form.currentState!.validate()) {
      Navigator.pop(context, _title.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Új gyakorlat'),
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _title,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Gyakorlat neve'),
          textInputAction: TextInputAction.done,
          validator: (value) => (value ?? '').trim().isEmpty
              ? 'Add meg a gyakorlat nevét.'
              : null,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Mégse'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Létrehozás')),
      ],
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            TextButton(onPressed: onRetry, child: const Text('Újrapróbálás')),
          ],
        ),
      ),
    );
  }
}

class _ExercisePlannersDialog extends StatefulWidget {
  const _ExercisePlannersDialog({
    required this.exerciseTitle,
    required this.members,
    required this.initialSelected,
  });

  final String exerciseTitle;
  final List<Member> members;
  final Set<String> initialSelected;

  @override
  State<_ExercisePlannersDialog> createState() =>
      _ExercisePlannersDialogState();
}

class _ExercisePlannersDialogState extends State<_ExercisePlannersDialog> {
  late final Set<String> _selected = Set<String>.from(widget.initialSelected);
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final sorted = [...widget.members]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final filtered = sorted.where((m) {
      if (_query.isEmpty) return true;
      return m.name.toLowerCase().contains(_query) ||
          m.rank.toLowerCase().contains(_query);
    }).toList();

    return AlertDialog(
      title: Text('EXCON hozzáférés – ${widget.exerciseTitle}'),
      content: SizedBox(
        width: 440,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Jelöld be, mely csapattagok láthatják és szerkeszthetik EXCON-ként ennek a gyakorlatnak a tartalmát. (Az Admin és az eseményeknél jóváhagyott EXCON tagok automatikusan hozzáférnek.)',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              decoration: const InputDecoration(
                labelText: 'Tag keresése név szerint',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text('Nincs a keresésnek megfelelő tag.'),
                    )
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (_, index) {
                        final m = filtered[index];
                        final checked = _selected.contains(m.id);
                        return CheckboxListTile(
                          dense: true,
                          value: checked,
                          title: Text(m.name),
                          subtitle: m.rank.isNotEmpty ? Text(m.rank) : null,
                          onChanged: (val) => setState(() {
                            if (val == true) {
                              _selected.add(m.id);
                            } else {
                              _selected.remove(m.id);
                            }
                          }),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Mégse'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selected),
          child: Text('Mentés (${_selected.length} fő)'),
        ),
      ],
    );
  }
}
