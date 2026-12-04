/// Pantalla de sets (F2 · wave 1 · agente 8).
///
/// Reutiliza `SetTimeline` del sistema de diseño del agente 3
/// (`app/lib/widgets/set_timeline.dart`, `app/lib/design/view_models.dart`),
/// disponible en esta wave. El dominio sigue siendo la fuente de verdad: la
/// pantalla sólo traduce entidades a modelos de vista planos y espera
/// confirmación antes de aplicar cualquier plan.
///
/// El único botón primario recorre plan → confirmar → deshacer; ninguna
/// acción se ejecuta en segundo plano, al importar ni al analizar.
library;

import 'package:flutter/material.dart';

import 'package:juicy_crush_app/design/design.dart' as design;
import 'package:juicy_crush_app/domain/sets.dart';
import 'package:juicy_crush_app/widgets/set_timeline.dart';

class SetsScreen extends StatefulWidget {
  const SetsScreen({
    super.key,
    required this.initialSet,
    this.onSetChanged,
  });

  final Set initialSet;
  final ValueChanged<Set>? onSetChanged;

  @override
  State<SetsScreen> createState() => _SetsScreenState();
}

class _SetsScreenState extends State<SetsScreen> {
  late Set _set = widget.initialSet;
  OrderPlan? _plan;
  Set? _beforeApply;
  String _message = '';

  String get _primaryLabel => _plan != null
      ? 'Confirmar plan'
      : _beforeApply != null
          ? 'Deshacer'
          : 'Siguiente compatible';

  void _apply(Set next, String message, {Set? previous, OrderPlan? plan}) {
    setState(() {
      _set = next;
      _beforeApply = previous;
      _plan = plan;
      _message = message;
    });
    widget.onSetChanged?.call(next);
  }

  /// Único botón primario: nunca aplica nada sin el paso de confirmación.
  void _onPrimary() {
    if (_plan != null) {
      _apply(
        applyOrderPlan(_set, _plan!),
        'Plan aplicado. Puedes deshacerlo.',
        previous: _set,
      );
      return;
    }
    if (_beforeApply != null) {
      _apply(
        _beforeApply!,
        'Orden original restaurado.',
      );
      return;
    }
    // Sin biblioteca externa de candidatos en esta wave, el "siguiente
    // compatible" se propone entre las pistas ya presentes en el set.
    final plan = planHarmonicOrder(_set);
    _apply(
      _set,
      plan.isNoOp
          ? 'Sin propuesta: todas las vecindades bloquean.'
          : 'Revisa el plan y confírmalo para aplicarlo.',
      plan: plan,
    );
  }

  void _planEnergy(String direction) {
    if (_plan != null || _beforeApply != null) return;
    _apply(
      _set,
      'Orden por energía ($direction) listo para confirmar.',
      plan: planEnergyOrder(_set, direction: direction),
    );
  }

  void _previewAt(int index) {
    final sorted = _set.transitions.toList()
      ..sort((a, b) => a.fromOrder.compareTo(b.fromOrder));
    if (index >= sorted.length) return;
    final spec = previewTransition(_set, fromOrder: sorted[index].fromOrder);
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(SnackBar(content: Text(spec.message)));
  }

  String _mmss(double seconds) {
    final total = seconds.round();
    return '${(total ~/ 60).toString().padLeft(2, '0')}:'
        '${(total % 60).toString().padLeft(2, '0')}';
  }

  /// Traducción pura al modelo de vista del agente 3 (sin mutar el dominio).
  design.SetView _toSetView(Set set) => design.SetView(
        id: set.id,
        title: set.title,
        policyVersion: set.policyVersion,
        entries: <design.SetEntryView>[
          for (final entry in set.entries)
            design.SetEntryView(
              trackId: entry.trackId,
              title: entry.title ?? entry.trackId,
              // SetTimeline muestra `order + 1`; el dominio usa 1-based.
              order: entry.order - 1,
              inSec: entry.inSec.round(),
              outSec: entry.outSec.round(),
              bpm: entry.bpm?.round(),
              camelotKey: _toViewKey(entry.key),
              energy: entry.effectiveEnergy,
              notes: entry.notes,
            ),
        ],
      );

  design.CamelotKey? _toViewKey(String? key) {
    final parsed = camelotOf(key);
    return parsed == null ? null : design.CamelotKey(parsed.label, key);
  }

  List<design.TransitionEvalView> _toTransitionViews(Set set) {
    final sorted = set.transitions.toList()
      ..sort((a, b) => a.fromOrder.compareTo(b.fromOrder));
    return <design.TransitionEvalView>[
      for (final transition in sorted)
        design.TransitionEvalView(
          status: switch (transition.eval.status) {
            'ok' => design.SetCompatStatus.ok,
            'warn' => design.SetCompatStatus.warn,
            'block' => design.SetCompatStatus.block,
            _ => design.SetCompatStatus.unknown,
          },
          reasonCodes: transition.eval.reasonCodes,
          explanation: transition.eval.explanation,
          policyVersion: transition.eval.policyVersion,
          gates: transition.eval.gates,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final entries = _set.entries.toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    return Scaffold(
      appBar: AppBar(title: Text(_set.title)),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(
                children: <Widget>[
                  Text('${entries.length} pistas · ${_mmss(setDuration(_set))}'),
                  const Spacer(),
                  Text(
                    'política ${_set.policyVersion}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (_message.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child:
                    Text(_message, style: Theme.of(context).textTheme.bodyMedium),
              ),
            Expanded(
              child: SingleChildScrollView(
                child: SetTimeline(
                  set: _toSetView(_set),
                  transitions: _toTransitionViews(_set),
                  onEditTransition: _previewAt,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: <Widget>[
                  TextButton(
                    onPressed: _plan == null && _beforeApply == null
                        ? () => _planEnergy('up')
                        : null,
                    child: const Text('Energía ↑'),
                  ),
                  TextButton(
                    onPressed: _plan == null && _beforeApply == null
                        ? () => _planEnergy('down')
                        : null,
                    child: const Text('Energía ↓'),
                  ),
                  const Spacer(),
                  _AdaptivePrimaryButton(
                    label: _primaryLabel,
                    onPressed: _onPrimary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Adaptativo mínimo para el único botón primario; sigue plataforma y tema.
class _AdaptivePrimaryButton extends StatelessWidget {
  const _AdaptivePrimaryButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    return FilledButton(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(ios ? 22 : 16)),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: ios ? 22 : 18,
          vertical: ios ? 14 : 12,
        ),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }
}
