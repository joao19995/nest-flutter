import 'package:flutter/material.dart';
import 'package:nest/ui/core/theme/theme.dart';
import 'package:nest/ui/core/widgets/widgets.dart';
import 'package:nest/ui/features/month/month_ritual.dart';

/// The ordered steps of a month's closing ritual, shared by the Mês tab and
/// the Hoje dashboard so the guide is visible in both places.
class MonthRitualChecklist extends StatelessWidget {
  const MonthRitualChecklist({
    super.key,
    required this.steps,
    required this.onOpenStep,
  });

  final List<MonthRitualStep> steps;

  /// Opens the destination of the step at [index].
  final ValueChanged<int> onOpenStep;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < steps.length; index++) ...[
            if (index > 0) const SizedBox(height: AppSpacing.sm),
            _RitualStepRow(step: steps[index], onTap: () => onOpenStep(index)),
          ],
        ],
      ),
    );
  }
}

class _RitualStepRow extends StatelessWidget {
  const _RitualStepRow({required this.step, this.onTap});

  final MonthRitualStep step;
  final VoidCallback? onTap;

  static String _stateLabel(MonthRitualStepState state) => switch (state) {
    MonthRitualStepState.done => 'Concluído',
    MonthRitualStepState.current => 'Passo atual',
    MonthRitualStepState.pending => 'Pendente',
  };

  static String _semanticsLabel(MonthRitualStep step) {
    final detail = step.detail;
    final state = _stateLabel(step.state);
    return detail == null
        ? '${step.label}. $state'
        : '${step.label}. $state. $detail';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final icon = step.isDone
        ? Icons.check_circle
        : step.isCurrent
        ? Icons.radio_button_checked
        : Icons.radio_button_unchecked;
    final iconColor = step.isDone || step.isCurrent
        ? colors.primary
        : colors.faint;
    final detail = step.detail;
    final onTap = this.onTap;
    return Semantics(
      container: true,
      button: onTap != null,
      label: _semanticsLabel(step),
      onTap: onTap,
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: AppRadius.smAll,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSizes.minTouchTarget,
              ),
              child: Row(
                children: [
                  Icon(icon, size: AppSizes.iconLarge, color: iconColor),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          step.label,
                          style: AppTextStyles.body.copyWith(
                            color: step.isDone ? colors.muted : colors.ink,
                          ),
                        ),
                        if (detail != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(detail, style: AppTextStyles.small(colors)),
                        ],
                      ],
                    ),
                  ),
                  if (onTap != null)
                    Icon(
                      Icons.chevron_right,
                      size: AppSizes.iconSmall,
                      color: colors.faint,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
