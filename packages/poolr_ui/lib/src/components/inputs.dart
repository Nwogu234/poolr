import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens/colors.dart';
import '../tokens/spacing.dart';
import '../tokens/typography.dart';
import 'buttons.dart';

/// Search box with the "speak to search" button (home and Start a pool).
class PoolrSearchField extends StatelessWidget {
  const PoolrSearchField({
    super.key,
    required this.hint,
    this.controller,
    this.onSubmitted,
    this.onChanged,
    this.onVoice,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onVoice;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.only(left: 16, right: 6),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        border: Border.all(color: PoolrColors.field),
        borderRadius: BorderRadius.circular(PoolrRadius.button),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.search, size: 20, color: PoolrColors.slate),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onSubmitted: onSubmitted,
              onChanged: onChanged,
              textInputAction: TextInputAction.search,
              style: PoolrType.bodyMd,
              decoration: InputDecoration(
                hintText: hint,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isCollapsed: true,
              ),
            ),
          ),
          if (onVoice != null)
            PoolrIconButton(
              icon: LucideIcons.mic,
              tooltip: 'Speak to search',
              onPressed: onVoice,
              size: 40,
              tinted: true,
            ),
        ],
      ),
    );
  }
}

/// Labelled text field: bold 13 label above a 48-high field.
class PoolrTextField extends StatelessWidget {
  const PoolrTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.keyboardType,
    this.autofillHints,
    this.onChanged,
    this.validator,
    this.maxLines = 1,
    this.helper,
    this.textInputAction,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final TextInputType? keyboardType;
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;
  final int maxLines;
  final String? helper;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
        const SizedBox(height: PoolrSpace.xs),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          autofillHints: autofillHints,
          onChanged: onChanged,
          validator: validator,
          maxLines: maxLines,
          textInputAction: textInputAction,
          style: PoolrType.bodyMd,
          decoration: InputDecoration(hintText: hint, helperText: helper),
        ),
      ],
    );
  }
}

/// The 46x28 switch from the Notifications board.
class PoolrSwitch extends StatelessWidget {
  const PoolrSwitch({super.key, required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 46,
          height: 28,
          padding: const EdgeInsets.all(3),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: value ? PoolrColors.blue : PoolrColors.toggleOff,
            borderRadius: BorderRadius.circular(PoolrRadius.pill),
          ),
          child: Container(
            width: 22,
            height: 22,
            decoration: const BoxDecoration(color: PoolrColors.white, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}
