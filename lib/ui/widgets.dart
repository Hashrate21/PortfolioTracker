import 'package:flutter/material.dart';

import '../theme.dart';

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class MetricCard extends StatefulWidget {
  const MetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    this.valueColor,
    this.secondaryValue,
    this.secondaryColor,
    this.onTap,
    this.onValueTap,
    this.onSecondaryTap,
    this.valueKey,
    this.secondaryKey,
  });

  final String label;
  final String value;
  final String caption;
  final Color? valueColor;
  final String? secondaryValue;
  final Color? secondaryColor;
  final VoidCallback? onTap;
  final VoidCallback? onValueTap;
  final VoidCallback? onSecondaryTap;
  final Key? valueKey;
  final Key? secondaryKey;

  @override
  State<MetricCard> createState() => _MetricCardState();
}

class _MetricCardState extends State<MetricCard> {
  bool _hover = false;

  bool get _clickable =>
      widget.onTap != null ||
      widget.onValueTap != null ||
      widget.onSecondaryTap != null;

  @override
  Widget build(BuildContext context) {
    final valueText = Text(
      widget.value,
      key: widget.valueKey,
      style: TextStyle(
        color: widget.valueColor ?? AppColors.text,
        fontSize: widget.secondaryValue == null ? 26 : 20,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
      ),
    );
    final secondaryText = widget.secondaryValue == null
        ? null
        : Text(
            widget.secondaryValue!,
            key: widget.secondaryKey,
            style: TextStyle(
              color: widget.secondaryColor ?? AppColors.text,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
            ),
          );
    final card = AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: _hover && _clickable ? AppColors.cardAlt : AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _hover && _clickable ? AppColors.muted : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 8),
          _amount(valueText, widget.onValueTap),
          if (secondaryText != null) ...[
            const SizedBox(height: 4),
            _amount(secondaryText, widget.onSecondaryTap),
          ],
          const Spacer(),
          Text(
            widget.caption,
            style: const TextStyle(color: AppColors.faint, fontSize: 12),
          ),
        ],
      ),
    );
    if (!_clickable) return card;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: widget.onTap == null
          ? card
          : InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(12),
              child: card,
            ),
    );
  }

  Widget _amount(Widget child, VoidCallback? onTap) {
    if (onTap == null) return child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: child,
      ),
    );
  }
}

class MetricCardRow extends StatelessWidget {
  const MetricCardRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: children[i]),
          ],
        ],
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.accent,
  });

  final String label;
  final VoidCallback onPressed;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final color = accent ?? AppColors.text;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        backgroundColor: accent?.withValues(alpha: 0.08),
        side: BorderSide(color: accent ?? AppColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(label),
    );
  }
}

class ActionGroupDivider extends StatelessWidget {
  const ActionGroupDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppColors.border,
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.white,
        foregroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Text(label),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.faint,
        fontSize: 11,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

Color pnlColor(double value) {
  if (value > 0) return AppColors.gain;
  if (value < 0) return AppColors.loss;
  return AppColors.text;
}
