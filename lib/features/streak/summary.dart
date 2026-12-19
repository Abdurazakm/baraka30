import 'records.dart';

enum StreakState {
  active('Active', '✓'),
  protected('Protected', '◆'),
  missed('Missed', '–'),
  pending('Still open', '○'),

  /// Before the first activity, after today, or while tracking was off.
  none('No record', '');

  const StreakState(this.label, this.symbol);
  final String label, symbol;
}

/// Badges follow the streak itself. A protected day adds no credit.
const streakMilestones = <int, String>{
  3: 'A Beautiful Beginning',
  7: 'One Week of Consistency',
  14: 'Building a Habit',
  30: 'One Month of Commitment',
  60: 'Growing Stronger',
  100: '100 Days of Consistency',
  180: 'Half-Year Journey',
  365: 'A Year of Consistency',
};

const freezeBlock = 7;
const freezeLimit = 2;

/// A pure replay of dated records. Opening the app twice cannot award or
/// spend a freeze twice, and correcting an old entry updates every total.
class StreakSummary {
  StreakSummary._({
    required this.today,
    required this.first,
    required this.current,
    required this.longest,
    required this.previous,
    required this.total,
    required this.balance,
    required this.towardFreeze,
    required this.states,
    required this.earned,
    required this.used,
    required this.milestones,
  });

  final String today;

  /// The first active date, or null before one exists. Earlier dates are
  /// neither active nor missed, even if the phone's clock was once wrong.
  final String? first;
  final int current, longest, total, balance;

  /// The streak that most recently ended, or zero.
  final int previous;

  /// Consecutive active days toward the next freeze, from 0 to 6.
  final int towardFreeze;
  final Map<String, StreakState> states;

  /// Dates on which a freeze was earned or applied, oldest first.
  final List<String> earned, used;

  /// Badge size to the date it was first reached.
  final Map<int, String> milestones;

  StreakState on(String date) => states[date] ?? StreakState.none;
  bool get complete => on(today) == StreakState.active;

  /// Active days and the days they are measured against. A pending day stays
  /// out of both until it closes. Protected days count as days, not activity.
  (int, int) consistency(String from, String to) {
    var active = 0, days = 0;
    for (
      var date = from;
      date.compareTo(to) <= 0;
      date = streakDayAfter(date)
    ) {
      switch (on(date)) {
        case StreakState.active:
          active++;
          days++;
        case StreakState.protected || StreakState.missed:
          days++;
        case StreakState.pending || StreakState.none:
          break;
      }
    }
    return (active, days);
  }

  factory StreakSummary.replay({
    required String today,
    required String? since,
    required bool Function(String date) active,
    required bool Function(String date) protection,
    required bool Function(String date) tracking,
  }) {
    var current = 0, longest = 0, previous = 0, total = 0;
    var balance = 0, run = 0;
    String? first;
    final states = <String, StreakState>{};
    final earned = <String>[], used = <String>[];
    final milestones = <int, String>{};

    if (since != null) {
      for (
        var date = since;
        date.compareTo(today) <= 0;
        date = streakDayAfter(date)
      ) {
        if (active(date)) {
          first ??= date;
          states[date] = StreakState.active;
          total++;
          current++;
          if (current > longest) longest = current;
          if (streakMilestones.containsKey(current)) {
            milestones.putIfAbsent(current, () => date);
          }
          if (!protection(date)) {
            // Days count toward a freeze only while protection is on.
            run = 0;
          } else if (++run == freezeBlock) {
            run = 0;
            if (balance < freezeLimit) {
              balance++;
              earned.add(date);
            }
          }
          continue;
        }
        if (date == today) {
          // The reader still has time. Never spend a freeze on an open day.
          states[date] = tracking(date)
              ? StreakState.pending
              : StreakState.none;
          continue;
        }
        if (first == null) continue;
        run = 0;
        if (tracking(date) && protection(date) && current > 0 && balance > 0) {
          balance--;
          used.add(date);
          states[date] = StreakState.protected;
          continue;
        }
        states[date] = tracking(date) ? StreakState.missed : StreakState.none;
        if (current > 0) previous = current;
        current = 0;
      }
    }
    return StreakSummary._(
      today: today,
      first: first,
      current: current,
      longest: longest,
      previous: previous,
      total: total,
      balance: balance,
      towardFreeze: run,
      states: Map.unmodifiable(states),
      earned: List.unmodifiable(earned),
      used: List.unmodifiable(used),
      milestones: Map.unmodifiable(milestones),
    );
  }
}
