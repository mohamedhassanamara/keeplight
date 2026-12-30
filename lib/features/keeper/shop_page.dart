import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../content/labels.dart';
import '../../core/feel.dart';
import '../../core/icons.dart';
import '../../core/l10n.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../domain/game.dart';
import '../../store/app_store.dart';
import '../coast/coast.dart';
import '../coast/lighthouse.dart';
import '../companion/gale.dart';
import 'badge.dart';

/// Looks for the coast. Nothing here helps with a craving, so nothing that
/// helps costs anything.
class ShopPage extends StatefulWidget {
  const ShopPage({super.key});
  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  ShopSlot _slot = ShopSlot.outfit;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>(), c = context.c;
    return SubPage(
      title: tr('For the coast'),
      children: [
        Row(
          spacing: 8,
          children: [
            Icon(Ic.coins, color: c.lightText),
            CountTo(
              store.coins.toDouble(),
              format: (v) => number(v.round()),
              style: Type.heading,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Choices(
          values: const [
            ShopSlot.outfit,
            ShopSlot.lighthouse,
            ShopSlot.coast,
            ShopSlot.frame,
          ],
          label: (s) => s.label,
          selected: _slot,
          onPick: (s) => setState(() => _slot = s),
        ),
        const SizedBox(height: 20),
        Swap(
          alignment: Alignment.topCenter,
          child: LayoutBuilder(
            key: ValueKey(_slot),
            builder: (context, box) {
              const gap = 14.0;
              final w = (box.maxWidth - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: 20,
                children: [
                  for (final i in ShopItem.values.where((i) => i.slot == _slot))
                    SizedBox(width: w, child: _Item(i, w)),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 24),
        Note(
          tr('Coins come with XP. No real money, ever, and nothing runs out.'),
        ),
      ],
    );
  }
}

class _Item extends StatelessWidget {
  const _Item(this.item, this.width);
  final ShopItem item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>(), c = context.c;
    final on = store.equipped(item.slot) == item;
    final owned = store.owns(item);
    final can = owned || store.coins >= item.price;
    final state = on
        ? tr('In use')
        : owned
        ? tr('Yours')
        : trn(item.price, '{n} coin', '{n} coins');
    return Press(
      label: '${item.label}. $state',
      selected: on,
      onTap: on
          ? null
          : () => unawaited(owned ? _use(store) : _buy(context, store, can)),
      child: Column(
        spacing: 8,
        children: [
          AnimatedContainer(
            duration: Motion.quick,
            width: width,
            height: width * .9,
            clipBehavior: Clip.antiAlias,
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Corner.card),
              border: Border.all(
                color: on ? c.light : Colors.transparent,
                width: 3,
              ),
            ),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(Corner.card),
            ),
            child: ShopArt(item),
          ),
          Text(item.label, style: Type.strong, textAlign: TextAlign.center),
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: [
              if (!owned) Icon(Ic.coins, size: 17, color: c.lightText),
              if (on) Icon(Ic.check, size: 17, color: c.sea),
              Text(
                owned ? state : number(item.price),
                style: Type.small.copyWith(color: c.muted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _use(AppStore store) async {
    Feel.light();
    Feel.play(Sfx.soft);
    await store.equip(item);
  }

  Future<void> _buy(BuildContext context, AppStore store, bool can) =>
      showPanel<void>(
        context,
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            SizedBox(height: 180, child: ShopArt(item)),
            Text(item.label, style: Type.title, textAlign: TextAlign.center),
            if (can)
              LampButton(
                trn(item.price, 'Get it for {n} coin', 'Get it for {n} coins'),
                onTap: () {
                  Feel.settle();
                  Feel.play(Sfx.coin);
                  unawaited(store.buy(item));
                  Navigator.pop(context);
                },
              )
            else
              Text(
                trn(
                  item.price - store.coins,
                  '{n} coin to go. It will wait for you.',
                  '{n} coins to go. It will wait for you.',
                ),
                textAlign: TextAlign.center,
                style: Type.body.copyWith(color: context.c.muted),
              ),
          ],
        ),
      );
}

class ShopArt extends StatelessWidget {
  const ShopArt(this.item, {super.key});
  final ShopItem item;

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    return switch (item.slot) {
      ShopSlot.coast => IgnorePointer(
        child: CoastView(
          state: CoastState(
            days: 90,
            lanterns: 8,
            coast: item,
            house: store.equipped(ShopSlot.lighthouse),
          ),
          hour: 20.6,
          horizon: .62,
          animate: false,
        ),
      ),
      ShopSlot.lighthouse => CustomPaint(painter: _HouseArt(item)),
      ShopSlot.outfit => Center(child: Gale(size: 118, outfit: item)),
      ShopSlot.frame => Center(
        child: RankBadge(store.rank, size: 136, frame: item),
      ),
    };
  }
}

class _HouseArt extends CustomPainter {
  _HouseArt(this.item);
  final ShopItem item;
  @override
  void paint(Canvas c, Size s) {
    final k = s.height / 190;
    c
      ..translate(s.width / 2, s.height - 14 * k)
      ..scale(k);
    drawLighthouse(c, Offset.zero, item, 0);
  }

  @override
  bool shouldRepaint(_HouseArt old) => old.item != item;
}
