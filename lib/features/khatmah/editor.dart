import 'package:baraka30/services/interface_text.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../screens/azkar_screen.dart';
import '../../services/app_language.dart';
import 'plan.dart';

class PlanEditor extends StatefulWidget {
  const PlanEditor(this.plan, {super.key, this.restart = false});
  final KhatmahPlan plan;
  final bool restart;
  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  final form = GlobalKey<FormState>();
  late final days = TextEditingController(text: '${widget.plan.days}');
  late final page = TextEditingController(
    text: '${widget.restart ? 1 : widget.plan.first}',
  );
  late final weights = [
    for (final w in widget.plan.weights) TextEditingController(text: '$w'),
  ];
  late int rounds = widget.plan.rounds;
  late final divisions = rootBundle
      .loadString('assets/madani/divisions.json')
      .then((s) => jsonDecode(s) as List);
  bool invalid = false;
  @override
  void dispose() {
    for (final c in [days, page, ...weights]) {
      c.dispose();
    }
    super.dispose();
  }

  String t(String en, String am) => words(context, en, am);
  void save() {
    if (!form.currentState!.validate()) return;
    final shares = weights.map((c) => int.parse(c.text)).toList();
    if (shares.every((w) => w == 0)) {
      setState(() => invalid = true);
      return;
    }
    final p = widget.plan;
    Navigator.pop(
      context,
      p.edit(
        start: widget.restart || p.pages.isEmpty ? DateTime.now() : p.start,
        pages: widget.restart ? {} : p.pages,
        restart: widget.restart,
        rounds: rounds,
        days: int.parse(days.text),
        first: int.parse(page.text),
        weights: shares,
      ),
    );
  }

  Widget field(TextEditingController c, String label, int min, int max) =>
      TextFormField(
        controller: c,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (s) {
          final v = int.tryParse(s ?? '');
          return v == null || v < min || v > max ? '$min–$max' : null;
        },
      );
  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final names = [
      s.prayerFajr(),
      s.prayerDhuhr(),
      s.prayerAsr(),
      s.prayerMaghrib(),
      s.prayerIsha(),
    ];
    final locked = !widget.restart && widget.plan.pages.isNotEmpty;
    final minRound = locked
        ? widget.plan.pages.keys
              .map((n) => (n - 1) ~/ 604 + 1)
              .reduce((a, b) => a > b ? a : b)
        : 1;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.restart
              ? t('New plan', 'አዲስ ዕቅድ')
              : t('Edit plan', 'ዕቅድ አስተካክል'),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (widget.restart)
                Text(
                  t(
                    'Your current plan will be saved in history. The new plan starts today.',
                    'የአሁኑ ዕቅድ በታሪክ ውስጥ ይቀመጣል። አዲሱ ዛሬ ይጀምራል።',
                  ),
                ),
              DropdownButtonFormField<int>(
                initialValue: rounds,
                isExpanded: true,
                decoration: InputDecoration(labelText: s.quranCompletionGoal()),
                items: [
                  for (int n = minRound; n <= 30; n++)
                    DropdownMenuItem(value: n, child: Text(s.roundLabel(n))),
                ],
                onChanged: (v) => setState(() => rounds = v!),
              ),
              const SizedBox(height: 18),
              field(days, t('Duration in days (1–604)', 'ቀናት (1–604)'), 1, 604),
              const SizedBox(height: 18),
              if (locked)
                Text(
                  t(
                    interfaceText(
                      context,
                      "Started on page {v0}. Choose New plan to change the start.",
                      [widget.plan.first],
                    ),
                    'የመጀመሪያ ገጽ ${widget.plan.first}። ለመቀየር አዲስ ዕቅድ ይምረጡ።',
                  ),
                )
              else ...[
                field(
                  page,
                  t('Starting page (1–604)', 'መነሻ ገጽ (1–604)'),
                  1,
                  604,
                ),
                FutureBuilder<List>(
                  future: divisions,
                  builder: (_, snap) =>
                      snap.hasError ||
                          (snap.hasData && snap.requireData.length < 240)
                      ? Text(
                          t(
                            'Could not load the Juz list. Enter a starting page above.',
                            'የጁዝ ዝርዝሩ አልተጫነም። የመነሻ ገጽ ያስገቡ።',
                          ),
                        )
                      : DropdownButton<int>(
                          hint: Text(t('Or start from a Juz', 'ወይም ከጁዝ ይጀምሩ')),
                          isExpanded: true,
                          items: [
                            if (snap.hasData)
                              for (int n = 1; n <= 30; n++)
                                DropdownMenuItem(
                                  value: n,
                                  child: Text(
                                    interfaceText(context, "Juz {v0} · {v1}", [
                                      n,
                                      s.pageLabel(snap.data![(n - 1) * 8][2]),
                                    ]),
                                  ),
                                ),
                          ],
                          onChanged: (n) =>
                              page.text = '${snap.data![(n! - 1) * 8][2]}',
                        ),
                ),
                Text(
                  t(
                    'The first round runs from this page to 604. Later rounds start at page 1.',
                    'የመጀመሪያ ዙር እስከ 604 ነው። ቀጣዩ ከገጽ 1 ይጀምራል።',
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Text(
                t('Pages after Salah', 'ከሰላት በኋላ የሚነበቡ ገጾች'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                t(
                  'Use equal numbers for equal shares. Set 2 for twice the share of 1, or 0 to skip a prayer.',
                  'ለእኩል ድርሻ እኩል ቁጥሮች ይጠቀሙ። 2 ለእጥፍ፣ 0 ለመዝለል።',
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 14,
                children: [
                  for (int i = 0; i < 5; i++)
                    SizedBox(
                      width: 112,
                      child: field(weights[i], names[i], 0, 99),
                    ),
                ],
              ),
              if (invalid)
                Text(
                  t('Choose at least one prayer', 'ቢያንስ አንድ ሰላት ይምረጡ'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: save,
                child: Text(
                  widget.restart
                      ? t('Archive and start', 'አስቀምጥ እና ጀምር')
                      : t('Save plan', 'ዕቅድ አስቀምጥ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
