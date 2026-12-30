import 'package:material_ui/material_ui.dart';

import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/format.dart';
import '../../domain/types.dart';

const currencies = [
  'EUR', 'TND', 'USD', 'GBP', 'CAD', 'AUD', 'CHF', 'MAD', 'DZD', 'AED', //
  'QAR', 'SAR', 'EGP', 'SEK', 'NOK', 'DKK', 'PLN', 'TRY', 'INR', 'BRL',
];

/// The three numbers behind the savings, saved as they are typed.
class NumberFields extends StatefulWidget {
  const NumberFields({super.key, required this.value, required this.onChanged});
  final Settings value;
  final ValueChanged<Settings> onChanged;
  @override
  State<NumberFields> createState() => _NumberFieldsState();
}

class _NumberFieldsState extends State<NumberFields> {
  late final _price = TextEditingController(
    text: widget.value.packPrice <= 0
        ? ''
        : widget.value.packPrice == widget.value.packPrice.roundToDouble()
        ? '${widget.value.packPrice.round()}'
        : '${widget.value.packPrice}',
  );

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Widget _step(String label, int v, int min, int max, ValueChanged<int> set) =>
      Semantics(
        container: true,
        explicitChildNodes: true,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                label: '$label, $v',
                excludeSemantics: true,
                child: Text(label, style: Type.body),
              ),
            ),
            IconTap(
              Ic.minus,
              label: tr('Fewer: {what}', {'what': label}),
              onTap: v > min ? () => set(v - 1) : null,
            ),
            SizedBox(
              width: 44,
              child: Text(
                '$v',
                semanticsLabel: '',
                textAlign: TextAlign.center,
                style: Type.heading.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            IconTap(
              Ic.plus,
              label: tr('More: {what}', {'what': label}),
              onTap: v < max ? () => set(v + 1) : null,
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = widget.value;
    return Panel(
      child: Column(
        children: [
          _step(
            tr('Cigarettes a day, before'),
            s.cigsPerDay.round(),
            1,
            100,
            (v) => widget.onChanged(s.copyWith(cigsPerDay: v.toDouble())),
          ),
          const SizedBox(height: 6),
          _step(
            tr('Cigarettes in a pack'),
            s.cigsPerPack,
            1,
            60,
            (v) => widget.onChanged(s.copyWith(cigsPerPack: v)),
          ),
          const SizedBox(height: 10),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  child: TextField(
                    controller: _price,
                    style: Type.strong,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      hintText: tr('Price of a pack'),
                    ),
                    onChanged: (t) => widget.onChanged(
                      s.copyWith(packPrice: parseDecimal(t) ?? 0),
                    ),
                  ),
                ),
              ),
              SoftButton(
                s.currency,
                wide: false,
                onTap: () async {
                  final c = await showPanel<String>(
                    context,
                    builder: (context) => Choices(
                      values: {s.currency, ...currencies}.toList(),
                      label: (c) => c,
                      selected: s.currency,
                      onPick: (c) => Navigator.pop(context, c),
                    ),
                  );
                  if (c != null) widget.onChanged(s.copyWith(currency: c));
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
