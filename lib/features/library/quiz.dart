import 'package:flutter/material.dart';

import '../../services/interface_text.dart';
import 'document.dart';
import 'record.dart';
import 'widgets.dart';

/// A published self-check. The questions, answers and explanations come from
/// the approved lesson. The result is private and never affects the lesson.
class LibraryQuiz extends StatefulWidget {
  const LibraryQuiz({
    super.key,
    required this.questions,
    required this.save,
    required this.language,
    this.score,
  });
  final List<LibraryQuestion> questions;

  /// The language of the lesson.
  final String language;
  final LibraryScore? score;
  final Future<void> Function(int correct, int total) save;

  @override
  State<LibraryQuiz> createState() => _LibraryQuizState();
}

class _LibraryQuizState extends State<LibraryQuiz> {
  final answers = <String, int>{};

  bool get finished => answers.length == widget.questions.length;
  int get correct =>
      widget.questions.where((q) => answers[q.id] == q.answer).length;

  Future<void> choose(LibraryQuestion question, int option) async {
    if (answers.containsKey(question.id)) return;
    setState(() => answers[question.id] = option);
    if (finished) {
      await keepChange(
        context,
        () => widget.save(correct, widget.questions.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String text, [List<Object?> v = const []]) =>
        interfaceText(context, text, v);
    final colors = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('Check your understanding'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (widget.score case final last? when answers.isEmpty)
              Text(t('Last result: {v0} of {v1}', [last.correct, last.total])),
            for (final q in widget.questions) ...[
              const SizedBox(height: 14),
              BookText(
                q.text,
                widget.language,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final (i, option) in q.options.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: OutlinedButton.icon(
                    onPressed: answers.containsKey(q.id)
                        ? null
                        : () => choose(q, i),
                    icon: answers[q.id] == null
                        ? const SizedBox.shrink()
                        : i == q.answer
                        ? Icon(
                            Icons.check_circle_outline,
                            color: colors.primary,
                            semanticLabel: t('Correct answer'),
                          )
                        : i == answers[q.id]
                        ? Icon(
                            Icons.cancel_outlined,
                            color: colors.error,
                            semanticLabel: t('Your answer'),
                          )
                        : const SizedBox.shrink(),
                    label: Text(
                      option,
                      textDirection: bookDirection(widget.language),
                    ),
                  ),
                ),
              if (answers.containsKey(q.id) && q.why != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: BookText(q.why!, widget.language),
                ),
            ],
            if (finished) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  t('{v0} of {v1} correct', [correct, widget.questions.length]),
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(answers.clear),
                icon: const Icon(Icons.replay),
                label: Text(t('Try again')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
