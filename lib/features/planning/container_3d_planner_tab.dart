import 'package:flutter/material.dart';

import 'container_3d_planner_stub.dart'
    if (dart.library.js_interop) 'container_3d_planner_web.dart';
import 'planning_repository.dart';

class PlannerTimelineJumpRequest {
  const PlannerTimelineJumpRequest({
    this.checkpointId,
    this.timelineEventId,
    this.bubbleId,
    this.source3dId,
  });

  final String? checkpointId;
  final String? timelineEventId;
  final String? bubbleId;
  final String? source3dId;
}

class Planner3DFocusTarget {
  const Planner3DFocusTarget({
    this.checkpointId,
    this.source3dId,
    this.casualtyId,
    required this.nonce,
  });

  final String? checkpointId;
  final String? source3dId;
  final String? casualtyId;
  final int nonce;
}

class Container3DPlannerTab extends StatelessWidget {
  const Container3DPlannerTab({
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
  Widget build(BuildContext context) {
    return Container3DPlannerTabImpl(
      exerciseId: exerciseId,
      exerciseTitle: exerciseTitle,
      repository: repository,
      onSavingChanged: onSavingChanged,
      focusTarget: focusTarget,
      onOpenInTimeline: onOpenInTimeline,
    );
  }
}
