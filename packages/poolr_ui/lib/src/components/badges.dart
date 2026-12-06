import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';

/// The four Stamp of Trust grades, plus "Vetted" for a vendor that has
/// passed vetting but has not had its first inspection yet.
enum StampGrade { outstanding, good, requiresImprovement, inadequate, vetted }

extension StampGradeLabel on StampGrade {
  String get label => switch (this) {
    StampGrade.outstanding => 'Outstanding',
    StampGrade.good => 'Good',
    StampGrade.requiresImprovement => 'Requires improvement',
    StampGrade.inadequate => 'Inadequate',
    StampGrade.vetted => 'Vetted',
  };
}

/// Grade pill with the shield icon, as on deal cards and the Stamp of Trust box.
class GradeBadge extends StatelessWidget {
  const GradeBadge(this.grade, {super.key, this.large = false, this.compact = false});

  final StampGrade grade;

  /// Text only, tighter padding (onboarding matches, board O7).
  final bool compact;

  /// 13px text (deal page) instead of 12px (deal cards).
  final bool large;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (grade) {
      StampGrade.outstanding => (PoolrColors.greenTint, PoolrColors.green),
      StampGrade.good => (PoolrColors.goodTint, PoolrColors.blue),
      StampGrade.requiresImprovement => (PoolrColors.amberTint, PoolrColors.amber),
      StampGrade.inadequate => (PoolrColors.redTint, PoolrColors.red),
      StampGrade.vetted => (PoolrColors.white, PoolrColors.blue),
    };
    final vetted = grade == StampGrade.vetted;
    return Semantics(
      label: vetted ? 'Vetted by Poolr' : 'Poolr grade: ${grade.label}',
      excludeSemantics: true,
      child: Container(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
            : EdgeInsets.symmetric(horizontal: large ? 10 : 9, vertical: vetted ? 4 : 5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(PoolrRadius.pill),
          border: vetted ? Border.all(color: PoolrColors.blue, width: 1.5) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!compact) ...[
              Icon(vetted ? LucideIcons.shield : LucideIcons.shieldCheck, size: 13, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              grade.label,
              style: PoolrType.strong.copyWith(fontSize: large ? 13 : 12, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

enum PillTone { neutral, blue, green, amber, red, navy }

/// Small rounded status label ("Live", "Waiting to start", "1", "Trusted").
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = PillTone.blue, this.fontSize = 12});

  final String label;
  final PillTone tone;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      PillTone.neutral => (PoolrColors.mist, PoolrColors.slate),
      PillTone.blue => (PoolrColors.lightBlue, PoolrColors.blue),
      PillTone.green => (PoolrColors.greenTint, PoolrColors.green),
      PillTone.amber => (PoolrColors.amberTint, PoolrColors.amber),
      PillTone.red => (PoolrColors.redTint, PoolrColors.red),
      PillTone.navy => (PoolrColors.navy, PoolrColors.white),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
      child: Text(
        label,
        style: PoolrType.strong.copyWith(fontSize: fontSize, color: fg),
      ),
    );
  }
}

/// The small "PRO" tag on the Poolr Pro row.
class ProTag extends StatelessWidget {
  const ProTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
    child: Text(
      'PRO',
      style: PoolrType.strong.copyWith(fontSize: 11, fontWeight: FontWeight.w800, color: PoolrColors.blue),
    ),
  );
}
