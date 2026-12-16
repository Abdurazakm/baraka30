import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_errors.dart';
import '../services/app_language.dart';

AppLanguage _language(BuildContext context) =>
    context
        .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
        ?.notifier
        ?.language ??
    AppLanguage.english;

void showProblem(BuildContext context, AppProblem problem) {
  if (!context.mounted) return;
  ScaffoldMessenger.maybeOf(
    context,
  )?.showSnackBar(SnackBar(content: Text(problem.message(_language(context)))));
}

class RetryPanel extends StatelessWidget {
  const RetryPanel(this.problem, this.retry, {super.key});
  final AppProblem problem;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) {
    final language = _language(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(problem.message(language), textAlign: TextAlign.center),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.refresh),
            onPressed: retry,
            label: Text(AppStrings.forLanguage(language).retry()),
          ),
        ],
      ),
    );
  }
}

/// Retry only the failed load, without registering timers or listeners again.
mixin RecoverableLoad<T extends StatefulWidget> on State<T> {
  RetryPanel? _failure;

  Widget? get loadFailure => _failure == null
      ? null
      : Center(child: SingleChildScrollView(child: _failure));

  Future<void> loadSafely(Future<void> Function() work) async {
    if (!mounted) return;
    if (_failure != null) setState(() => _failure = null);
    try {
      await work();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _failure = RetryPanel(
          AppProblem.from(error, fallback: AppProblem.load),
          () => loadSafely(work),
        );
      });
    }
  }

  Future<void> loadPreferences(void Function(SharedPreferences) apply) =>
      loadSafely(() async {
        final prefs = await SharedPreferences.getInstance();
        if (mounted) setState(() => apply(prefs));
      });
}

/// Keep a dialog and its draft open until the write has succeeded.
class SaveButton extends StatefulWidget {
  const SaveButton({
    super.key,
    required this.label,
    required this.save,
    this.validate,
  });
  final String label;
  final Future<bool> Function()? save;
  final bool Function()? validate;
  @override
  State<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<SaveButton> {
  bool busy = false;
  AppProblem? problem;

  Future<void> submit() async {
    if (busy || widget.validate?.call() == false) return;
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      if (!await widget.save!()) throw const SaveFailure();
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      // Preferences cache the draft before it reaches disk. Discard the
      // rejected cache entry so cancelling won't leave a phantom note.
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.reload();
      } catch (_) {
        // Storage is still unavailable. Keep the draft and retry action.
      }
      if (!mounted) return;
      setState(() {
        busy = false;
        problem = AppProblem.from(error, fallback: AppProblem.storage);
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (problem != null)
        Semantics(
          liveRegion: true,
          child: Text(
            problem!.message(_language(context)),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      FilledButton(
        onPressed: busy || widget.save == null ? null : submit,
        child: Text(widget.label),
      ),
    ],
  );
}
