import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/typography.dart';

/// The five short bars at the top right of onboarding ("Step 2 of 5").
class StepBars extends StatelessWidget {
  const StepBars({super.key, required this.step, this.total = 5});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Container(
              width: 22,
              height: 4,
              decoration: BoxDecoration(
                color: i < step ? PoolrColors.blue : PoolrColors.line,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A numbered step in a short explainer ("1  Join or start a pool for free").
class NumberedStep extends StatelessWidget {
  const NumberedStep({super.key, required this.number, required this.child, this.fontSize = 15});

  final int number;
  final Widget child;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: PoolrColors.lightBlue, shape: BoxShape.circle),
            child: Text(
              '$number',
              style: PoolrType.strong.copyWith(fontSize: 14, fontWeight: FontWeight.w800, color: PoolrColors.blue),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: DefaultTextStyle.merge(
                style: PoolrType.bodyMd.copyWith(fontSize: fontSize, height: 1.4),
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "—— or ——" between social sign-in and the email field.
class OrDivider extends StatelessWidget {
  const OrDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider(color: PoolrColors.line)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text('or', style: PoolrType.caption),
        ),
        const Expanded(child: Divider(color: PoolrColors.line)),
      ],
    );
  }
}
