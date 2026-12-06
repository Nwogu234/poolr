import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/portal_widgets.dart';
import '../../shell/portal_shell.dart';
import 'vetting_data.dart';

/// Amber box border on board V1 (no poolr_ui token).
const _amberBorder = Color(0xFFF3D9A4);

/// Board V1. Vetting status: the five vetting stages, what the reviewer
/// needs from the vendor, and the vendor's application answers.
class VettingScreen extends ConsumerStatefulWidget {
  const VettingScreen({super.key});

  @override
  ConsumerState<VettingScreen> createState() => _VettingScreenState();
}

class _VettingScreenState extends ConsumerState<VettingScreen> {
  // "Add test login", "Upload document" and "Edit application" have no
  // designed screen yet, so a tap is only recorded here until those flows
  // exist.
  // TODO(contract): "Add test login" has no RPC yet (agreed design:
  // private.vendor_secrets + Vault, write-only for the vendor; not built).
  // TODO(contract): "Upload document" has no RPC either (no storage path or
  // call for vetting documents in the contract).
  bool _addLoginRequested = false;
  bool _uploadRequested = false;
  bool _editRequested = false;

  void _onRequestAction(VettingRequest request) => setState(() {
    if (request.kind == 'test_login') {
      _addLoginRequested = true;
    } else {
      _uploadRequested = true;
    }
  });

  @override
  Widget build(BuildContext context) {
    return AsyncPage(
      value: ref.watch(vettingApplicationProvider),
      onRetry: () => ref.invalidate(vettingApplicationProvider),
      data: (app) => PortalPage(
        children: [
          _Heading(name: app.tradingName),
          const SizedBox(height: 20),
          _StagesCard(stages: app.stages),
          const SizedBox(height: 16),
          _TwoCards(
            left: _RequestCard(app: app, onAction: _onRequestAction),
            right: _AnswersCard(app: app, onEdit: () => setState(() => _editRequested = true)),
          ),
        ],
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(FlagProperty('addLoginRequested', value: _addLoginRequested, ifTrue: 'add login requested'))
      ..add(FlagProperty('uploadRequested', value: _uploadRequested, ifTrue: 'upload requested'))
      ..add(FlagProperty('editRequested', value: _editRequested, ifTrue: 'edit requested'));
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Vetting status', style: PortalType.kicker.copyWith(height: 1.3)),
        const SizedBox(height: 2),
        Semantics(header: true, child: Text("$name's application", style: PortalType.pageTitle)),
        const SizedBox(height: 6),
        ConstrainedBox(
          // 640 on the board; test fonts render a little wider, so 680 keeps the
          // board's line break.
          constraints: const BoxConstraints(maxWidth: 680),
          child: Text(
            'Every vendor goes through vetting before members can join a pool. Most applications take 5 working days.',
            style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5),
          ),
        ),
      ],
    );
  }
}

class _StagesCard extends StatelessWidget {
  const _StagesCard({required this.stages});

  final List<VettingStage> stages;

  @override
  Widget build(BuildContext context) {
    return PortalCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          // CSS grid repeat(auto-fit, minmax(150px, 1fr)) with a 12 gap.
          const gap = 12.0;
          final w = constraints.maxWidth;
          final cols = ((w + gap) ~/ (150 + gap)).clamp(1, stages.length);
          final itemWidth = (w - gap * (cols - 1)) / cols;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final s in stages)
                SizedBox(
                  width: itemWidth,
                  child: _Stage(stage: s),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Stage extends StatelessWidget {
  const _Stage({required this.stage});

  final VettingStage stage;

  @override
  Widget build(BuildContext context) {
    final (bar, title) = switch (stage.state) {
      VettingStageState.done => (PoolrColors.green, PoolrColors.green),
      VettingStageState.current => (PoolrColors.blue, PoolrColors.blue),
      VettingStageState.upcoming => (PoolrColors.line, PoolrColors.slate),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 6,
          decoration: BoxDecoration(color: bar, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(height: 10),
        Text(
          stage.title,
          style: PoolrType.bodySm.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: title, height: 1.3),
        ),
        Text(stage.note, style: PoolrType.small.copyWith(height: 1.3)),
      ],
    );
  }
}

/// The two cards side by side, sized like the board's flex row
/// (flex 2 1 480px and 1 1 280px on content-box cards, gap 16), stacked when
/// they no longer fit.
class _TwoCards extends StatelessWidget {
  const _TwoCards({required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 16.0;
        const leftBase = 480.0 + 42;
        const rightBase = 280.0 + 42;
        final w = constraints.maxWidth;
        if (isPhone(context) || w < leftBase + rightBase + gap) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              const SizedBox(height: gap),
              right,
            ],
          );
        }
        final free = w - leftBase - rightBase - gap;
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(width: leftBase + free * 2 / 3, child: left),
              const SizedBox(width: gap),
              Expanded(child: right),
            ],
          ),
        );
      },
    );
  }
}

class _H2 extends StatelessWidget {
  const _H2(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: PortalType.cardTitle.copyWith(height: 1.2)));
}

/// "one", "two" ... for "We need two things from you".
String _count(int n) =>
    n >= 1 && n <= 9 ? const ['one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine'][n - 1] : '$n';

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.app, required this.onAction});

  final VettingApplication app;
  final ValueChanged<VettingRequest> onAction;

  @override
  Widget build(BuildContext context) {
    final bullet = PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.8);
    final plain = PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.5);
    final requests = app.requests;
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (app.declined) ...[
            const _H2('Your application was not approved'),
            const SizedBox(height: 12),
            // Written by Poolr staff: plain text only.
            Text(
              app.decisionNote ?? 'Your vetting contact can tell you more.',
              style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.5),
            ),
          ] else if (requests.isEmpty) ...[
            const _H2('Nothing needed from you right now'),
            const SizedBox(height: 8),
            Text("We'll let you know if our reviewer needs anything.", style: plain),
          ] else ...[
            _H2(
              requests.length == 1
                  ? 'We need one thing from you'
                  : 'We need ${_count(requests.length)} things from you',
            ),
            for (final r in requests) ...[
              const SizedBox(height: 12),
              _RequestBox(request: r, onAction: () => onAction(r)),
            ],
          ],
          const SizedBox(height: 22),
          const _H2('What the review looks at'),
          const SizedBox(height: 10),
          for (final check in app.reviewChecks)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 18,
                  height: 14 * 1.8,
                  child: Align(
                    alignment: const Alignment(-0.45, 0.05),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(color: PoolrColors.ink, shape: BoxShape.circle),
                    ),
                  ),
                ),
                Expanded(child: Text(check, style: bullet)),
              ],
            ),
        ],
      ),
    );
  }
}

/// One ask from the reviewer in the board's amber box. Title and body are
/// written by Poolr staff and shown as plain text.
class _RequestBox extends StatelessWidget {
  const _RequestBox({required this.request, required this.onAction});

  final VettingRequest request;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final action = switch (request.kind) {
      'test_login' => 'Add test login',
      'document' => 'Upload document',
      _ => null,
    };
    final body = request.body;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PoolrColors.amberSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _amberBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(request.title, style: PoolrType.strong.copyWith(fontSize: 15, height: 1.3)),
          if (body != null && body.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(body, style: PoolrType.bodySm.copyWith(color: PoolrColors.amberInk, height: 1.5)),
          ],
          if (action != null) ...[const SizedBox(height: 12), _SmallButton(label: action, onPressed: onAction)],
        ],
      ),
    );
  }
}

/// "within a working day", "within 4 hours".
String _replyWithin(int? hours) {
  if (hours == null || hours <= 0 || hours == 24) return 'within a working day';
  if (hours < 24) return hours == 1 ? 'within an hour' : 'within $hours hours';
  final days = (hours / 24).ceil();
  return days == 1 ? 'within a working day' : 'within $days working days';
}

/// The board's 42-high, 10-radius blue button ("Add test login").
class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: Material(
        color: PoolrColors.blue,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          highlightColor: PoolrColors.deepBlue,
          splashColor: PoolrColors.deepBlue,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
            child: SizedBox(
              height: 42,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  widthFactor: 1,
                  child: Text(label, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.white)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnswersCard extends StatelessWidget {
  const _AnswersCard({required this.app, required this.onEdit});

  final VettingApplication app;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final row = PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.5);
    final small = PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.5);
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _H2('Your answers'),
          const SizedBox(height: 10),
          for (final a in app.answers)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: PoolrColors.divider)),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(a.label, style: row)),
                  const SizedBox(width: 12),
                  Text(a.value, style: row.copyWith(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: PoolrLink(label: 'Edit application', onPressed: onEdit),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(12)),
            child: Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Questions? Your vetting contact is '),
                  TextSpan(
                    text: app.contactName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: '. Usually replies ${_replyWithin(app.replyHours)}.'),
                ],
              ),
              style: small,
            ),
          ),
        ],
      ),
    );
  }
}
