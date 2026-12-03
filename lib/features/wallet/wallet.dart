import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageRoute;
import 'package:material_ui/material_ui.dart' hide Ink;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/wallet_state.dart';
import '../../core/design.dart';
import '../../domain/models.dart';
import '../../domain/repository.dart';

String points(int value) => NumberFormat.decimalPattern('ru').format(value);

double _cardTextAllowance(BuildContext context) =>
    (MediaQuery.textScalerOf(context).scale(34) - 34).clamp(0, 80) * 1.6;

class WalletPage extends StatefulWidget {
  const WalletPage(this.state, this.openCatalog, {super.key});
  final WalletState state;
  final VoidCallback openCatalog;
  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  final _pages = PageController(viewportFraction: .9, keepPage: false);
  int _active = 0;
  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final data = state.data!;
    final businesses = {
      for (final business in data.businesses) business.id: business,
    };
    final cards = data.cards;
    final name = data.profile.name.trim().split(RegExp(r'\s+')).first;
    return RefreshIndicator.adaptive(
      onRefresh: () => runAction(context, state.refresh),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 9, bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Ink.inset),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: Wordmark()),
                if (cards.isNotEmpty)
                  IconButton.filledTonal(
                    onPressed: widget.openCatalog,
                    tooltip: 'Добавить карту',
                    icon: const Icon(Icons.add),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 25),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Ink.inset),
            child: Heading(
              name.isEmpty ? 'Здравствуйте!' : 'Привет, $name!',
              subtitle: 'Ваши карты лояльности в одном месте',
            ),
          ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Ink.inset),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        'Мои карты',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 21,
                        ),
                      ),
                      Text(
                        '${cards.length}',
                        style: const TextStyle(color: Ink.quiet),
                      ),
                    ],
                  ),
                ),
                if (cards.length > 1)
                  IconButton(
                    onPressed: state.saving
                        ? null
                        : () => _reorder(context, cards, businesses),
                    tooltip: 'Изменить порядок карт',
                    icon: const Icon(Icons.swap_vert),
                  ),
              ],
            ),
          ),
          if (cards.isEmpty)
            Padding(
              padding: const EdgeInsets.all(Ink.inset),
              child: Surface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('У вас пока нет карт'),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: widget.openCatalog,
                      child: const Text('Открыть каталог'),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            const SizedBox(height: 5),
            LayoutBuilder(
              builder: (context, constraints) => SizedBox(
                height:
                    (constraints.maxWidth * .53).clamp(200.0, 300.0) +
                    _cardTextAllowance(context),
                child: PageView.builder(
                  controller: _pages,
                  itemCount: cards.length,
                  onPageChanged: (index) => setState(() => _active = index),
                  itemBuilder: (context, index) {
                    final card = cards[index];
                    final business = businesses[card.businessId]!;
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(4, 2, 8, 12),
                      child: GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.of(context).push(
                            CupertinoPageRoute<void>(
                              builder: (_) => CardPage(state, card, business),
                            ),
                          );
                        },
                        child: Hero(
                          tag: card.id,
                          child: DigitalCard(business, card),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (cards.length > 8)
              Center(child: Text('${_active + 1} / ${cards.length}'))
            else if (cards.length > 1)
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  for (var i = 0; i < cards.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.all(3),
                      width: _active == i ? 17 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: _active == i ? Ink.green : Ink.line,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                ],
              ),
          ],
          if (state.repository.demo)
            const Padding(
              padding: EdgeInsets.fromLTRB(Ink.inset, 22, Ink.inset, 0),
              child: Surface(
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Ink.green, size: 20),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Деморежим · тестовые балансы',
                        style: TextStyle(color: Ink.quiet),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _reorder(
    BuildContext context,
    List<LoyaltyCard> cards,
    Map<String, Business> businesses,
  ) async {
    final editable = List.of(cards);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 18),
              const Text(
                'Порядок карт',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              ),
              Expanded(
                child: ReorderableListView.builder(
                  itemCount: editable.length,
                  onReorderItem: (from, to) => setSheet(() {
                    editable.insert(to, editable.removeAt(from));
                  }),
                  itemBuilder: (_, i) => ListTile(
                    key: ValueKey(editable[i].id),
                    title: Text(businesses[editable[i].businessId]!.name),
                  ),
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Сохранить'),
              ),
            ],
          ),
        ),
      ),
    );
    if (saved == true && context.mounted) {
      await runAction(
        context,
        () => widget.state.update(
          () => widget.state.repository.orderCards(
            editable.map((card) => card.id).toList(),
          ),
        ),
      );
    }
  }
}

class DigitalCard extends StatelessWidget {
  const DigitalCard(this.business, this.card, {super.key});
  final Business business;
  final LoyaltyCard card;
  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: PassArt(
      business,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                BrandMark(business),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    business.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 23,
                    ),
                  ),
                ),
                const Icon(Icons.arrow_outward, color: Colors.white, size: 17),
              ],
            ),
            const Spacer(),
            const Text(
              'Бонусный баланс',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
            Text(
              '${points(card.balance)} бал.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 34,
                height: 1.16,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class CardPage extends StatefulWidget {
  const CardPage(this.state, this.initial, this.business, {super.key});
  final WalletState state;
  final LoyaltyCard initial;
  final Business business;

  @override
  State<CardPage> createState() => _CardPageState();
}

class _CardPageState extends State<CardPage> {
  int _historyRevision = 0;

  Future<void> _refresh(BuildContext context) => runAction(context, () async {
    await widget.state.refresh();
    if (mounted) setState(() => _historyRevision++);
  });

  @override
  Widget build(BuildContext context) {
    final CardPage(:state, :business, :initial) = widget;
    return Scaffold(
      appBar: AppBar(title: Text(business.name)),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final card =
              state.data?.cards
                  .where((card) => card.id == initial.id)
                  .firstOrNull ??
              initial;
          return RefreshIndicator.adaptive(
            onRefresh: () => _refresh(context),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(Ink.inset),
              children: [
                SizedBox(
                  height: 202 + _cardTextAllowance(context),
                  child: Hero(tag: card.id, child: DigitalCard(business, card)),
                ),
                const SizedBox(height: 24),
                if (state.repository.demo)
                  const Surface(
                    child: Text(
                      'Демонстрационная карта. QR для кассы появится у подключённых организаций.',
                    ),
                  )
                else
                  FilledButton.icon(
                    icon: const Icon(Icons.qr_code_2),
                    label: const Text('Предъявить на кассе'),
                    onPressed: () async {
                      HapticFeedback.selectionClick();
                      await Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (_) =>
                              _PresentPass(state.repository, card.id),
                        ),
                      );
                      if (context.mounted) await _refresh(context);
                    },
                  ),
                const SizedBox(height: 20),
                Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Условия программы',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(business.terms),
                      if (card.nextExpiry case final date?) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Ближайшее сгорание баллов · ${DateFormat.yMMMd('ru').format(date)}',
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'История операций',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                OperationList(
                  state.repository,
                  cardId: card.id,
                  key: ValueKey(_historyRevision),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class OperationList extends StatefulWidget {
  const OperationList(this.repository, {super.key, this.cardId});
  final WalletRepository repository;
  final String? cardId;
  @override
  State<OperationList> createState() => _OperationListState();
}

class _OperationListState extends State<OperationList> {
  late var _future = widget.repository.operations(widget.cardId);
  @override
  Widget build(BuildContext context) => FutureBuilder<List<Operation>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return AppError(
          WalletState.message(snapshot.error!),
          () => setState(
            () => _future = widget.repository.operations(widget.cardId),
          ),
        );
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator.adaptive());
      }
      final items = snapshot.data!;
      if (items.isEmpty) return const Surface(child: Text('Операций пока нет'));
      return Surface(
        padding: const EdgeInsets.all(2),
        child: Column(
          children: [
            for (final item in items)
              ListTile(
                leading: Icon(
                  item.amount > 0 ? Icons.arrow_downward : Icons.arrow_upward,
                  color: Ink.green,
                ),
                title: Text(item.label),
                subtitle: Text(DateFormat.yMMMd('ru').format(item.date)),
                trailing: Text(
                  '${item.amount > 0 ? '+' : ''}${points(item.amount)} бал.',
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _PresentPass extends StatefulWidget {
  const _PresentPass(this.repository, this.id);
  final WalletRepository repository;
  final String id;
  @override
  State<_PresentPass> createState() => _PresentPassState();
}

class _PresentPassState extends State<_PresentPass> {
  late var _pass = widget.repository.pass(widget.id);
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _refresh() => setState(() => _pass = widget.repository.pass(widget.id));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Предъявление карты')),
    body: SafeArea(
      child: Center(
        child: FutureBuilder<Pass>(
          future: _pass,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const CircularProgressIndicator.adaptive();
            }
            if (snapshot.hasError) {
              return AppError(WalletState.message(snapshot.error!), _refresh);
            }
            final pass = snapshot.data!;
            final remaining = pass.expiresAt
                .difference(DateTime.now())
                .inSeconds;
            if (remaining <= 0) {
              return AppError('Срок действия кода истёк.', _refresh);
            }
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Покажите код сотруднику'),
                  const SizedBox(height: 16),
                  Semantics(
                    label: 'QR-код для кассы',
                    child: QrImageView(
                      data: pass.token,
                      size: (MediaQuery.sizeOf(context).width - 64).clamp(
                        180.0,
                        300.0,
                      ),
                      backgroundColor: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Действует ещё $remaining с'),
                  TextButton(
                    onPressed: _refresh,
                    child: const Text('Обновить код'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}
