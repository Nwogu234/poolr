import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// Six boxes over one hidden text field, so paste and one-time-code
/// autofill both work (as in the member app).
class CodeBoxes extends StatelessWidget {
  const CodeBoxes({super.key, required this.controller, required this.focusNode, required this.onComplete});

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    final text = controller.text;
    return Stack(
      children: [
        Row(
          children: [
            for (var i = 0; i < 6; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(PoolrRadius.md),
                    border: Border.all(
                      color: i == text.length && focusNode.hasFocus ? PoolrColors.blue : PoolrColors.field,
                      width: i == text.length && focusNode.hasFocus ? 1.5 : 1,
                    ),
                  ),
                  child: Text(i < text.length ? text[i] : '', style: PoolrType.priceLg),
                ),
              ),
            ],
          ],
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: const InputDecoration(labelText: '6-digit code'),
              onChanged: (v) {
                if (v.length == 6) onComplete();
              },
            ),
          ),
        ),
      ],
    );
  }
}
