import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageRoute;
import 'package:material_ui/material_ui.dart' hide Ink;

import '../../app/wallet_state.dart';
import '../../core/design.dart';
import '../../domain/models.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage(this.state, {super.key, this.favoritesOnly = false});
  final WalletState state;
  final bool favoritesOnly;
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  String _query = '';
  int? _category;
  bool _alphabetical = false;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final data = widget.state.data;
      if (data == null) return const SizedBox.shrink();
      final query = _query.trim().toLowerCase();
      final items = data.businesses
          .where(
            (business) =>
                (!widget.favoritesOnly ||
                    data.favorites.contains(business.id)) &&
                (_category == null || business.category == _category) &&
                '${business.name} ${business.description} ${categories[business.category]}'
                    .toLowerCase()
                    .contains(query),
          )
          .toList();
      if (_alphabetical) {
        items.sort((a, b) => a.name.compareTo(b.name));
      } else {
        items.sort((a, b) => b.rate.compareTo(a.rate));
      }
      return RefreshIndicator.adaptive(
        onRefresh: () => runAction(context, widget.state.refresh),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(Ink.inset, 18, Ink.inset, 24),
          children: [
            if (!widget.favoritesOnly) ...[
              const Wordmark(),
              const SizedBox(height: 24),
              const Heading(
                'Бизнесы',
                subtitle: 'Места района и их программы лояльности',
              ),
              const SizedBox(height: 20),
            ],
            TextField(
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'Название или категория',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final category in <int?>[
                    null,
                    ...List.generate(categories.length, (i) => i),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(
                          category == null ? 'Все' : categories[category],
                        ),
                        selected: category == _category,
                        onSelected: (_) => setState(() => _category = category),
                      ),
                    ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _alphabetical = !_alphabetical),
                icon: const Icon(Icons.sort),
                label: Text(
                  _alphabetical ? 'По названию' : 'По проценту начисления',
                ),
              ),
            ),
            if (items.isEmpty)
              Surface(
                child: Text(
                  widget.favoritesOnly && data.favorites.isEmpty
                      ? 'Нажмите на сердце у организации, чтобы сохранить её здесь.'
                      : 'Подходящих организаций пока нет.',
                ),
              ),
            for (final business in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 13),
                child: _BusinessTile(
                  business,
                  widget.state,
                  data.favorites.contains(business.id),
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _BusinessTile extends StatelessWidget {
  const _BusinessTile(this.business, this.state, this.favorite);
  final Business business;
  final WalletState state;
  final bool favorite;
  @override
  Widget build(BuildContext context) => Surface(
    padding: EdgeInsets.zero,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      leading: BrandMark(business, size: 48),
      title: Text(
        business.name,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        '${categories[business.category]} · ${business.rate}% баллами',
      ),
      onTap: () => Navigator.of(context).push(
        CupertinoPageRoute<void>(
          builder: (_) => _BusinessPage(business, state),
        ),
      ),
      trailing: _FavoriteButton(state, business, favorite),
    ),
  );
}

class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton(this.state, this.business, this.favorite);
  final WalletState state;
  final Business business;
  final bool favorite;
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: favorite ? 'Убрать из избранного' : 'Добавить в избранное',
    onPressed: state.saving
        ? null
        : () => runAction(
            context,
            () => state.update(
              () => state.repository.favorite(business.id, !favorite),
            ),
          ),
    icon: Icon(
      favorite ? Icons.favorite : Icons.favorite_border,
      color: Ink.green,
    ),
  );
}

class _BusinessPage extends StatelessWidget {
  const _BusinessPage(this.business, this.state);
  final Business business;
  final WalletState state;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final data = state.data;
      if (data == null) return const Scaffold();
      final added = data.cards.any((card) => card.businessId == business.id);
      return Scaffold(
        appBar: AppBar(
          title: Text(business.name),
          actions: [
            _FavoriteButton(
              state,
              business,
              data.favorites.contains(business.id),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(Ink.inset),
          children: [
            if (business.cover case final cover?)
              ClipRRect(
                borderRadius: BorderRadius.circular(23),
                child: _BusinessPhoto(cover),
              )
            else
              PassArt(
                business,
                decorative: true,
                child: SizedBox(
                  height: 165,
                  child: Center(child: BrandMark(business, size: 70)),
                ),
              ),
            const SizedBox(height: 20),
            Heading(business.name, subtitle: categories[business.category]),
            const SizedBox(height: 12),
            Text(business.description),
            if (business.photos.isNotEmpty) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 126,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: business.photos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, index) => SizedBox(
                    width: 180,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: _BusinessPhoto(business.photos[index]),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${business.rate}% баллами',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 7),
                  Text(business.terms),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Surface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(business.address),
                  const SizedBox(height: 5),
                  Text(business.hours),
                  const SizedBox(height: 5),
                  SelectableText(business.contact),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (added)
              const Surface(child: Text('Карта уже в кошельке'))
            else
              FilledButton(
                onPressed: state.saving
                    ? null
                    : () => runAction(
                        context,
                        () => state.update(
                          () => state.repository.addCard(business.id),
                        ),
                      ),
                child: const Text('Добавить карту'),
              ),
          ],
        ),
      );
    },
  );
}

class _BusinessPhoto extends StatelessWidget {
  const _BusinessPhoto(this.url);
  final String url;
  @override
  Widget build(BuildContext context) => Image.network(
    url,
    height: 165,
    width: double.infinity,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => const SizedBox(
      height: 125,
      child: Center(child: Text('Фото недоступно')),
    ),
  );
}
