import 'package:flutter/material.dart';
import 'package:shared_utils/shared_utils.dart';

/// Drinks most Algerian snacks and restaurants sell.
const commonDrinks = [
  'Hamoud Boualem',
  'Selecto',
  'Coca-Cola',
  'Pepsi',
  'Fanta',
  'Sprite',
  '7Up',
  'Schweppes',
  'Mirinda',
  'Orangina',
  'Ice Tea',
  'Rouiba',
  'Ngaous',
  'Ifri',
  'Guedila',
  'Lalla Khedidja',
  'Saïda',
  'Youkous',
  'Red Bull',
  'Lben',
  'Raïb',
  'Coffee',
  'Tea',
];

/// The ticked drinks in a stable order: the common ones first, then the
/// store's own.
List<String> drinkChoiceOrder(Set<String> ticked) => [
  ...commonDrinks.where(ticked.contains),
  ...ticked.where((d) => !commonDrinks.contains(d)).toList()..sort(),
];

/// Partner app, dish form: a checklist of the drinks this store has. The
/// customer app shows the ticked ones as a checklist to choose from.
class DrinkChoicesEditor extends StatefulWidget {
  final Set<String> selected;
  final VoidCallback onChanged;

  const DrinkChoicesEditor({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  State<DrinkChoicesEditor> createState() => _DrinkChoicesEditorState();
}

class _DrinkChoicesEditorState extends State<DrinkChoicesEditor> {
  final _other = TextEditingController();

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  void _toggle(String drink) {
    setState(() {
      if (!widget.selected.remove(drink)) widget.selected.add(drink);
    });
    widget.onChanged();
  }

  void _addOther() {
    final name = _other.text.trim();
    if (name.isEmpty) return;
    setState(() {
      widget.selected.add(name);
      _other.clear();
    });
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    String tr(String text) => AppStrings.translate(context, text);
    final own =
        widget.selected.where((d) => !commonDrinks.contains(d)).toList()
          ..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr('Drinks you have'),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          tr('Tick the drinks you sell. Customers tick the ones they want.'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final drink in [...commonDrinks, ...own])
              FilterChip(
                label: Text(tr(drink)),
                selected: widget.selected.contains(drink),
                onSelected: (_) => _toggle(drink),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _other,
                decoration: InputDecoration(
                  isDense: true,
                  border: const OutlineInputBorder(),
                  hintText: tr('Another drink'),
                ),
                onSubmitted: (_) => _addOther(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.tonalIcon(
              onPressed: _addOther,
              icon: const Icon(Icons.add),
              label: Text(tr('Add')),
            ),
          ],
        ),
        if (widget.selected.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            AppStrings.format(
              context,
              '{count} drinks ticked',
              values: {'count': '${widget.selected.length}'},
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}
