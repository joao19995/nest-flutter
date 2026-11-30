import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:nest/data/repositories/events_repository.dart';
import 'package:nest/data/repositories/expenses_repository.dart';
import 'package:nest/data/repositories/goals_repository.dart';
import 'package:nest/data/services/nest_api_client.dart';
import 'package:nest/domain/models/expense_year_summary.dart';
import 'package:nest/ui/features/dashboard/view_models/dashboard_view_model.dart';

import '../../../support/test_helpers.dart';

Map<String, dynamic> _yearSummary() => const {
  'year': 2026,
  'planned': 0,
  'actual': 0,
  'diff': 0,
  'diffPct': 0,
  'over': false,
  'remainingMonths': 2,
  'perRemainingMonth': 0,
  'hasData': true,
  'months': [
    {
      'month': '2026-10',
      'status': 'open',
      'planned': 1000,
      'actual': 500,
      'progressPct': 50,
      'over': false,
      'filledEntries': 5,
      'totalEntries': 10,
    },
    {
      'month': '2026-11',
      'status': 'missing',
      'planned': 0,
      'actual': 0,
      'progressPct': 0,
      'over': false,
      'filledEntries': 0,
      'totalEntries': 0,
    },
  ],
};

List<Object> _events() => const [
  {
    'id': 'e1',
    'title': 'Consulta',
    'startsAt': '2026-10-18T09:30:00.000Z',
    'active': true,
  },
  {
    'id': 'e2',
    'title': 'Jantar',
    'startsAt': '2026-10-18T19:00:00.000Z',
    'active': true,
  },
];

Map<String, dynamic> _goalYear() => const {
  'plans': [
    {
      'id': 'p1',
      'month': '2026-01',
      'availableAmount': 1725,
      'closed': true,
      'allocations': [
        {'goalId': 'g1', 'goalName': 'Viagem', 'planned': 800, 'actual': 800},
        {'goalId': 'g2', 'goalName': 'Carro', 'planned': 925, 'actual': 925},
      ],
    },
  ],
  'funding': {
    'year': 2026,
    'annualTotal': 20000,
    'months': [
      {
        'month': '2026-01',
        'incomeNormal': 4500,
        'bonus': 0,
        'dailyAllowance': 1125,
        'contributionRequired': 1335,
        'available': 2040,
      },
    ],
  },
};

List<Object> _goals() => const [
  {'id': 'g1', 'name': 'Viagem', 'active': true},
  {'id': 'g2', 'name': 'Carro', 'active': true},
];

Map<String, dynamic> _template() => const {
  'id': 't1',
  'validFrom': '2026-01',
  'annualTotal': 20000,
  'entries': [
    {'goalId': 'g1', 'percentage': 20, 'budget': 800},
    {'goalId': 'g2', 'percentage': 80, 'budget': 4000},
  ],
};

Map<String, dynamic> _month() => const {
  'id': 'm1',
  'month': '2026-10',
  'templateId': 't1',
  'closed': true,
  'entries': <Object>[],
  'settlement': null,
  'summary': {
    'month': '2026-10',
    'status': 'open',
    'planned': 1500,
    'actual': 1240,
    'progressPct': 82.67,
    'over': false,
    'filledEntries': 5,
    'totalEntries': 10,
  },
};

DashboardViewModel _viewModel(
  MockClient client, {
  DateTime? now,
  DateTime Function()? clock,
}) {
  final api = NestApiClient(
    httpClient: client,
    baseUrl: 'http://test.local',
    apiKey: '',
  );
  return DashboardViewModel(
    expensesRepository: ExpensesRepository(client: api),
    goalsRepository: GoalsRepository(client: api),
    eventsRepository: EventsRepository(client: api),
    now: now ?? DateTime(2026, 10, 18, 15),
    clock: clock,
  );
}

MockClient _client({
  bool failEvents = false,
  Map<String, dynamic>? yearSummary,
}) => MockClient((request) async {
  if (failEvents && request.url.path == '/api/events') {
    return jsonResponse(const {'error': 'Eventos indisponíveis'}, status: 500);
  }
  switch (request.url.path) {
    case '/api/months/summary':
      return jsonResponse(yearSummary ?? _yearSummary());
    case '/api/events':
      return jsonResponse(_events());
    case '/api/goal-plan':
      return jsonResponse(_goalYear());
    case '/api/goals':
      return jsonResponse(_goals());
    case '/api/goal-templates/applicable':
      return jsonResponse({'template': _template()});
    case '/api/months/2026-10':
      return jsonResponse(_month());
    default:
      return jsonResponse(const <Object>[], status: 404);
  }
});

Map<String, dynamic> _monthStatus(ExpenseMonthStatus status) => {
  'id': 'm1',
  'month': '2026-10',
  'templateId': 't1',
  'closed': status == ExpenseMonthStatus.closed,
  'entries': <Object>[],
  'settlement': null,
  'summary': {
    'month': '2026-10',
    'status': status.name,
    'planned': 1000,
    'actual': status == ExpenseMonthStatus.closed ? 1000 : 500,
    'progressPct': status == ExpenseMonthStatus.closed ? 100 : 50,
    'over': false,
    'filledEntries': status == ExpenseMonthStatus.closed ? 10 : 5,
    'totalEntries': 10,
  },
};

/// A client whose month summary and month agree on [status].
MockClient _clientWithStatus(ExpenseMonthStatus status) => MockClient((
  request,
) async {
  switch (request.url.path) {
    case '/api/months/summary':
      return jsonResponse(_summaryWith(2026, [_monthEntry('2026-10', status)]));
    case '/api/months/2026-10':
      if (status == ExpenseMonthStatus.missing) {
        return jsonResponse(const <Object>[], status: 404);
      }
      return jsonResponse(_monthStatus(status));
    case '/api/events':
      return jsonResponse(const <Object>[]);
    case '/api/goal-plan':
      return jsonResponse(_goalYear());
    case '/api/goal-plan/2026-10':
      if (status != ExpenseMonthStatus.closed) {
        return jsonResponse(const <Object>[], status: 404);
      }
      return jsonResponse(const {
        'month': '2026-10',
        'planId': 'p1',
        'closed': true,
        'availableAmount': 1000,
        'allocations': [
          {
            'goalId': 'g1',
            'goalName': 'Viagem',
            'planned': 1000,
            'actual': 1000,
          },
        ],
        'quotas': <Object>[],
      });
    case '/api/goals':
      return jsonResponse(_goals());
    case '/api/goal-templates/applicable':
      return jsonResponse({'template': _template()});
    default:
      return jsonResponse(const <Object>[], status: 404);
  }
});

Map<String, dynamic> _yearSummaryFor(int year) => {
  'year': year,
  'planned': 0,
  'actual': 0,
  'diff': 0,
  'diffPct': 0,
  'over': false,
  'remainingMonths': 0,
  'perRemainingMonth': 0,
  'hasData': true,
  'months': [
    {
      'month': '$year-01',
      'status': 'closed',
      'planned': 0,
      'actual': 0,
      'progressPct': 0,
      'over': false,
    },
    {
      'month': '$year-12',
      'status': 'closed',
      'planned': 0,
      'actual': 0,
      'progressPct': 0,
      'over': false,
    },
  ],
};

Map<String, dynamic> _monthEntry(String month, ExpenseMonthStatus status) => {
  'month': month,
  'status': status.name,
  'planned': 0,
  'actual': 0,
  'progressPct': 0,
  'over': false,
  'filledEntries': 0,
  'totalEntries': 0,
};

Map<String, dynamic> _summaryWith(
  int year,
  List<Map<String, dynamic>> months,
) => {
  'year': year,
  'planned': 0,
  'actual': 0,
  'diff': 0,
  'diffPct': 0,
  'over': false,
  'remainingMonths': 0,
  'perRemainingMonth': 0,
  'hasData': true,
  'months': months,
};

Map<String, dynamic> _planFor(String month, ExpenseMonthStatus status) => {
  'id': 'm-$month',
  'month': month,
  'templateId': 't1',
  'closed': status == ExpenseMonthStatus.closed,
  'entries': <Object>[],
  'settlement': null,
  'summary': {
    'month': month,
    'status': status.name,
    'planned': 1000,
    'actual': 500,
    'progressPct': 50,
    'over': false,
    'filledEntries': 5,
    'totalEntries': 10,
  },
};

/// A client that serves [yearSummary] and the given month [plans] by path.
MockClient _clientWithPlans({
  required Map<String, dynamic> yearSummary,
  required Map<String, Object> plans,
}) => MockClient((request) async {
  final plan = plans[request.url.path];
  if (plan != null) {
    return jsonResponse(plan);
  }
  switch (request.url.path) {
    case '/api/months/summary':
      return jsonResponse(yearSummary);
    case '/api/events':
      return jsonResponse(const <Object>[]);
    case '/api/goal-plan':
      return jsonResponse(_goalYear());
    case '/api/goals':
      return jsonResponse(_goals());
    case '/api/goal-templates/applicable':
      return jsonResponse({'template': _template()});
    default:
      return jsonResponse(const <Object>[], status: 404);
  }
});

void main() {
  test('aggregates alerts, events and the month hero', () async {
    final viewModel = _viewModel(_client());

    await viewModel.load();

    expect(viewModel.isLoading, isFalse);
    expect(viewModel.monthSection.errorMessage, isNull);
    expect(viewModel.eventsSection.errorMessage, isNull);
    expect(viewModel.greeting, 'Boa tarde');
    final alerts = viewModel.alerts;
    expect(alerts, hasLength(2));
    expect(
      alerts.first.message,
      'O balanço de Outubro continua por fechar há 18 dias',
    );
    expect(alerts.first.month, '2026-10');
    expect(alerts.first.kind, DashboardAlertKind.toClose);
    expect(alerts.first.showInAttentionCard, isTrue);
    expect(alerts.last.message, 'Novembro ainda não criado');
    expect(alerts.last.month, '2026-11');
    expect(alerts.last.kind, DashboardAlertKind.toCreate);
    expect(alerts.last.showInAttentionCard, isFalse);
    expect(viewModel.upcomingEvents, hasLength(2));
    expect(viewModel.upcomingEvents.first.title, 'Consulta');

    expect(viewModel.month, '2026-10');
    expect(viewModel.monthSummary, isNotNull);
    expect(viewModel.monthSummary?.actual, 1240);
    expect(viewModel.monthSummary?.planned, 1500);

    expect(viewModel.yearMonths, hasLength(2));
    expect(viewModel.yearMonths.first.month, '2026-10');
    expect(viewModel.yearMonths.last.month, '2026-11');

    final ritual = viewModel.ritual;
    expect(ritual, isNotNull);
    expect(ritual?.month, '2026-10');
    expect(ritual?.expensesStatus, ExpenseMonthStatus.open);
    expect(ritual?.filledEntries, 5);
    expect(ritual?.totalEntries, 10);
    expect(ritual?.goalsStatus, ExpenseMonthStatus.missing);
    expect(ritual?.goalsReserved, 0);
    expect(ritual?.goalsPlanned, 0);
    expect(ritual?.isClosed, isFalse);
    expect(ritual?.isMissing, isFalse);
  });

  test('steps the header month and clears the summary when missing', () async {
    final viewModel = _viewModel(_client());

    await viewModel.load();

    expect(viewModel.canGoToPreviousMonth, isTrue);
    await viewModel.showPreviousMonth();

    expect(viewModel.month, '2026-09');
    expect(viewModel.monthSummary, isNull);
  });

  test('keeps the other sections when one request fails', () async {
    final viewModel = _viewModel(_client(failEvents: true));

    await viewModel.load();

    expect(viewModel.monthSummary?.actual, 1240);
    expect(viewModel.alerts, hasLength(2));
    expect(viewModel.eventsSection.errorMessage, 'Eventos indisponíveis');
    expect(viewModel.upcomingEvents, isEmpty);
    expect(viewModel.monthSection.errorMessage, isNull);
  });

  test('refresh reads the clock again', () async {
    var current = DateTime(2026, 10, 18, 15);
    final viewModel = _viewModel(_client(), now: current, clock: () => current);

    await viewModel.load();
    expect(viewModel.greeting, 'Boa tarde');
    expect(viewModel.today, DateTime(2026, 10, 18));

    current = DateTime(2026, 10, 19, 9);
    await viewModel.refresh();

    expect(viewModel.greeting, 'Bom dia');
    expect(viewModel.today, DateTime(2026, 10, 19));
  });

  test('loads the year strip for the displayed month year', () async {
    final requestedYears = <String>[];
    final client = MockClient((request) async {
      if (request.url.path == '/api/months/summary') {
        final year = request.url.queryParameters['year'] ?? '';
        requestedYears.add(year);
        return jsonResponse(_yearSummaryFor(int.parse(year)));
      }
      switch (request.url.path) {
        case '/api/events':
          return jsonResponse(const <Object>[]);
        case '/api/goal-plan':
          return jsonResponse(_goalYear());
        case '/api/goals':
          return jsonResponse(const <Object>[]);
        case '/api/goal-templates/applicable':
          return jsonResponse(const {'template': null});
        default:
          return jsonResponse(const <Object>[], status: 404);
      }
    });
    final viewModel = _viewModel(client, now: DateTime(2026, 1, 15, 12));

    await viewModel.load();
    expect(viewModel.yearMonths.first.month, '2026-01');

    await viewModel.showPreviousMonth();

    expect(viewModel.month, '2025-12');
    expect(viewModel.monthSummary, isNull);
    expect(viewModel.yearMonths.first.month, '2025-01');
    expect(requestedYears, contains('2025'));
  });

  test('reminds to close the previous open month on days 1-3', () async {
    final viewModel = _viewModel(
      _client(
        yearSummary: _summaryWith(2026, [
          _monthEntry('2026-02', ExpenseMonthStatus.open),
          _monthEntry('2026-03', ExpenseMonthStatus.closed),
        ]),
      ),
      now: DateTime(2026, 3, 3, 10),
    );

    await viewModel.load();

    final alert = viewModel.alerts.single;
    expect(alert.message, 'É altura de fazer o balanço de Fevereiro');
    expect(alert.month, '2026-02');
    expect(alert.kind, DashboardAlertKind.toClose);
  });

  test('reminds to create the previous missing month on days 1-3', () async {
    final viewModel = _viewModel(
      _client(
        yearSummary: _summaryWith(2026, [
          _monthEntry('2026-02', ExpenseMonthStatus.missing),
          _monthEntry('2026-03', ExpenseMonthStatus.closed),
        ]),
      ),
      now: DateTime(2026, 3, 1, 10),
    );

    await viewModel.load();

    final alert = viewModel.alerts.single;
    expect(alert.message, 'É altura de fazer o balanço de Fevereiro');
    expect(alert.month, '2026-02');
    expect(alert.kind, DashboardAlertKind.toCreate);
  });

  test('does not remind about the balance after day 3', () async {
    final viewModel = _viewModel(
      _client(
        yearSummary: _summaryWith(2026, [
          _monthEntry('2026-02', ExpenseMonthStatus.open),
          _monthEntry('2026-03', ExpenseMonthStatus.closed),
        ]),
      ),
      now: DateTime(2026, 3, 4, 10),
    );

    await viewModel.load();

    expect(viewModel.alerts, isEmpty);
  });

  test('does not remind about a previous month already closed', () async {
    final viewModel = _viewModel(
      _client(
        yearSummary: _summaryWith(2026, [
          _monthEntry('2026-02', ExpenseMonthStatus.closed),
          _monthEntry('2026-03', ExpenseMonthStatus.closed),
        ]),
      ),
      now: DateTime(2026, 3, 2, 10),
    );

    await viewModel.load();

    expect(viewModel.alerts, isEmpty);
  });

  test('reminds about the current open month after the threshold', () async {
    final viewModel = _viewModel(
      _client(
        yearSummary: _summaryWith(2026, [
          _monthEntry('2026-02', ExpenseMonthStatus.closed),
          _monthEntry('2026-03', ExpenseMonthStatus.open),
        ]),
      ),
      now: DateTime(2026, 3, 8, 10),
    );

    await viewModel.load();

    final alert = viewModel.alerts.single;
    expect(alert.message, 'O balanço de Março continua por fechar há 8 dias');
    expect(alert.month, '2026-03');
    expect(alert.kind, DashboardAlertKind.toClose);
    expect(alert.showInAttentionCard, isTrue);
  });

  test('does not remind about the current month at the threshold', () async {
    final viewModel = _viewModel(
      _client(
        yearSummary: _summaryWith(2026, [
          _monthEntry('2026-02', ExpenseMonthStatus.closed),
          _monthEntry('2026-03', ExpenseMonthStatus.open),
        ]),
      ),
      now: DateTime(2026, 3, 7, 10),
    );

    await viewModel.load();

    final alert = viewModel.alerts.single;
    expect(alert.message, 'Março por fechar');
    expect(alert.showInAttentionCard, isFalse);
  });

  test('does not remind about a current month already closed', () async {
    final viewModel = _viewModel(
      _client(
        yearSummary: _summaryWith(2026, [
          _monthEntry('2026-02', ExpenseMonthStatus.closed),
          _monthEntry('2026-03', ExpenseMonthStatus.closed),
        ]),
      ),
      now: DateTime(2026, 3, 10, 10),
    );

    await viewModel.load();

    expect(viewModel.alerts, isEmpty);
  });

  test('highlights the month on day 2 while it is open', () async {
    final viewModel = _viewModel(_client(), now: DateTime(2026, 10, 2, 12));

    await viewModel.load();

    expect(viewModel.highlightMonth, isTrue);
  });

  test('keeps the guide visible on day 5 while the month is open', () async {
    final viewModel = _viewModel(_client(), now: DateTime(2026, 10, 5, 12));

    await viewModel.load();

    expect(viewModel.highlightMonth, isTrue);
    expect(viewModel.monthRitual.isClosed, isFalse);
  });

  test('keeps the guide visible on day 7 while the month is open', () async {
    final viewModel = _viewModel(_client(), now: DateTime(2026, 10, 7, 12));

    await viewModel.load();

    expect(viewModel.highlightMonth, isTrue);
  });

  test('highlights the open month after the closing reminder day', () async {
    final viewModel = _viewModel(_client(), now: DateTime(2026, 10, 8, 12));

    await viewModel.load();

    expect(viewModel.highlightMonth, isTrue);
  });

  test('does not highlight a closed month on day 15', () async {
    final viewModel = _viewModel(
      _clientWithStatus(ExpenseMonthStatus.closed),
      now: DateTime(2026, 10, 15, 12),
    );

    await viewModel.load();

    expect(viewModel.highlightMonth, isFalse);
  });

  test('highlights a missing month on day 15', () async {
    final viewModel = _viewModel(
      _clientWithStatus(ExpenseMonthStatus.missing),
      now: DateTime(2026, 10, 15, 12),
    );

    await viewModel.load();

    expect(viewModel.highlightMonth, isTrue);
  });

  test('focuses the previous open month on day 2', () async {
    final viewModel = _viewModel(
      _clientWithPlans(
        yearSummary: _summaryWith(2026, [
          _monthEntry('2026-09', ExpenseMonthStatus.open),
          _monthEntry('2026-10', ExpenseMonthStatus.open),
        ]),
        plans: {
          '/api/months/2026-09': _planFor('2026-09', ExpenseMonthStatus.open),
          '/api/months/2026-10': _planFor('2026-10', ExpenseMonthStatus.open),
        },
      ),
      now: DateTime(2026, 10, 2, 12),
    );

    await viewModel.load();

    expect(viewModel.month, '2026-09');
    expect(viewModel.isBalanceFocus, isTrue);
    expect(viewModel.ritual?.month, '2026-09');
    expect(viewModel.ritual?.expensesStatus, ExpenseMonthStatus.open);
  });

  test(
    'keeps the current month on day 2 when the previous is closed',
    () async {
      final viewModel = _viewModel(
        _clientWithPlans(
          yearSummary: _summaryWith(2026, [
            _monthEntry('2026-09', ExpenseMonthStatus.closed),
            _monthEntry('2026-10', ExpenseMonthStatus.closed),
          ]),
          plans: {
            '/api/months/2026-10': _planFor(
              '2026-10',
              ExpenseMonthStatus.closed,
            ),
          },
        ),
        now: DateTime(2026, 10, 2, 12),
      );

      await viewModel.load();

      expect(viewModel.month, '2026-10');
      expect(viewModel.isBalanceFocus, isFalse);
    },
  );

  test('keeps the current month on day 8 when the previous is open', () async {
    final viewModel = _viewModel(
      _clientWithPlans(
        yearSummary: _summaryWith(2026, [
          _monthEntry('2026-09', ExpenseMonthStatus.open),
          _monthEntry('2026-10', ExpenseMonthStatus.open),
        ]),
        plans: {
          '/api/months/2026-10': _planFor('2026-10', ExpenseMonthStatus.open),
        },
      ),
      now: DateTime(2026, 10, 8, 12),
    );

    await viewModel.load();

    expect(viewModel.month, '2026-10');
    expect(viewModel.isBalanceFocus, isFalse);
  });

  test('focuses December of the previous year on January 2', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/months/summary') {
        final year = int.parse(request.url.queryParameters['year'] ?? '0');
        if (year == 2025) {
          return jsonResponse(
            _summaryWith(2025, [
              _monthEntry('2025-12', ExpenseMonthStatus.open),
            ]),
          );
        }
        return jsonResponse(
          _summaryWith(2026, [
            _monthEntry('2026-01', ExpenseMonthStatus.missing),
          ]),
        );
      }
      if (request.url.path == '/api/months/2025-12') {
        return jsonResponse(_planFor('2025-12', ExpenseMonthStatus.open));
      }
      switch (request.url.path) {
        case '/api/events':
          return jsonResponse(const <Object>[]);
        case '/api/goal-plan':
          return jsonResponse(_goalYear());
        case '/api/goals':
          return jsonResponse(_goals());
        case '/api/goal-templates/applicable':
          return jsonResponse({'template': _template()});
        default:
          return jsonResponse(const <Object>[], status: 404);
      }
    });
    final viewModel = _viewModel(client, now: DateTime(2026, 1, 2, 12));

    await viewModel.load();

    expect(viewModel.month, '2025-12');
    expect(viewModel.isBalanceFocus, isTrue);
    expect(viewModel.yearMonths, isNotEmpty);
    expect(
      viewModel.yearMonths.every((month) => month.month.startsWith('2025-')),
      isTrue,
    );
  });

  test(
    'stepping away from the balance focus shows the current month',
    () async {
      final viewModel = _viewModel(
        _clientWithPlans(
          yearSummary: _summaryWith(2026, [
            _monthEntry('2026-09', ExpenseMonthStatus.open),
            _monthEntry('2026-10', ExpenseMonthStatus.open),
          ]),
          plans: {
            '/api/months/2026-09': _planFor('2026-09', ExpenseMonthStatus.open),
            '/api/months/2026-10': _planFor('2026-10', ExpenseMonthStatus.open),
          },
        ),
        now: DateTime(2026, 10, 2, 12),
      );

      await viewModel.load();
      expect(viewModel.month, '2026-09');
      expect(viewModel.isBalanceFocus, isTrue);

      await viewModel.showNextMonth();

      expect(viewModel.month, '2026-10');
      expect(viewModel.isBalanceFocus, isFalse);
    },
  );
}
