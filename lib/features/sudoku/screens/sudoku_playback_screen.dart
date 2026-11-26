import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../app/controllers/app_controller.dart';
import '../models/sudoku_puzzle.dart';
import '../models/sudoku_solve_event.dart';
import '../models/sudoku_solve_result.dart';
import '../services/sudoku_event_player.dart';

class SudokuPlaybackScreen extends StatefulWidget {
  const SudokuPlaybackScreen({
    required this.title,
    required this.puzzle,
    required this.result,
    super.key,
  });

  final String title;
  final SudokuPuzzle puzzle;
  final SudokuSolveResult result;

  @override
  State<SudokuPlaybackScreen> createState() => _SudokuPlaybackScreenState();
}

class _SudokuPlaybackScreenState extends State<SudokuPlaybackScreen>
    with TickerProviderStateMixin {
  late final SudokuEventPlayer _player;
  late final AnimationController _playbackClock;
  late final AnimationController _cellPulse;
  late final Animation<double> _cellScale;
  bool _isPlaying = false;
  double _speed = 1;

  @override
  void initState() {
    super.initState();
    _speed = Get.find<AppController>().animationSpeed.value;
    _player = SudokuEventPlayer(
      puzzle: widget.puzzle,
      result: widget.result,
    );
    _playbackClock = AnimationController(
      vsync: this,
      duration: _stepDuration,
    )..addStatusListener(_onClockStatus);
    _cellPulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
    _cellScale = Tween<double>(begin: 0.82, end: 1).animate(
      CurvedAnimation(parent: _cellPulse, curve: Curves.easeOutBack),
    );
  }

  Duration get _stepDuration => Duration(
        milliseconds: (1000 / _speed.clamp(0.5, 3.5)).round(),
      );

  SudokuSolveEvent? get _event => _player.currentEvent;

  void _onClockStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _isPlaying) {
      _advancePlayback();
    }
  }

  void _advancePlayback() {
    final event = _player.stepForward();
    if (event == null) {
      _stopPlayback();
      return;
    }
    setState(() {});
    _pulseActiveCell();
    if (_player.isComplete) {
      _stopPlayback();
    } else {
      _playbackClock.forward(from: 0);
    }
  }

  void _pulseActiveCell() {
    if (_event?.row != null && _event?.column != null) {
      _cellPulse.forward(from: 0);
    }
  }

  void _togglePlayback() {
    if (_isPlaying) {
      _stopPlayback();
      return;
    }
    if (_speed >= 4) {
      _player.seek(_player.eventCount - 1);
      setState(() {});
      return;
    }
    if (_player.isComplete) {
      _player.restart();
      setState(() {});
    }
    setState(() => _isPlaying = true);
    _playbackClock
      ..duration = _stepDuration
      ..forward(from: 0);
  }

  void _stopPlayback() {
    _playbackClock.stop();
    if (mounted) setState(() => _isPlaying = false);
  }

  void _nextStep() {
    _stopPlayback();
    if (_player.stepForward() == null) return;
    _provideHapticFeedback();
    setState(() {});
    _pulseActiveCell();
  }

  void _previousStep() {
    _stopPlayback();
    _player.stepBackward();
    _provideHapticFeedback();
    setState(() {});
    _pulseActiveCell();
  }

  void _restart() {
    _stopPlayback();
    _player.restart();
    _cellPulse.reset();
    setState(() {});
  }

  void _seek(double value) {
    _stopPlayback();
    _player.seek(value.round() - 1);
    setState(() {});
  }

  void _changeSpeed(double? value) {
    if (value == null) return;
    setState(() => _speed = value);
    _saveSpeed(value);
    if (value >= 4 && _isPlaying) {
      _playbackClock.stop();
      _player.seek(_player.eventCount - 1);
      setState(() => _isPlaying = false);
      return;
    }
    if (_isPlaying) {
      _playbackClock
        ..stop()
        ..duration = _stepDuration
        ..forward(from: 0);
    } else {
      _playbackClock.duration = _stepDuration;
    }
  }

  void _provideHapticFeedback() {
    if (Get.find<AppController>().hapticFeedback.value) {
      HapticFeedback.selectionClick();
    }
  }

  Future<void> _saveSpeed(double value) async {
    try {
      await Get.find<AppController>().setAnimationSpeed(value);
    } catch (error) {
      Get.snackbar('Animation speed was not saved', '$error');
    }
  }

  @override
  void dispose() {
    _playbackClock
      ..removeStatusListener(_onClockStatus)
      ..dispose();
    _cellPulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;
    final eventCount = _player.eventCount;
    final sliderValue =
        (_player.currentIndex + 1).clamp(0, eventCount).toDouble();
    final progress = eventCount == 0 ? 0.0 : sliderValue / eventCount;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Text(
              _player.isComplete ? 'Replay complete' : 'Solving, step by step',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(_completionSummary),
            const SizedBox(height: 16),
            _buildLegend(context),
            const SizedBox(height: 12),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: colorScheme.onSurface,
                        width: 2,
                      ),
                    ),
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: 81,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 9,
                      ),
                      itemBuilder: (context, index) {
                        final row = index ~/ 9;
                        final column = index % 9;
                        final given = _isGiven(row, column);
                        final active =
                            event?.row == row && event?.column == column;
                        final isDeadEnd =
                            active && event?.type == SudokuSolveEventType.deadEnd;
                        final isCandidate =
                            active &&
                            event?.type ==
                                SudokuSolveEventType.candidateChecked;
                        final candidateValue =
                            isCandidate ? event?.value : null;
                        final value = _player.displayedValues[index];
                        final displayValue = candidateValue ?? value;
                        final background = isDeadEnd
                            ? colorScheme.errorContainer
                            : active
                                ? colorScheme.tertiaryContainer
                                : given
                                    ? colorScheme.surface
                                    : colorScheme.primaryContainer;
                        final textColor = isDeadEnd
                            ? colorScheme.onErrorContainer
                            : isCandidate
                                ? colorScheme.onTertiaryContainer
                                : given
                                    ? colorScheme.onSurface
                                    : colorScheme.onPrimaryContainer;
                        final cell = Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: background,
                            border: Border(
                              right: BorderSide(
                                color: colorScheme.outlineVariant,
                                width: column == 8 ? 0 : 0.45,
                              ),
                              bottom: BorderSide(
                                color: colorScheme.outlineVariant,
                                width: row == 8 ? 0 : 0.45,
                              ),
                              left: BorderSide(
                                color: colorScheme.onSurface,
                                width: column % 3 == 0 ? 1.5 : 0,
                              ),
                              top: BorderSide(
                                color: colorScheme.onSurface,
                                width: row % 3 == 0 ? 1.5 : 0,
                              ),
                            ),
                          ),
                          child: Text(
                            displayValue == 0 ? '' : '$displayValue',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: textColor,
                                  fontStyle: isCandidate
                                      ? FontStyle.italic
                                      : FontStyle.normal,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        );
                        return active
                            ? ScaleTransition(scale: _cellScale, child: cell)
                            : cell;
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          event?.type == SudokuSolveEventType.deadEnd
                              ? Icons.warning_amber_rounded
                              : event?.type == SudokuSolveEventType.solutionFound
                                  ? Icons.check_circle_outline
                                  : Icons.psychology_outlined,
                          color: event?.type == SudokuSolveEventType.deadEnd
                              ? colorScheme.error
                              : colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _stepTitle(event),
                            style:
                                Theme.of(context).textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                          ),
                        ),
                        Text(
                          '${eventCount == 0 ? 0 : sliderValue.round()} / $eventCount',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      event?.explanation ??
                          'The solver recorded no steps for this puzzle.',
                    ),
                    if (event?.candidates.isNotEmpty ?? false) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 6),
                            child: Text('Candidates:'),
                          ),
                          for (final candidate in event!.candidates)
                            _CandidateChip(
                              value: candidate,
                              selected: candidate == event.value,
                            ),
                        ],
                      ),
                    ],
                    if (eventCount > 0) ...[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(value: progress),
                      Slider(
                        min: 0,
                        max: eventCount.toDouble(),
                        value: sliderValue,
                        onChanged: _seek,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            _buildControls(context, eventCount),
          ],
        ),
      ),
    );
  }

  String get _completionSummary => switch (widget.result.status) {
        SudokuSolveStatus.invalidPuzzle =>
          'The clue grid contains invalid Sudoku values.',
        SudokuSolveStatus.unsolvable =>
          'No solution satisfies all of the entered clues.',
        SudokuSolveStatus.uniqueSolution => _player.isComplete
            ? 'The recorded search is complete. The verified solution is shown.'
            : 'Follow the solver’s recorded decisions and backtracking.',
        SudokuSolveStatus.multipleSolutions => _player.isComplete
            ? 'Multiple solutions exist. The first verified solution is shown.'
            : 'This puzzle has multiple solutions; the trace follows the first found.',
      };

  String _stepTitle(SudokuSolveEvent? event) {
    if (event == null) return 'Ready to replay';
    return switch (event.type) {
      SudokuSolveEventType.candidateChecked => 'Check a candidate',
      SudokuSolveEventType.valuePlaced => 'Place a value',
      SudokuSolveEventType.deadEnd => 'Backtrack',
      SudokuSolveEventType.valueRemoved => 'Remove a trial value',
      SudokuSolveEventType.solutionFound => 'Solution found',
      SudokuSolveEventType.searchCompleted => 'Search complete',
    };
  }

  bool _isGiven(int row, int column) {
    final value = widget.puzzle.grid[row][column];
    return value != null && value != 0;
  }

  Widget _buildLegend(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 12,
      runSpacing: 6,
      children: [
        _LegendItem(
          color: colorScheme.surfaceContainerHighest,
          label: 'Original clue',
        ),
        _LegendItem(
          color: colorScheme.primaryContainer,
          label: 'Solver value',
        ),
        _LegendItem(
          color: colorScheme.tertiaryContainer,
          label: 'Active cell',
        ),
      ],
    );
  }

  Widget _buildControls(BuildContext context, int eventCount) {
    final canStep = eventCount > 0;
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        IconButton.outlined(
          onPressed: canStep && _player.currentIndex >= 0
              ? _previousStep
              : null,
          tooltip: 'Previous step',
          icon: const Icon(Icons.skip_previous_rounded),
        ),
        FilledButton.icon(
          onPressed: canStep ? _togglePlayback : null,
          icon: Icon(
            _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          ),
          label: Text(
            _isPlaying
                ? 'Pause'
                : _player.isComplete
                    ? 'Replay'
                    : 'Play',
          ),
        ),
        IconButton.outlined(
          onPressed:
              canStep && !_player.isComplete ? _nextStep : null,
          tooltip: 'Next step',
          icon: const Icon(Icons.skip_next_rounded),
        ),
        IconButton.outlined(
          onPressed: canStep && !_player.isComplete
              ? () => _seek(eventCount.toDouble())
              : null,
          tooltip: 'Skip to completion',
          icon: const Icon(Icons.fast_forward_rounded),
        ),
        IconButton.outlined(
          onPressed: canStep ? _restart : null,
          tooltip: 'Restart',
          icon: const Icon(Icons.restart_alt_rounded),
        ),
        DropdownButton<double>(
          value: _speed,
          onChanged: _changeSpeed,
          items: const <double>[0.5, 1, 1.5, 2, 2.5, 3, 3.5, 4]
              .map((speed) => DropdownMenuItem<double>(
                    value: speed,
                    child: Text(_speedLabel(speed)),
                  ))
              .toList(growable: false),
        ),
      ],
    );
  }

  String _speedLabel(double speed) => switch (speed) {
        0.5 => 'Slow',
        1 => 'Normal',
        1.5 => '1.5×',
        2 => 'Fast',
        2.5 => '2.5×',
        3 => '3×',
        3.5 => '3.5×',
        4 => 'Instant',
        _ => '${speed.toStringAsFixed(1)}×',
      };
}

class _CandidateChip extends StatelessWidget {
  const _CandidateChip({required this.value, required this.selected});

  final int value;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text('$value'),
      backgroundColor: selected
          ? Theme.of(context).colorScheme.tertiary
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      labelStyle: selected
          ? TextStyle(color: Theme.of(context).colorScheme.onTertiary)
          : null,
      visualDensity: VisualDensity.compact,
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: Theme.of(context).colorScheme.outline),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }

}
