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
  const WalletPage(this.state, {super.key});
  final WalletState state;

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final data = state.data!;
    final businesses = {for (final item in data.businesses) item.id: item};
    final cards = data.cards;
    final step = 78 + _cardTextAllowance(context) / 2;
    final height = 205 + _cardTextAllowance(context);
    return RefreshIndicator.adaptive(
      onRefresh: () => runAction(context, state.refresh),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(Ink.inset),
        children: [
          const SizedBox(height: 16),
          Text(
            data.profile.name.trim().isEmpty
                ? 'Добро пожаловать'
                : 'Привет, ${data.profile.name.trim()}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(child: Heading('Мои карты')),
              if (cards.length > 1)
                IconButton(
                  tooltip: 'Изменить порядок карт',
                  onPressed: state.saving
                      ? null
                      : () => _reorder(context, cards, businesses),
                  icon: const Icon(Icons.swap_vert),
                ),
            ],
          ),
          const SizedBox(height: 22),
          if (cards.isEmpty)
            const Surface(
              child: Text('Назначенные администратором карты появятся здесь.'),
            )
          else
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SizedBox(
                  height: height + (cards.length - 1) * step,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final (index, card) in cards.indexed)
                        Positioned(
                          top: index * step,
                          left: 0,
                          right: 0,
                          height: height,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              Navigator.of(context).push(
                                CupertinoPageRoute<void>(
                                  builder: (_) => CardPage(
                                    state,
                                    card,
                                    businesses[card.businessId]!,
                                  ),
                                ),
                              );
                            },
                            child: Hero(
                              tag: card.id,
                              child: DigitalCard(
                                businesses[card.businessId]!,
                                card,
                                stacked: index < cards.length - 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          if (state.repository.demo) ...[
            const SizedBox(height: 24),
            const Surface(child: Text('Деморежим · тестовые карты')),
          ],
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
  const DigitalCard(
    this.business,
    this.card, {
    super.key,
    this.stacked = false,
  });
  final bool stacked;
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
                if (stacked)
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black45,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 4,
                            horizontal: 9,
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              business.discount == null
                                  ? '${points(card.balance)} бал.'
                                  : '${business.discount}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  const Icon(Icons.qr_code_2, color: Colors.white, size: 23),
              ],
            ),
            if (!stacked) ...[
              const Spacer(),
              Text(
                business.discount == null
                    ? 'Бонусный баланс'
                    : 'Постоянная скидка',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              Text(
                business.discount == null
                    ? '${points(card.balance)} бал.'
                    : '${business.discount}%',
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
    final state = widget.state;
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final card = state.data?.cards
            .where((item) => item.id == widget.initial.id)
            .firstOrNull;
        final business = state.data?.businesses
            .where((item) => item.id == widget.initial.businessId)
            .firstOrNull;
        if (card == null || business == null || !state.signedIn) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Карта недоступна')),
          );
        }
        return Scaffold(
          appBar: AppBar(title: Text(business.name)),
          body: RefreshIndicator.adaptive(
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
                if (business.discount == null) ...[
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
              ],
            ),
          ),
        );
      },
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
            return SingleChildScrollView(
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
