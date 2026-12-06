import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// Maps the domain grade to the design-system badge.
StampGrade stampOf(Grade g) => switch (g) {
  Grade.outstanding => StampGrade.outstanding,
  Grade.good => StampGrade.good,
  Grade.requiresImprovement => StampGrade.requiresImprovement,
  Grade.inadequate => StampGrade.inadequate,
  Grade.vetted => StampGrade.vetted,
};
