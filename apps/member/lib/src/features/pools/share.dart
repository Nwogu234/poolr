import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n.dart';
import '../../providers.dart';

/// The suggested invite message (boards 7 and 9b).
String shareMessage(BuildContext context, MoneyFormat money, Deal d) {
  final l10n = context.l10n;
  final (name, price, usual) = (d.vendor.name, money.format(d.startPrice), money.format(d.normalPrice));
  return switch (d.dealType) {
    DealType.monthly => l10n.shareMessageMonthly(name, price, usual, d.startAt),
    // A lifetime price is set against the vendor's normal monthly price.
    DealType.lifetime => l10n.shareMessageLifetime(name, price, usual, d.startAt),
    DealType.oneOff => l10n.shareMessageOneOff(name, price, usual, d.startAt),
  };
}

/// The line under "Know someone who'd want this?" (boards 7 and 9b).
String knowSomeoneLine(BuildContext context, MoneyFormat money, Deal d) {
  final l10n = context.l10n;
  if (d.tierPrices.length == 1) return l10n.knowSomeoneSubSingle(money.format(d.startPrice), d.startAt);
  return d.dealType == DealType.monthly
      ? l10n.knowSomeoneSub(d.maxSeats, money.format(d.bestPrice))
      : l10n.knowSomeoneSubOneOff(d.maxSeats, money.format(d.bestPrice));
}

/// The editable quoted message with "Edit message".
class ShareMessageBox extends StatefulWidget {
  const ShareMessageBox({super.key, required this.controller});

  final TextEditingController controller;

  @override
  State<ShareMessageBox> createState() => _ShareMessageBoxState();
}

class _ShareMessageBoxState extends State<ShareMessageBox> {
  var _editing = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.45);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_editing)
            TextField(
              controller: widget.controller,
              autofocus: true,
              maxLines: null,
              style: style,
              decoration: const InputDecoration.collapsed(hintText: ''),
            )
          else
            Text('"${widget.controller.text}"', style: style),
          const SizedBox(height: 8),
          PoolrLink(
            label: _editing ? l10n.doneEditing : l10n.editMessage,
            fontSize: 13,
            onPressed: () => setState(() => _editing = !_editing),
          ),
        ],
      ),
    );
  }
}

/// WhatsApp, LinkedIn, Email and Copy link.
class ShareButtons extends ConsumerWidget {
  const ShareButtons({
    super.key,
    required this.message,
    required this.slug,
    required this.vendorName,
    this.labelSize = 12,
    this.link,
    this.emailSubject,
  });

  /// Overrides the pool share link (e.g. the vendor invite link).
  final String? link;
  final String? emailSubject;

  /// The joined page (board 7) uses larger labels than the share sheet (9b).
  final double labelSize;
  final TextEditingController message;
  final String slug;
  final String vendorName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final link = this.link ?? '${ref.watch(shareBaseUrlProvider)}$slug';
    String text() => '${message.text} $link';
    Future<void> open(Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _ShareButton(
          labelSize: labelSize,
          label: l10n.shareWhatsApp,
          icon: LucideIcons.messageCircle,
          tint: PoolrColors.greenTint,
          color: PoolrColors.green,
          onTap: () => open(Uri.https('wa.me', '/', {'text': text()})),
        ),
        _ShareButton(
          labelSize: labelSize,
          label: l10n.shareLinkedIn,
          iconWidget: const CustomPaint(size: Size.square(24), painter: _LinkedInPainter()),
          icon: null,
          tint: PoolrColors.goodTint,
          color: PoolrColors.blue,
          onTap: () => open(Uri.https('www.linkedin.com', '/sharing/share-offsite/', {'url': link})),
        ),
        _ShareButton(
          labelSize: labelSize,
          label: l10n.shareEmail,
          icon: LucideIcons.mail,
          tint: PoolrColors.amberTint,
          color: PoolrColors.amber,
          onTap: () => open(
            Uri(
              scheme: 'mailto',
              query: _query({'subject': emailSubject ?? l10n.shareEmailSubject(vendorName), 'body': text()}),
            ),
          ),
        ),
        _ShareButton(
          labelSize: labelSize,
          label: l10n.shareCopyLink,
          icon: LucideIcons.link,
          tint: PoolrColors.mist,
          color: PoolrColors.ink,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: link));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.linkCopied)));
            }
          },
        ),
      ],
    );
  }

  static String _query(Map<String, String> p) =>
      p.entries.map((e) => '${e.key}=${Uri.encodeComponent(e.value)}').join('&');
}

class _ShareButton extends StatelessWidget {
  const _ShareButton({
    required this.label,
    required this.icon,
    this.iconWidget,
    required this.tint,
    required this.color,
    required this.onTap,
    required this.labelSize,
  });

  final String label;
  final double labelSize;
  final IconData? icon;

  /// Drawn icon, for brands Lucide doesn't include.
  final Widget? iconWidget;
  final Color tint;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(16)),
              child: Center(child: iconWidget ?? Icon(icon, size: 24, color: color)),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: PoolrType.medium.copyWith(fontSize: labelSize, color: PoolrColors.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// The outlined "in" mark from board 9b, in Poolr blue.
class _LinkedInPainter extends CustomPainter {
  const _LinkedInPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final p = Paint()
      ..color = PoolrColors.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * k
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas
      ..drawRRect(RRect.fromLTRBR(3 * k, 3 * k, 21 * k, 21 * k, Radius.circular(3 * k)), p)
      ..drawLine(Offset(8 * k, 10 * k), Offset(8 * k, 17 * k), p)
      ..drawLine(Offset(8 * k, 7 * k), Offset(8 * k, 7.01 * k), p)
      ..drawLine(Offset(12 * k, 10 * k), Offset(12 * k, 17 * k), p);
    final arc = Path()
      ..moveTo(12 * k, 17 * k)
      ..lineTo(12 * k, 13 * k)
      ..arcToPoint(Offset(16 * k, 13 * k), radius: Radius.circular(2 * k))
      ..lineTo(16 * k, 17 * k);
    canvas.drawPath(arc, p);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
