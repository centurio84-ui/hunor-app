import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import 'container_3d_planner_tab.dart';
import 'planning_models.dart';
import 'planning_repository.dart';

@JS('document.createElement')
external _DomElement _createElement(String tagName);

@JS('window')
external _DomWindow get _window;

@JS('JSON.stringify')
external String? _jsonStringify(JSAny? value);

extension type _DomStyle(JSObject _) implements JSObject {
  external set width(String value);
  external set height(String value);
  external set border(String value);
  external set display(String value);
  external set overflow(String value);
}

extension type _MessageEvent(JSObject _) implements JSObject {
  external JSAny? get data;
}

extension type _DomWindow(JSObject _) implements JSObject {
  external void postMessage(JSAny? message, String targetOrigin);
  external void addEventListener(String type, JSFunction listener);
  external void removeEventListener(String type, JSFunction listener);
}

extension type _DomElement(JSObject _) implements JSObject {
  external set src(String value);
  external _DomStyle get style;
  external _DomWindow? get contentWindow;
  external void setAttribute(String name, String value);
  external void addEventListener(String type, JSFunction listener);
}

int _nextPlannerViewId = 0;

String _stripInsaragPrefix(String raw) =>
    raw.trim().replaceFirst(RegExp(r'^INSARAG-', caseSensitive: false), '');

/// Official 18-item INSARAG Checkpoint Catalog (14.9 – 14.12) with Light/Medium/Heavy specs.
const List<Map<String, dynamic>> _official18Catalog = [
  // 14.9 Vágás, törés, áttörés
  {
    'id': '14.9.1',
    'code': '14.9.1',
    'dbCode': 'INSARAG-14.9.1',
    'group': '14.9 Vágás, törés, áttörés',
    'category': 'BREACHING',
    'titleHu': 'Acélbeton áttörés felülről (üregbe)',
    'specsByLevel': {'light': '200 mm', 'medium': '200 mm', 'heavy': '200 mm'},
    'elementHint': 'Konténertető / födém betonelem',
    'sortOrder': 101,
  },
  {
    'id': '14.9.2',
    'code': '14.9.2',
    'dbCode': 'INSARAG-14.9.2',
    'group': '14.9 Vágás, törés, áttörés',
    'category': 'BREACHING',
    'titleHu': 'Acélbeton áttörés oldalról (üregbe)',
    'specsByLevel': {'light': '200 mm', 'medium': '200 mm', 'heavy': '200 mm'},
    'elementHint': '4-szekciós beton áttörőfal / beton ablak',
    'sortOrder': 102,
  },
  {
    'id': '14.9.3',
    'code': '14.9.3',
    'dbCode': 'INSARAG-14.9.3',
    'group': '14.9 Vágás, törés, áttörés',
    'category': 'BREACHING',
    'titleHu': 'Acélbeton áttörés alulról („piszkos” technika)',
    'specsByLevel': {'light': '200 mm', 'medium': '200 mm', 'heavy': '200 mm'},
    'elementHint': 'Konténer közti betonfödém',
    'sortOrder': 103,
  },
  {
    'id': '14.9.4',
    'code': '14.9.4',
    'dbCode': 'INSARAG-14.9.4',
    'group': '14.9 Vágás, törés, áttörés',
    'category': 'BREACHING',
    'titleHu': 'Acélbeton áttörés alulról („tiszta” technika)',
    'specsByLevel': {'light': 'N/A', 'medium': '200 mm', 'heavy': '200 mm'},
    'elementHint': 'Betonfödém (alatta/felette sérült)',
    'sortOrder': 104,
  },
  {
    'id': '14.9.5',
    'code': '14.9.5',
    'dbCode': 'INSARAG-14.9.5',
    'group': '14.9 Vágás, törés, áttörés',
    'category': 'BREACHING',
    'titleHu': 'Acélbeton oszlop / gerenda átvágása',
    'specsByLevel': {
      'light': 'N/A',
      'medium': '300 mm (Ø12 mm vas)',
      'heavy': '450 mm (Ø18 mm vas)',
    },
    'elementHint': 'Betonoszlop / gerenda (elszigetelt bemutató)',
    'sortOrder': 105,
  },
  {
    'id': '14.9.6',
    'code': '14.9.6',
    'dbCode': 'INSARAG-14.9.6',
    'group': '14.9 Vágás, törés, áttörés',
    'category': 'BREACHING',
    'titleHu': 'Tömör fa átvágása',
    'specsByLevel': {'light': '200 mm', 'medium': '300 mm', 'heavy': '300 mm'},
    'elementHint': 'Fagerenda (Keret-snap, forgatókönyv)',
    'sortOrder': 106,
  },
  {
    'id': '14.9.7',
    'code': '14.9.7',
    'dbCode': 'INSARAG-14.9.7',
    'group': '14.9 Vágás, törés, áttörés',
    'category': 'BREACHING',
    'titleHu': 'Fémlemez átvágása',
    'specsByLevel': {'light': '3 mm', 'medium': '10 mm', 'heavy': '20 mm'},
    'elementHint': 'Vaslap / konténerfal (forgatókönyv)',
    'sortOrder': 107,
  },
  {
    'id': '14.9.8',
    'code': '14.9.8',
    'dbCode': 'INSARAG-14.9.8',
    'group': '14.9 Vágás, törés, áttörés',
    'category': 'BREACHING',
    'titleHu': 'Szerkezeti acélgerenda (I/H) átvágása',
    'specsByLevel': {
      'light': 'N/A',
      'medium': '127×76 mm (4 / 7,6 mm)',
      'heavy': '260×102 mm (6,5 / 10 mm)',
    },
    'elementHint': '2× vágás (>45° átlós + vízszintes, min. 1× forró vágás)',
    'sortOrder': 108,
  },
  // 14.10 (Ki)emelés és mozgatás
  {
    'id': '14.10.1',
    'code': '14.10.1',
    'dbCode': 'INSARAG-14.10.1',
    'group': '14.10 (Ki)emelés és mozgatás',
    'category': 'LIFTING',
    'titleHu': 'Pneumatikus emelés (fokozatos alápakolással)',
    'specsByLevel': {'light': 'N/A', 'medium': '1,0 MT', 'heavy': '2,5 MT'},
    'elementHint': 'Emelendő betonelem + Sérült',
    'sortOrder': 201,
  },
  {
    'id': '14.10.2',
    'code': '14.10.2',
    'dbCode': 'INSARAG-14.10.2',
    'group': '14.10 (Ki)emelés és mozgatás',
    'category': 'LIFTING',
    'titleHu': 'Hidraulikus emelés (fokozatos alápakolással)',
    'specsByLevel': {
      'light': '1,0 MT (hidr./mech.)',
      'medium': '1,0 MT',
      'heavy': '2,5 MT',
    },
    'elementHint': 'Emelendő betonelem + Sérült',
    'sortOrder': 202,
  },
  {
    'id': '14.10.3',
    'code': '14.10.3',
    'dbCode': 'INSARAG-14.10.3',
    'group': '14.10 (Ki)emelés és mozgatás',
    'category': 'LIFTING',
    'titleHu': 'Csörlős mozgatás (pántolás/lánc)',
    'specsByLevel': {'light': '1,0 MT', 'medium': '1,0 MT', 'heavy': '2,5 MT'},
    'elementHint': 'Előre gyártott emelőpont tilos',
    'sortOrder': 203,
  },
  {
    'id': '14.10.4',
    'code': '14.10.4',
    'dbCode': 'INSARAG-14.10.4',
    'group': '14.10 (Ki)emelés és mozgatás',
    'category': 'LIFTING',
    'titleHu': 'Darus műveletek (előre rögzített pont tilos)',
    'specsByLevel': {'light': '5,0 MT', 'medium': '5,0 MT', 'heavy': '5,0 MT'},
    'elementHint': '5,0 MT betonelem / szerkezet',
    'sortOrder': 204,
  },
  // 14.11 Alátámasztás és stabilizálás
  {
    'id': '14.11.1',
    'code': '14.11.1',
    'dbCode': 'INSARAG-14.11.5',
    'group': '14.11 Alátámasztás és stabilizálás',
    'category': 'SHORING',
    'titleHu': 'Ablakkeret megtámasztása (Window/Door Shore)',
    'specsByLevel': {
      'light': '5 INSARAG alapelv',
      'medium': '5 INSARAG alapelv',
      'heavy': '5 INSARAG alapelv',
    },
    'elementHint': 'Ablaknyílás / Megtámasztási zóna',
    'sortOrder': 301,
  },
  {
    'id': '14.11.2',
    'code': '14.11.2',
    'dbCode': 'INSARAG-14.11.6',
    'group': '14.11 Alátámasztás és stabilizálás',
    'category': 'SHORING',
    'titleHu': '3D-s alátámasztás (Laced Post / 3D Crib)',
    'specsByLevel': {
      'light': '5 INSARAG alapelv',
      'medium': '5 INSARAG alapelv',
      'heavy': '5 INSARAG alapelv',
    },
    'elementHint': 'Megtámasztási zóna (Shoring)',
    'sortOrder': 302,
  },
  {
    'id': '14.11.3',
    'code': '14.11.3',
    'dbCode': 'INSARAG-14.11.8',
    'group': '14.11 Alátámasztás és stabilizálás',
    'category': 'SHORING',
    'titleHu': 'Oldaltámasz (Lateral / Horizontal Shore)',
    'specsByLevel': {
      'light': '5 INSARAG alapelv',
      'medium': '5 INSARAG alapelv',
      'heavy': '5 INSARAG alapelv',
    },
    'elementHint': 'Konténer belső tér / Megtámasztási zóna',
    'sortOrder': 303,
  },
  {
    'id': '14.11.4',
    'code': '14.11.4',
    'dbCode': 'INSARAG-14.11.7',
    'group': '14.11 Alátámasztás és stabilizálás',
    'category': 'SHORING',
    'titleHu': 'Ferde támasz (Raker Shore)',
    'specsByLevel': {
      'light': '5 INSARAG alapelv',
      'medium': '5 INSARAG alapelv',
      'heavy': '5 INSARAG alapelv',
    },
    'elementHint': 'Konténer fal / Megtámasztási zóna',
    'sortOrder': 304,
  },
  // 14.12 Kötéltechnika (Alpin mentés)
  {
    'id': '14.12.2',
    'code': '14.12.2',
    'dbCode': 'INSARAG-14.12.2',
    'group': '14.12 Kötéltechnika (Alpin mentés)',
    'category': 'ROPE',
    'titleHu': 'Függőleges kiemelés és süllyesztés',
    'specsByLevel': {
      'light': 'min. 10 m (élő áldozat)',
      'medium': 'min. 10 m (élő áldozat)',
      'heavy': 'min. 10 m (élő áldozat)',
    },
    'elementHint': 'Alpin függőleges mentési pont / akna + Sérült',
    'sortOrder': 401,
  },
  {
    'id': '14.12.3',
    'code': '14.12.3',
    'dbCode': 'INSARAG-14.12.3',
    'group': '14.12 Kötéltechnika (Alpin mentés)',
    'category': 'ROPE',
    'titleHu': 'Vízszintes / átlós mozgatás (Highline)',
    'specsByLevel': {
      'light': 'Δh ≥ 10 m (élő áldozat)',
      'medium': 'Δh ≥ 10 m (élő áldozat)',
      'heavy': 'Δh ≥ 10 m (élő áldozat)',
    },
    'elementHint': 'Kétpontos kötélpálya (Magas → Mély pont) + Sérült',
    'sortOrder': 402,
  },
];

class Container3DPlannerTabImpl extends StatefulWidget {
  const Container3DPlannerTabImpl({
    super.key,
    this.exerciseId,
    this.exerciseTitle,
    this.repository,
    this.onSavingChanged,
    this.focusTarget,
    this.onOpenInTimeline,
  });

  final String? exerciseId;
  final String? exerciseTitle;
  final PlanningRepository? repository;
  final ValueChanged<bool>? onSavingChanged;
  final Planner3DFocusTarget? focusTarget;
  final ValueChanged<PlannerTimelineJumpRequest>? onOpenInTimeline;

  @override
  State<Container3DPlannerTabImpl> createState() =>
      _Container3DPlannerTabImplState();
}

class _Container3DPlannerTabImplState extends State<Container3DPlannerTabImpl> {
  late final String _viewType;
  _DomElement? _iframe;
  JSFunction? _messageListener;
  bool _iframeReady = false;
  bool _syncInFlight = false;
  Timer? _debounceSaveTimer;
  Map<String, dynamic>? _pendingSceneJson;
  int? _lastDispatchedFocusNonce;

  List<InsaragCheckpoint> _allCatalog = [];

  @override
  void initState() {
    super.initState();
    _viewType = 'hunor-3d-container-planner-${++_nextPlannerViewId}';

    _messageListener = ((JSAny? rawEvent) {
      if (rawEvent == null) return;
      _handleWindowMessage(_MessageEvent(rawEvent as JSObject));
    }).toJS;
    _window.addEventListener('message', _messageListener!);

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final iframe = _createElement('iframe')
        ..src = '3d_container_planner.html?v=7'
        ..setAttribute('allow', 'accelerometer; gyroscope')
        ..setAttribute('title', '3D Konténerváz tervező');
      iframe.style
        ..width = '100%'
        ..height = '100%'
        ..border = 'none'
        ..display = 'block'
        ..overflow = 'hidden';
      iframe.addEventListener(
        'load',
        ((JSAny? _) {
          _iframeReady = true;
          _pushPlanningContextToIframe();
        }).toJS,
      );
      _iframe = iframe;
      return iframe;
    });
  }

  @override
  void didUpdateWidget(covariant Container3DPlannerTabImpl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exerciseId != widget.exerciseId && _iframeReady) {
      _pushPlanningContextToIframe();
    } else if (widget.focusTarget != null &&
        widget.focusTarget?.nonce != _lastDispatchedFocusNonce &&
        _iframeReady) {
      _dispatchFocusTargetToIframe();
    }
  }

  void _dispatchFocusTargetToIframe() {
    final ft = widget.focusTarget;
    if (ft == null) return;
    _lastDispatchedFocusNonce = ft.nonce;
    _postToIframe({
      'type': 'PLANNER_3D_FOCUS_TARGET',
      'checkpointId': ft.checkpointId,
      'source3dId': ft.source3dId,
      'casualtyId': ft.casualtyId,
    });
  }

  void _postToIframe(Map<String, dynamic> message) {
    final win = _iframe?.contentWindow;
    if (win == null) return;
    try {
      final envelope = <String, Object?>{
        'type': message['type'],
        'json': jsonEncode(message),
      }.jsify();
      win.postMessage(envelope, '*');
    } catch (_) {}
  }

  void _handleWindowMessage(_MessageEvent event) {
    try {
      final rawStr = _jsonStringify(event.data);
      if (rawStr == null || rawStr.isEmpty) return;
      final decoded = jsonDecode(rawStr);
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      final type = map['type']?.toString() ?? '';

      if (type == 'PLANNER_3D_READY' || type == 'PLANNER_3D_REQUEST_RELOAD') {
        _iframeReady = true;
        _pushPlanningContextToIframe();
      } else if (type == 'PLANNER_3D_SAVE_SCENE') {
        final rawScene = map['scene'];
        if (rawScene is Map) {
          _scheduleSceneSync(
            Map<String, dynamic>.from(rawScene),
            immediate: map['immediate'] == true,
          );
        }
      } else if (type == 'PLANNER_3D_JUMP_TO_TIMELINE') {
        widget.onOpenInTimeline?.call(
          PlannerTimelineJumpRequest(
            checkpointId: map['checkpointId']?.toString(),
            timelineEventId: map['timelineEventId']?.toString(),
            bubbleId: map['bubbleId']?.toString(),
            source3dId: map['source3dId']?.toString(),
          ),
        );
      }
    } catch (_) {}
  }

  String _triageFromVictim(ExerciseBubble b) {
    final explicit = b.specs['triage']?.toString().toLowerCase() ?? '';
    if (explicit == 'red' ||
        explicit == 'yellow' ||
        explicit == 'green' ||
        explicit == 'black') {
      return explicit;
    }
    final inj = '${b.title} ${b.specs['injury_type'] ?? ''}'.toLowerCase();
    if (inj.contains('elhunyt') || inj.contains('black')) return 'black';
    if (inj.contains('crush') ||
        inj.contains('amput') ||
        inj.contains('eszméletlen') ||
        inj.contains('polytrauma') ||
        inj.contains('vérzés') ||
        inj.contains('füst') ||
        inj.contains('légúti')) {
      return 'red';
    }
    if (inj.contains('törés') || inj.contains('égés') || inj.contains('k9')) {
      return 'yellow';
    }
    return 'green';
  }

  String _formatOffsetLabel(double hours) {
    final totalMin = (hours * 60).round();
    final hh = (totalMin ~/ 60).toString().padLeft(2, '0');
    final mm = (totalMin % 60).toString().padLeft(2, '0');
    return 'T+$hh:$mm';
  }

  List<String> _extractBubbleCheckpointIds(ExerciseBubble b) {
    final out = <String>[];
    void addIfValid(String? val) {
      final t = val?.trim() ?? '';
      if (t.isNotEmpty && !out.contains(t)) out.add(t);
    }

    addIfValid(b.checkpointId);
    final rawList = b.specs['checkpoint_ids'];
    if (rawList is List) {
      for (final item in rawList) {
        addIfValid(item?.toString());
      }
    }
    final rawCode = b.specs['insarag_code']?.toString() ?? '';
    for (final part in rawCode.split(RegExp(r'[,;\s]+'))) {
      addIfValid(part);
    }
    return out;
  }

  /// Computes live EXCON status map per checkpoint code/id:
  /// - 'planned' -> Szürke (tervezett / még nem megkezdett)
  /// - 'in_progress' -> Sárga pulzáló keret (folyamatban lévő beavatkozás)
  /// - 'completed' -> Zöld (teljesített checkpoint)
  /// - 'critical' -> Piros (kritikus EXCON észrevétel / biztonsági vagy technikai hiba)
  Map<String, Map<String, dynamic>> _buildCheckpointStatuses({
    required List<InsaragCheckpoint> catalog,
    required List<ExerciseBubble> bubbles,
    required List<ExerciseTimelineBlock> timeline,
    required List<Map<String, dynamic>> exconEvals,
  }) {
    final statusMap = <String, Map<String, dynamic>>{};
    final codeById = <String, String>{};
    for (final c in catalog) {
      codeById[c.id] = c.code ?? c.id;
    }

    int severityRank(String st) => switch (st) {
          'critical' => 4,
          'in_progress' => 3,
          'completed' => 2,
          _ => 1,
        };

    void mergeStatus(
      String rawKey, {
      required String state,
      String? note,
      String? responsible,
      String? timeLabel,
      String? timelineBlockId,
      String? bubbleId,
    }) {
      if (rawKey.isEmpty) return;
      final canonical = codeById[rawKey] ?? rawKey;
      final bare = _stripInsaragPrefix(canonical);
      final prefixed = 'INSARAG-$bare';
      for (final key in {rawKey, canonical, bare, prefixed}) {
        final prev = statusMap[key];
        final prevRank =
            prev == null ? 0 : severityRank(prev['state']?.toString() ?? 'planned');
        final nextRank = severityRank(state);
        if (prev == null || nextRank >= prevRank) {
          statusMap[key] = {
            'state': state,
            'note': (note != null && note.isNotEmpty)
                ? note
                : (prev?['note'] ?? ''),
            'responsible': (responsible != null && responsible.isNotEmpty)
                ? responsible
                : (prev?['responsible'] ?? ''),
            'timeLabel': timeLabel ?? prev?['timeLabel'],
            'timelineBlockId': timelineBlockId ?? prev?['timelineBlockId'],
            'bubbleId': bubbleId ?? prev?['bubbleId'],
          };
        }
      }
    }

    final bubbleById = {for (final b in bubbles) b.id: b};

    // 1. Timeline blocks status
    for (final blk in timeline) {
      final b = bubbleById[blk.bubbleId];
      if (b == null) continue;
      final cpIds = _extractBubbleCheckpointIds(b);
      final noteLower = blk.notes.toLowerCase();
      final hasCritKeyword = noteLower.contains('hiba') ||
          noteLower.contains('kritikus') ||
          noteLower.contains('veszély') ||
          noteLower.contains('safety') ||
          noteLower.contains('no go');

      // Map timeline block status to 4-state EXCON visual semantics:
      // - inProgress -> 'in_progress' (Sárga pulzáló)
      // - completed / delayed (without critical note) -> 'completed' (Zöld)
      // - critical note or explicit excon_alert -> 'critical' (Piros)
      String mapped = 'planned';
      if (hasCritKeyword || b.specs['excon_status'] == 'critical') {
        mapped = 'critical';
      } else if (blk.status == TimelineStatus.inProgress) {
        mapped = 'in_progress';
      } else if (blk.status == TimelineStatus.completed ||
          blk.status == TimelineStatus.delayed) {
        mapped = 'completed';
      }

      final resp = (b.specs['responsible'] ??
              b.specs['assigned_team'] ??
              b.specs['evaluator'] ??
              '')
          .toString();

      for (final cp in cpIds) {
        mergeStatus(
          cp,
          state: mapped,
          note: blk.notes,
          responsible: resp,
          timeLabel: _formatOffsetLabel(
            (blk.actual ?? blk.planned).start,
          ),
          timelineBlockId: blk.id,
          bubbleId: b.id,
        );
      }
    }

    // 2. Direct EXCON evaluations (score 0 -> critical/red, score 1 -> in_progress/yellow, score 2 -> completed/green)
    for (final ev in exconEvals) {
      final code = ev['checkpoint_code']?.toString().trim() ?? '';
      final score = (ev['score'] as num?)?.toInt() ?? -1;
      if (code.isEmpty || score < 0) continue;
      final comment = ev['comment']?.toString().trim() ?? '';
      final evaluator = ev['evaluator_name']?.toString().trim() ?? '';
      final state = score == 0
          ? 'critical'
          : (score == 1 ? 'in_progress' : 'completed');
      mergeStatus(
        code,
        state: state,
        note: comment,
        responsible: evaluator.isNotEmpty ? 'EXCON: $evaluator' : null,
      );
    }

    return statusMap;
  }

  Future<void> _pushPlanningContextToIframe() async {
    final repo = widget.repository;
    final exerciseId = widget.exerciseId;

    if (repo == null || exerciseId == null) {
      _postToIframe({
        'type': 'INIT_PLANNING_CONTEXT',
        'hasExercise': false,
        'exerciseId': null,
        'exerciseTitle': null,
        'catalog21': _official18Catalog,
        'sectors': const [],
        'casualties': const [],
        'timelineEvents': const [],
        'checkpointStatuses': const {},
        'scene': null,
      });
      return;
    }

    try {
      final results = await Future.wait([
        repo.fetchAllCheckpointsFor3D(),
        repo.fetchExerciseDetails(exerciseId),
        repo.fetchExerciseScene3D(exerciseId),
        repo
            .fetchTimeline(exerciseId)
            .catchError((_) => <ExerciseTimelineBlock>[]),
        repo.fetchExconEvaluationsFor3D(),
      ]);

      final allCp = results[0] as List<InsaragCheckpoint>;
      _allCatalog = allCp;
      final details = results[1] as ExerciseDetails;
      final scene = results[2] as ExerciseScene3D;
      final timeline = results[3] as List<ExerciseTimelineBlock>;
      final exconEvals = results[4] as List<Map<String, dynamic>>;

      final catalogList = _official18Catalog;

      final bubbleById = {for (final b in details.bubbles) b.id: b};
      final sectorById = {for (final s in details.sectors) s.id: s};
      final timelineByBubbleId = {
        for (final blk in timeline) blk.bubbleId: blk,
      };

      final medicalBubbles = details.bubbles
          .where((b) => b.discipline == BubbleDiscipline.medical)
          .toList();

      final casualties = <Map<String, dynamic>>[];
      var sIndex = 1;
      for (final b in medicalBubbles) {
        final code =
            (b.specs['casualty_code']?.toString().trim().isNotEmpty == true)
                ? b.specs['casualty_code'].toString().trim()
                : 'S-${sIndex.toString().padLeft(2, '0')}';
        sIndex++;
        final blk = timelineByBubbleId[b.id];
        casualties.add({
          'casualtyId': b.id,
          'code': code,
          'title': b.title,
          'injuryType': (b.specs['injury_type'] ?? '').toString(),
          'careNotes': (b.specs['care_notes'] ?? '').toString(),
          'patientCount': (b.specs['patient_count'] as num?)?.toInt() ?? 1,
          'triage': _triageFromVictim(b),
          'assignedTeam': (b.specs['assigned_team'] ?? '').toString(),
          'liveSimulated': b.specs['live_simulated'] == true,
          'checkpointIds': _extractBubbleCheckpointIds(b),
          'sectorId': b.sectorId,
          'plannedTimeLabel':
              blk != null ? _formatOffsetLabel(blk.planned.start) : null,
          'placed3d': b.specs['placed_3d'] == true,
          'container3dId': b.specs['container_3d_id'],
          'localPos3d': b.specs['local_pos_3d'],
        });
      }

      final timelineEvents = <Map<String, dynamic>>[
        for (final blk in timeline)
          () {
            final b = bubbleById[blk.bubbleId];
            final sec = b?.sectorId != null ? sectorById[b!.sectorId!] : null;
            return {
              'id': blk.id,
              'bubbleId': blk.bubbleId,
              'title': b?.title ?? 'Idővonal esemény',
              'startHour': blk.planned.start,
              'durationHours': blk.planned.duration,
              'timeLabel': _formatOffsetLabel(blk.planned.start),
              'status': blk.status.value,
              'notes': blk.notes,
              'sectorName': sec?.name ?? '',
              'responsible': (b?.specs['responsible'] ??
                      b?.specs['assigned_team'] ??
                      '')
                  .toString(),
              'checkpointIds':
                  b != null ? _extractBubbleCheckpointIds(b) : const <String>[],
              'source3dId': b?.specs['source_3d_id']?.toString(),
            };
          }(),
      ];

      final checkpointStatuses = _buildCheckpointStatuses(
        catalog: allCp,
        bubbles: details.bubbles,
        timeline: timeline,
        exconEvals: exconEvals,
      );

      _postToIframe({
        'type': 'INIT_PLANNING_CONTEXT',
        'hasExercise': true,
        'exerciseId': exerciseId,
        'exerciseTitle': widget.exerciseTitle ?? 'Kiválasztott gyakorlat',
        'catalog21': catalogList,
        'sectors': [
          for (final s in details.sectors)
            {
              'id': s.id,
              'name': s.name,
              'number': s.number,
              'icmsName': s.icmsName,
            },
        ],
        'casualties': casualties,
        'timelineEvents': timelineEvents,
        'checkpointStatuses': checkpointStatuses,
        'scene': scene.isEmpty ? null : scene.toJson(),
      });

      if (widget.focusTarget != null &&
          widget.focusTarget?.nonce != _lastDispatchedFocusNonce) {
        Future<void>.delayed(
          const Duration(milliseconds: 120),
          _dispatchFocusTargetToIframe,
        );
      }
    } catch (_) {}
  }

  void _scheduleSceneSync(
    Map<String, dynamic> sceneJson, {
    bool immediate = false,
  }) {
    _pendingSceneJson = sceneJson;
    _debounceSaveTimer?.cancel();
    if (immediate) {
      _flushSceneSync();
    } else {
      _debounceSaveTimer = Timer(
        const Duration(milliseconds: 650),
        _flushSceneSync,
      );
    }
  }

  Map<String, dynamic>? _findOfficial18Item(String? idOrCode) {
    if (idOrCode == null || idOrCode.isEmpty) return null;
    final bare = _stripInsaragPrefix(idOrCode);
    for (final item in _official18Catalog) {
      if (item['code'] == bare ||
          item['id'] == idOrCode ||
          item['dbCode'] == idOrCode) {
        return item;
      }
    }
    return null;
  }

  InsaragCheckpoint? _findCatalogItem(String? idOrCode) {
    if (idOrCode == null || idOrCode.isEmpty) return null;
    final bare = _stripInsaragPrefix(idOrCode);
    for (final c in _allCatalog) {
      if (c.id == idOrCode ||
          c.code == idOrCode ||
          (c.code != null && _stripInsaragPrefix(c.code!) == bare)) {
        return c;
      }
    }
    return null;
  }

  String _higherClassificationLevel(String a, String b) {
    int rank(String l) => l == 'heavy' ? 3 : (l == 'medium' ? 2 : 1);
    return rank(b) > rank(a) ? b : a;
  }

  String _levelLabelHu(String level) => switch (level) {
        'light' => 'Light',
        'medium' => 'Medium',
        _ => 'Heavy',
      };

  String _formatCpTitleWithLevel(String rawId, String level) {
    final off = _findOfficial18Item(rawId);
    if (off != null) {
      final code = off['code'].toString();
      final title = off['titleHu'].toString();
      final specsMap = off['specsByLevel'] as Map<String, dynamic>?;
      final param = specsMap?[level]?.toString() ?? '';
      if (param == 'N/A') {
        return '$code – $title (⚠️ N/A ${_levelLabelHu(level)} szinten!)';
      }
      if (param.isNotEmpty) {
        return '$code – $title (${_levelLabelHu(level)}: $param)';
      }
      return '$code – $title';
    }
    final cp = _findCatalogItem(rawId);
    if (cp != null) {
      return '${_stripInsaragPrefix(cp.code ?? '')} ${cp.titleHu}'.trim();
    }
    return rawId;
  }

  String _obstacleTitleHu(Obstacle3D obs, String containerLabel) {
    if (obs.label != null && obs.label!.trim().isNotEmpty) {
      return '$containerLabel – ${obs.label!.trim()}';
    }
    final base = switch (obs.type) {
      'shoring_zone' => 'Megtámasztási zóna (Shoring)',
      'lifting_concrete' => 'Emelendő betonelem (Lifting & Moving)',
      'wood_beam_30x30x100' => 'Fagerenda áthatolás (14.9.6)',
      'breach_wall' => '4-szekciós beton áttörőfal (14.9.2)',
      'ceiling_slab' => 'Födém / Tető betonelem (14.9.1 / 14.9.3–4)',
      'concrete_column' => 'Betonoszlop / Gerenda (14.9.5)',
      'rope_vertical' => 'Függőleges alpin pont ≥10 m (14.12.2)',
      'rope_highline' => 'Átlós kötélpálya – Highline Δh ≥10 m (14.12.3)',
      'i_beam' => 'Szerkezeti I-vasgerenda (14.9.8)',
      'steel_plate' => 'Fémlemez / Vaslap (14.9.7)',
      'concrete_block' => 'Betontömb',
      'deployment_point' => 'Bevetési / belépési pont (Entry)',
      'marking_point' => 'INSARAG Jelölőpont (Marking Point)',
      _ => '3D Pályaelem (${obs.type})',
    };
    return '$containerLabel – $base';
  }

  String _obstacleCategoryKey(String type) {
    return switch (type) {
      'shoring_zone' => 'shoring',
      'lifting_concrete' => 'lifting',
      'rope_vertical' || 'rope_highline' => 'rope',
      'deployment_point' || 'marking_point' => 'confined_search',
      _ => 'breaching',
    };
  }

  Future<void> _flushSceneSync() async {
    final repo = widget.repository;
    final exerciseId = widget.exerciseId;
    final raw = _pendingSceneJson;
    if (repo == null || exerciseId == null || raw == null || _syncInFlight) {
      return;
    }
    _pendingSceneJson = null;
    _syncInFlight = true;
    widget.onSavingChanged?.call(true);

    try {
      final scene = ExerciseScene3D.fromJson(raw);

      // 1. Save full structured 3D scene JSONB to Supabase
      await repo.saveExerciseScene3D(exerciseId: exerciseId, scene: scene);

      // 2. Two-way sync with /planning exercise_bubbles
      final details = await repo.fetchExerciseDetails(exerciseId);
      final containerById = {
        for (final c in scene.containers) c.id: c,
      };
      final containerLabels = {
        for (final c in scene.containers) c.id: c.label,
      };

      // 2a. Sync CasualtyPlacement3D -> medical ExerciseBubble specs
      final placementByCasualtyId = {
        for (final p in scene.casualtyPlacements) p.casualtyId: p,
      };
      for (final b in details.bubbles) {
        if (b.discipline != BubbleDiscipline.medical) continue;
        final placement = placementByCasualtyId[b.id];
        final prevPlaced = b.specs['placed_3d'] == true;
        final prevCont = b.specs['container_3d_id']?.toString();
        final nextPlaced = placement?.placed == true;
        final nextCont = nextPlaced ? placement?.containerId : null;
        final nextPos = nextPlaced ? placement?.localPosition : null;
        final nextTitle =
            (placement?.title != null && placement!.title!.trim().isNotEmpty)
                ? placement.title!.trim()
                : b.title;
        final nextCode = placement?.code?.trim();
        final nextInjury = placement?.injuryType?.trim();
        final nextTriage = placement?.triage?.trim();
        final nextTeam = placement?.assignedTeam?.trim();
        final nextLiveSim = placement?.liveSimulated == true;
        final nextCpIds = placement?.checkpointIds ?? const <String>[];

        final prevCode = b.specs['casualty_code']?.toString();
        final prevInjury = b.specs['injury_type']?.toString();
        final prevTriage = b.specs['triage']?.toString();
        final prevTeam = b.specs['assigned_team']?.toString();
        final prevLiveSim = b.specs['live_simulated'] == true;
        final prevCpJson = jsonEncode(b.specs['checkpoint_ids'] ?? const []);

        if (prevPlaced != nextPlaced ||
            prevCont != nextCont ||
            b.title != nextTitle ||
            prevLiveSim != nextLiveSim ||
            (nextCode != null && nextCode != prevCode) ||
            (nextInjury != null && nextInjury != prevInjury) ||
            (nextTriage != null && nextTriage != prevTriage) ||
            (nextTeam != null && nextTeam != prevTeam) ||
            prevCpJson != jsonEncode(nextCpIds) ||
            jsonEncode(b.specs['local_pos_3d']) != jsonEncode(nextPos)) {
          final updatedSpecs = <String, dynamic>{
            ...b.specs,
            'placed_3d': nextPlaced,
            'container_3d_id': nextCont,
            'container_3d_label':
                nextCont != null ? containerLabels[nextCont] : null,
            'local_pos_3d': nextPos,
            'pose_3d': placement?.pose ?? 'lying',
            'live_simulated': nextLiveSim,
            'checkpoint_ids': nextCpIds,
            if (nextCpIds.isNotEmpty) 'insarag_code': nextCpIds.join(', '),
            if (nextCode != null && nextCode.isNotEmpty)
              'casualty_code': nextCode,
            if (nextInjury != null) 'injury_type': nextInjury,
            if (nextTriage != null && nextTriage.isNotEmpty)
              'triage': nextTriage,
            if (nextTeam != null) 'assigned_team': nextTeam,
          };
          await repo.updateBubbleDetails(
            bubble: b,
            discipline: BubbleDiscipline.medical,
            estimatedHours: b.estimatedHours,
            title: nextTitle,
            specs: updatedSpecs,
          );
        }
      }

      // 2b. Sync 3D obstacles + rope elements + marking points + concrete windows -> /planning obstacle bubbles
      final existing3dBubbles = <String, ExerciseBubble>{};
      for (final b in details.bubbles) {
        final sid = b.specs['source_3d_id']?.toString();
        if (sid != null && sid.isNotEmpty) {
          existing3dBubbles[sid] = b;
        }
      }

      final desired3dItems = <String, ({
        String title,
        String categoryKey,
        List<String> cpCodes,
        String specText,
        String classificationLevel,
      })>{};

      for (final obs in scene.obstacles) {
        final effCps = obs.effectiveCheckpointIds;
        final isTacticalType = const {
          'shoring_zone',
          'lifting_concrete',
          'wood_beam_30x30x100',
          'breach_wall',
          'ceiling_slab',
          'concrete_column',
          'rope_vertical',
          'rope_highline',
          'i_beam',
          'steel_plate',
          'deployment_point',
          'marking_point',
        }.contains(obs.type);
        if (!isTacticalType && effCps.isEmpty) {
          continue;
        }
        final primaryCont = containerById[obs.containerId];
        final secondaryCont = obs.secondaryContainerId != null
            ? containerById[obs.secondaryContainerId!]
            : null;
        final inheritedLevel = secondaryCont != null
            ? _higherClassificationLevel(
                primaryCont?.classificationLevel ?? 'heavy',
                secondaryCont.classificationLevel,
              )
            : (primaryCont?.classificationLevel ?? 'heavy');
        final effLevel = obs.levelOverride ?? inheritedLevel;

        final cLabel = containerLabels[obs.containerId] ?? '3D Konténer';
        final resolvedCodes = <String>[];
        final resolvedTitles = <String>[];
        for (final rawId in effCps) {
          final off = _findOfficial18Item(rawId);
          final cp = _findCatalogItem(rawId);
          final code = off != null
              ? off['code'].toString()
              : _stripInsaragPrefix(cp?.code ?? rawId);
          if (!resolvedCodes.contains(code)) resolvedCodes.add(code);
          resolvedTitles.add(_formatCpTitleWithLevel(rawId, effLevel));
        }

        String specSummary = resolvedTitles.isNotEmpty
            ? resolvedTitles.join(' · ')
            : (obs.type == 'deployment_point'
                ? 'Bevetési pont (${_levelLabelHu(effLevel)} szektor)'
                : '3D konténer pályaelem (${_levelLabelHu(effLevel)})');

        if (obs.technicalOptions != null) {
          final to = obs.technicalOptions!;
          final extraParts = <String>[];
          if (obs.type == 'i_beam') {
            final cutDir = to['cutDirection']?.toString() ?? 'both';
            final dirHu = cutDir == 'diagonal'
                ? 'Átlós >45°'
                : (cutDir == 'horizontal'
                    ? 'Vízszintes'
                    : '2× (>45° + vízszintes)');
            extraParts.add(dirHu);
            if (to['hotCut'] != false) extraParts.add('Forró vágás');
          }
          if (obs.type == 'rope_vertical' || obs.type == 'rope_highline') {
            final h = (to['heightM'] as num?)?.toDouble() ??
                (to['heightMeters'] as num?)?.toDouble() ??
                10.0;
            final span = (to['spanM'] as num?)?.toDouble();
            final dh = (to['deltaHM'] as num?)?.toDouble();
            if (obs.type == 'rope_highline' && span != null && dh != null) {
              extraParts.add(
                'Δh=${dh.toStringAsFixed(1)} m, fesztáv=${span.toStringAsFixed(1)} m',
              );
            } else {
              extraParts.add('h=${h.toStringAsFixed(1)} m');
            }
          }
          if (extraParts.isNotEmpty) {
            specSummary = '$specSummary | ${extraParts.join(", ")}';
          }
        }

        if (obs.type == 'marking_point' && obs.markingData != null) {
          final md = obs.markingData!;
          final secId = (md['sectorId'] ?? 'C-1').toString();
          final haz = (md['hazards'] ?? '-').toString();
          final live = (md['liveVictims'] ?? 0).toString();
          final dead = (md['deadVictims'] ?? 0).toString();
          specSummary =
              'Szektor: $secId | Veszély: $haz | Élő: $live, Elhunyt: $dead${resolvedTitles.isNotEmpty ? " · ${resolvedTitles.join(", ")}" : ""}';
        }

        desired3dItems[obs.id] = (
          title: _obstacleTitleHu(obs, cLabel),
          categoryKey: _obstacleCategoryKey(obs.type),
          cpCodes: resolvedCodes,
          specText: specSummary,
          classificationLevel: effLevel,
        );
      }

      for (final cont in scene.containers) {
        for (final win in cont.windows) {
          final effCps = win.effectiveCheckpointIds;
          if (win.fillType == 'concrete_panel' || effCps.isNotEmpty) {
            final effLevel = win.levelOverride ?? cont.classificationLevel;
            final resolvedCodes = <String>[];
            final resolvedTitles = <String>[];
            for (final rawId in effCps) {
              final off = _findOfficial18Item(rawId);
              final cp = _findCatalogItem(rawId);
              final code = off != null
                  ? off['code'].toString()
                  : _stripInsaragPrefix(cp?.code ?? rawId);
              if (!resolvedCodes.contains(code)) resolvedCodes.add(code);
              resolvedTitles.add(_formatCpTitleWithLevel(rawId, effLevel));
            }
            final isConcrete = win.fillType == 'concrete_panel';
            desired3dItems['win_${win.id}'] = (
              title: isConcrete
                  ? '${cont.label} – Beton ablakpanel áttörés'
                  : '${cont.label} – Átjárható ABLAK nyílás',
              categoryKey: isConcrete ? 'breaching' : 'confined_search',
              cpCodes: resolvedCodes,
              specText: resolvedTitles.isNotEmpty
                  ? resolvedTitles.join(' · ')
                  : 'Oldalfali nyílás (${win.side}, ${_levelLabelHu(effLevel)})',
              classificationLevel: effLevel,
            );
          }
        }
      }

      // Upsert desired 3D obstacle bubbles
      for (final entry in desired3dItems.entries) {
        final key = entry.key;
        final item = entry.value;
        final existing = existing3dBubbles.remove(key);
        final joinedCodes = item.cpCodes.join(', ');
        final specs = <String, dynamic>{
          if (existing != null) ...existing.specs,
          'is_obstacle': true,
          'from_3d_planner': true,
          'source_3d_id': key,
          'obstacle_category': item.categoryKey,
          'classification_level': item.classificationLevel,
          'insarag_code': joinedCodes,
          'checkpoint_ids': item.cpCodes,
          'technical_spec': item.specText,
        };
        if (existing == null) {
          await repo.addBubble(
            exerciseId: exerciseId,
            title: item.title,
            discipline: BubbleDiscipline.custom,
            specs: specs,
          );
        } else if (existing.title != item.title ||
            existing.specs['insarag_code'] != joinedCodes ||
            existing.specs['classification_level'] != item.classificationLevel ||
            jsonEncode(existing.specs['checkpoint_ids'] ?? const []) !=
                jsonEncode(item.cpCodes) ||
            existing.specs['technical_spec'] != item.specText) {
          await repo.updateBubbleDetails(
            bubble: existing,
            estimatedHours: existing.estimatedHours,
            title: item.title,
            specs: specs,
          );
        }
      }

      for (final orphan in existing3dBubbles.values) {
        await repo.deleteBubble(
          exerciseId: exerciseId,
          bubbleId: orphan.id,
        );
      }

      _postToIframe({
        'type': 'PLANNER_3D_SYNC_SAVED',
        'savedAt': DateTime.now().toIso8601String(),
      });
    } catch (err) {
      _postToIframe({
        'type': 'PLANNER_3D_SYNC_ERROR',
        'error': err.toString(),
      });
    } finally {
      _syncInFlight = false;
      if (mounted) {
        widget.onSavingChanged?.call(false);
      }
      if (_pendingSceneJson != null) {
        _flushSceneSync();
      }
    }
  }

  @override
  void dispose() {
    _debounceSaveTimer?.cancel();
    if (_messageListener != null) {
      try {
        _window.removeEventListener('message', _messageListener!);
      } catch (_) {}
      _messageListener = null;
    }
    final iframe = _iframe;
    _iframe = null;
    if (iframe != null) {
      try {
        final payload =
            <String, Object?>{'type': 'DISPOSE_3D_PLANNER'}.jsify();
        iframe.contentWindow?.postMessage(payload, '*');
      } catch (_) {}
      try {
        iframe.src = 'about:blank';
      } catch (_) {}
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: SizedBox.expand(
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}
