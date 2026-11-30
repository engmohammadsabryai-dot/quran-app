import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/compensation_calculator.dart';
import '../../../core/utils/quran_progress.dart';
import '../../../domain/models/daily_task.dart';
import '../../../domain/models/memorization_plan.dart';
import '../../../domain/repositories/i_plan_repository.dart';
import '../../../domain/repositories/i_task_repository.dart';
import 'plan_event.dart';
import 'plan_state.dart';

class PlanBloc extends Bloc<PlanEvent, PlanState> {
  final IPlanRepository _planRepository;
  final ITaskRepository _taskRepository;

  StreamSubscription? _plansSubscription;
  StreamSubscription? _tasksSubscription;
  String? _currentUserId;
  int _loadGeneration = 0;

  PlanBloc({required this._planRepository, required this._taskRepository})
    : super(const PlanState(isLoading: true)) {
    on<LoadPlanForUserEvent>(_onLoadPlanForUser);
    on<CreateNewPlanEvent>(_onCreateNewPlan);
    on<ToggleTaskCompletedEvent>(_onToggleTaskCompleted);
    on<TogglePrayerCheckoffEvent>(_onTogglePrayerCheckoff);
    on<ApplyCompensationStrategyEvent>(_onApplyCompensation);
    on<_TasksUpdatedInternalEvent>(_onTasksUpdatedInternal);
  }

  void _onTasksUpdatedInternal(
    _TasksUpdatedInternalEvent event,
    Emitter<PlanState> emit,
  ) {
    if (event.generation != _loadGeneration) return;
    emit(
      PlanState(
        activePlan: event.plan,
        tasks: event.tasks,
        todayTask: event.todayTask,
        delayedTasks: event.delayedTasks,
        analytics: event.analytics ?? const PlanState().analytics,
        isLoading: false,
      ),
    );
  }

  void _onLoadPlanForUser(LoadPlanForUserEvent event, Emitter<PlanState> emit) {
    if (_currentUserId == event.userId && state.activePlan != null) return;
    _currentUserId = event.userId;
    final generation = ++_loadGeneration;
    emit(const PlanState(isLoading: true));

    _plansSubscription?.cancel();
    _tasksSubscription?.cancel();

    _plansSubscription = _planRepository.watchPlansForUser(event.userId).listen(
      (plans) {
        if (generation != _loadGeneration || isClosed) return;
        if (plans.isEmpty) {
          _tasksSubscription?.cancel();
          add(
            _TasksUpdatedInternalEvent(
              generation: generation,
              tasks: const [],
              delayedTasks: const [],
            ),
          );
          return;
        }

        final active = plans.first;
        _watchTasks(active, generation);
      },
    );
  }

  void _watchTasks(MemorizationPlan plan, int generation) {
    _tasksSubscription?.cancel();
    _tasksSubscription = _taskRepository.watchTasksForPlan(plan.planId).listen((
      tasks,
    ) {
      if (generation != _loadGeneration || isClosed) return;
      tasks = List<DailyTask>.from(tasks)
        ..sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      // Find today's task or next uncompleted task
      DailyTask? todayT;
      try {
        todayT = tasks.firstWhere(
          (t) {
            final d = t.scheduledDate;
            return !t.isCompleted &&
                d.year == today.year &&
                d.month == today.month &&
                d.day == today.day;
          },
          orElse: () => tasks.firstWhere(
            (t) => !t.isCompleted,
            orElse: () => tasks.first,
          ),
        );
      } catch (_) {
        todayT = tasks.isNotEmpty ? tasks.first : null;
      }

      // Delayed tasks
      final delayed = tasks.where((t) => t.isDelayed(now)).toList();

      // Live Analytics
      final analytics = AnalyticsSummary.calculate(
        completedQuarterCount: countMemorizedQuarters(tasks),
        allTasks: tasks,
        isCompleted: (t) => (t as DailyTask).isCompleted,
        getScheduledDate: (t) => (t as DailyTask).scheduledDate,
        getQuarterCount: (t) => (t as DailyTask).quarterIndex != null ? 1 : 0,
      );

      add(
        _TasksUpdatedInternalEvent(
          generation: generation,
          plan: plan,
          tasks: tasks,
          todayTask: todayT,
          delayedTasks: delayed,
          analytics: analytics,
        ),
      );
    });
  }

  Future<void> _onCreateNewPlan(
    CreateNewPlanEvent event,
    Emitter<PlanState> emit,
  ) async {
    try {
      await _planRepository.createPlan(event.plan);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'فشل في إنشاء الخطة: $e'));
    }
  }

  Future<void> _onToggleTaskCompleted(
    ToggleTaskCompletedEvent event,
    Emitter<PlanState> emit,
  ) async {
    try {
      final updated = event.task.copyWith(
        isCompleted: !event.task.isCompleted,
        completedAt: !event.task.isCompleted ? DateTime.now() : null,
      );
      await _taskRepository.updateTask(updated);
    } catch (_) {
      emit(state.copyWith(errorMessage: 'تعذر حفظ التقدم. حاول مرة أخرى.'));
    }
  }

  Future<void> _onTogglePrayerCheckoff(
    TogglePrayerCheckoffEvent event,
    Emitter<PlanState> emit,
  ) async {
    try {
      await _taskRepository.togglePrayerCheckoff(
        event.taskId,
        event.prayerIndex,
        event.isCompleted,
      );
    } catch (_) {
      emit(state.copyWith(errorMessage: 'تعذر حفظ التقدم. حاول مرة أخرى.'));
    }
  }

  Future<void> _onApplyCompensation(
    ApplyCompensationStrategyEvent event,
    Emitter<PlanState> emit,
  ) async {
    try {
      final currentTasks = state.tasks;
      if (currentTasks.isEmpty) return;

      CompensationResult result;

      switch (event.strategy) {
        case CompensationStrategyType.intensiveFridayCatchUp:
          result = SmartCompensationEngine.applyFridayCatchUp<DailyTask>(
            tasks: currentTasks,
            isCompleted: (t) => t.isCompleted,
            getScheduledDate: (t) => t.scheduledDate,
            copyWithNewSchedule: (t, newDate, note) =>
                t.copyWith(scheduledDate: newDate, compensationNote: note),
          );
          break;

        case CompensationStrategyType.gradualSplit:
          result = SmartCompensationEngine.applyGradualSplit<DailyTask>(
            tasks: currentTasks,
            isCompleted: (t) => t.isCompleted,
            getScheduledDate: (t) => t.scheduledDate,
            copyWithNewSchedule: (t, date, note) =>
                t.copyWith(scheduledDate: date, compensationNote: note),
          );
          break;

        case CompensationStrategyType.scheduleTimelineShift:
          final days = event.shiftDays ?? 1;
          result = SmartCompensationEngine.applyTimelineShift<DailyTask>(
            tasks: currentTasks,
            isCompleted: (t) => t.isCompleted,
            getScheduledDate: (t) => t.scheduledDate,
            copyWithNewSchedule: (t, newDate) =>
                t.copyWith(scheduledDate: newDate),
            delayedDays: days,
          );
          break;
      }

      if (result.affectedTasksCount > 0) {
        await _taskRepository.updateTasksBatch(
          result.updatedTasks.cast<DailyTask>(),
        );
        emit(state.copyWith(compensationMessage: result.description));
      } else {
        emit(state.copyWith(compensationMessage: result.description));
      }
    } catch (_) {
      emit(
        state.copyWith(errorMessage: 'تعذر حفظ خطة التعويض. حاول مرة أخرى.'),
      );
    }
  }

  @override
  Future<void> close() {
    _plansSubscription?.cancel();
    _tasksSubscription?.cancel();
    return super.close();
  }
}

class _TasksUpdatedInternalEvent extends PlanEvent {
  final int generation;
  final MemorizationPlan? plan;
  final List<DailyTask> tasks;
  final DailyTask? todayTask;
  final List<DailyTask> delayedTasks;
  final AnalyticsSummary? analytics;

  const _TasksUpdatedInternalEvent({
    required this.generation,
    this.plan,
    required this.tasks,
    this.todayTask,
    required this.delayedTasks,
    this.analytics,
  });

  @override
  List<Object?> get props => [
    generation,
    plan,
    tasks,
    todayTask,
    delayedTasks,
    analytics,
  ];
}
