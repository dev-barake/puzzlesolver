import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../app/controllers/app_controller.dart';
import '../models/word_search_puzzle.dart';
import '../models/word_search_solution.dart';
import '../models/word_search_solve_result.dart';
import '../services/word_search_event_player.dart';

class WordSearchPlaybackScreen extends StatefulWidget {
  const WordSearchPlaybackScreen({
    required this.puzzle,
    required this.result,
    super.key,
  });

  final WordSearchPuzzle puzzle;
  final WordSearchSolveResult result;

  @override
  State<WordSearchPlaybackScreen> createState() =>
      _WordSearchPlaybackScreenState();
}

class _WordSearchPlaybackScreenState extends State<WordSearchPlaybackScreen>
    with TickerProviderStateMixin {
  static const _pathColors = [
    Color(0xFF3F51B5),
    Color(0xFFE65100),
    Color(0xFF00796B),
    Color(0xFFAD1457),
    Color(0xFF6A1B9A),
    Color(0xFF558B2F),
    Color(0xFF0277BD),
    Color(0xFF8D6E00),
  ];

  late final WordSearchEventPlayer _player;
  late final AnimationController _clock;
  late final AnimationController _lineReveal;
  bool _isPlaying = false;
  double _speed = 1;

  Duration get _stepDuration => Duration(
        milliseconds: (650 / _speed.clamp(0.5, 3.5)).round(),
      );

  @override
  void initState() {
    super.initState();
    _speed = Get.find<AppController>().animationSpeed.value;
    _player = WordSearchEventPlayer(result: widget.result);
    _clock = AnimationController(vsync: this, duration: _stepDuration)
      ..addStatusListener(_onClockStatus);
    _lineReveal = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    );
  }

  void _onClockStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _isPlaying) {
      _advance();
    }
  }

  void _advance() {
    final event = _player.stepForward();
    if (event == null) {
      _stop();
      return;
    }
    setState(() {});
    if (event.type == WordSearchSolveEventType.letterMatched ||
        event.type == WordSearchSolveEventType.candidateStarted ||
        event.type == WordSearchSolveEventType.wordFound) {
      _lineReveal.forward(from: 0);
    }
    if (_player.isComplete) {
      _stop();
    } else {
      _clock.forward(from: 0);
    }
  }

  void _togglePlay() {
    if (_isPlaying) {
      _stop();
      return;
    }
    if (_speed >= 4) {
      _player.seek(_player.eventCount - 1);
      setState(() {});
      _lineReveal.forward(from: 0);
      return;
    }
    if (_player.isComplete) {
      _player.restart();
      setState(() {});
    }
    setState(() => _isPlaying = true);
    _clock
      ..duration = _stepDuration
      ..forward(from: 0);
  }

  void _stop() {
    _clock.stop();
    if (mounted) setState(() => _isPlaying = false);
  }

  void _next() {
    _stop();
    if (_player.stepForward() == null) return;
    _provideHapticFeedback();
    setState(() {});
    _lineReveal.forward(from: 0);
  }

  void _previous() {
    _stop();
    _player.stepBackward();
    _provideHapticFeedback();
    setState(() {});
    _lineReveal.forward(from: 0);
  }

  void _restart() {
    _stop();
    _player.restart();
    _lineReveal.reset();
    setState(() {});
  }

  void _seek(double value) {
    _stop();
    _player.seek(value.round() - 1);
    setState(() {});
    _lineReveal.forward(from: 0);
  }

  void _changeSpeed(double? value) {
    if (value == null) return;
    setState(() => _speed = value);
    _saveSpeed(value);
    if (value >= 4 && _isPlaying) {
      _clock.stop();
      _player.seek(_player.eventCount - 1);
      setState(() => _isPlaying = false);
      _lineReveal.forward(from: 0);
      return;
    }
    if (_isPlaying) {
      _clock
        ..stop()
        ..duration = _stepDuration
        ..forward(from: 0);
    } else {
      _clock.duration = _stepDuration;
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
    _clock
      ..removeStatusListener(_onClockStatus)
      ..dispose();
    _lineReveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final event = _player.currentEvent;
    final eventCount = _player.eventCount;
    final sliderValue =
        (_player.currentIndex + 1).clamp(0, eventCount).toDouble();
    final foundPaths = _player.foundPaths;
    final candidatePath = _player.candidatePath;
    final wordStatuses = _player.wordStatuses;
    final colors = _pathColorsByWord(foundPaths);
    final activeWordIndex = _player.activeWordIndex;
    final foundCount = wordStatuses.values
        .where((status) => status == WordSearchWordStatus.found)
        .length;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Word Search replay')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Text(
              _player.isComplete ? 'Search complete' : 'Watch the search',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              _player.isComplete
                  ? '$foundCount words found.'
                  : 'Follow each candidate path and see how matches are confirmed.',
            ),
            const SizedBox(height: 16),
            Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: colorScheme.onSurface, width: 2),
                  ),
                  child: SizedBox(
                    width: widget.puzzle.columns * 36.0,
                    height: widget.puzzle.rows * 36.0,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount:
                              widget.puzzle.rows * widget.puzzle.columns,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: widget.puzzle.columns,
                          ),
                          itemBuilder: (context, index) {
                            final row = index ~/ widget.puzzle.columns;
                            final column = index % widget.puzzle.columns;
                            final coordinate =
                                WordSearchCoordinate(row, column);
                            final foundColor =
                                _foundColorFor(coordinate, foundPaths, colors);
                            final active = candidatePath.contains(coordinate);
                            final cellColor = _player.candidateRejected &&
                                    active
                                ? colorScheme.errorContainer
                                : active
                                    ? colorScheme.tertiaryContainer
                                    : foundColor?.withValues(alpha: 0.22);
                            return Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: cellColor,
                                border: Border.all(
                                  color: active && _player.candidateRejected
                                      ? colorScheme.error
                                      : foundColor ??
                                          colorScheme.outlineVariant,
                                  width: active || foundColor != null ? 1 : 0.6,
                                ),
                              ),
                              child: Text(
                                widget.puzzle.grid[row][column],
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(
                                      color: active &&
                                              _player.candidateRejected
                                          ? colorScheme.onErrorContainer
                                          : colorScheme.onSurface,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                            );
                          },
                        ),
                        IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _lineReveal,
                            builder: (context, child) => CustomPaint(
                              painter: _WordPathPainter(
                                rows: widget.puzzle.rows,
                                columns: widget.puzzle.columns,
                                foundPaths: foundPaths,
                                candidatePath: candidatePath,
                                candidateColor: _player.candidateRejected
                                    ? colorScheme.error
                                    : colorScheme.tertiary,
                                colorForWord: (index) =>
                                    colors[index] ?? colorScheme.primary,
                                progress: _lineReveal.value,
                              ),
                            ),
                          ),
                        ),
                      ],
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
                          _eventIcon(event),
                          color: event?.type ==
                                  WordSearchSolveEventType.candidateRejected
                              ? colorScheme.error
                              : colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _eventTitle(event),
                            style:
                                Theme.of(context).textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                          ),
                        ),
                        Text(
                          '$sliderValue / $eventCount',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      event?.explanation ??
                          'Press play to follow the solver’s recorded search.',
                    ),
                    if (event != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Searching for ${event.word}',
                        style: TextStyle(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (event.matchedLetters > 0)
                        Text(
                          '${event.matchedLetters} of ${event.word.length} letters matched',
                        ),
                    ],
                    if (eventCount > 0) ...[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: sliderValue / eventCount,
                      ),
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
            const SizedBox(height: 16),
            Text(
              'Word list',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            for (var index = 0; index < widget.puzzle.words.length; index++)
              _PlaybackWordTile(
                word: widget.puzzle.words[index],
                status: wordStatuses[index],
                isActive: activeWordIndex == index,
                color: colors[index],
              ),
            if (widget.result.eventsTruncated) ...[
              const SizedBox(height: 8),
              const Text(
                'The recorded trace reached its safety limit. Playback includes events recorded before the limit.',
              ),
            ],
            const SizedBox(height: 12),
            _buildControls(context, eventCount),
          ],
        ),
      ),
    );
  }

  Map<int, Color> _pathColorsByWord(
    Map<int, WordSearchWordPath> foundPaths,
  ) {
    final colors = <int, Color>{};
    var colorIndex = 0;
    for (final wordIndex in foundPaths.keys) {
      colors[wordIndex] = _pathColors[colorIndex % _pathColors.length];
      colorIndex++;
    }
    final activeIndex = _player.activeWordIndex;
    if (activeIndex != null && !colors.containsKey(activeIndex)) {
      colors[activeIndex] = _pathColors[colorIndex % _pathColors.length];
    }
    return colors;
  }

  Color? _foundColorFor(
    WordSearchCoordinate coordinate,
    Map<int, WordSearchWordPath> foundPaths,
    Map<int, Color> colors,
  ) {
    for (final entry in foundPaths.entries) {
      if (entry.value.cells.contains(coordinate)) return colors[entry.key];
    }
    return null;
  }

  String _eventTitle(WordSearchSolveEvent? event) {
    if (event == null) return 'Ready to replay';
    return switch (event.type) {
      WordSearchSolveEventType.wordStarted => 'Start searching',
      WordSearchSolveEventType.candidateStarted => 'Check a possible start',
      WordSearchSolveEventType.letterMatched => 'Match the next letter',
      WordSearchSolveEventType.candidateRejected => 'Try another direction',
      WordSearchSolveEventType.wordFound => 'Word found',
      WordSearchSolveEventType.wordMissing => 'Word not found',
    };
  }

  IconData _eventIcon(WordSearchSolveEvent? event) {
    if (event == null) return Icons.search_rounded;
    return switch (event.type) {
      WordSearchSolveEventType.wordStarted => Icons.manage_search_rounded,
      WordSearchSolveEventType.candidateStarted => Icons.adjust_rounded,
      WordSearchSolveEventType.letterMatched => Icons.check_circle_outline,
      WordSearchSolveEventType.candidateRejected => Icons.close_rounded,
      WordSearchSolveEventType.wordFound => Icons.check_circle_rounded,
      WordSearchSolveEventType.wordMissing => Icons.search_off_rounded,
    };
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
          onPressed: canStep && _player.currentIndex >= 0 ? _previous : null,
          tooltip: 'Previous step',
          icon: const Icon(Icons.skip_previous_rounded),
        ),
        FilledButton.icon(
          onPressed: canStep ? _togglePlay : null,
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
          onPressed: canStep && !_player.isComplete ? _next : null,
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

class _PlaybackWordTile extends StatelessWidget {
  const _PlaybackWordTile({
    required this.word,
    required this.status,
    required this.isActive,
    required this.color,
  });

  final String word;
  final WordSearchWordStatus? status;
  final bool isActive;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: isActive ? colorScheme.secondaryContainer : null,
      child: ListTile(
        dense: true,
        leading: Icon(
          status == WordSearchWordStatus.found
              ? Icons.check_circle
              : status == WordSearchWordStatus.missing
                  ? Icons.search_off
                  : isActive
                      ? Icons.manage_search
                      : Icons.circle_outlined,
          color: status == WordSearchWordStatus.found
              ? color
              : status == WordSearchWordStatus.missing
                  ? colorScheme.error
                  : null,
        ),
        title: Text(
          word,
          style: TextStyle(
            decoration: status == WordSearchWordStatus.found
                ? TextDecoration.lineThrough
                : null,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.normal,
          ),
        ),
        trailing: status == WordSearchWordStatus.found
            ? const Text('Found')
            : status == WordSearchWordStatus.missing
                ? const Text('Not found')
                : null,
      ),
    );
  }
}

class _WordPathPainter extends CustomPainter {
  const _WordPathPainter({
    required this.rows,
    required this.columns,
    required this.foundPaths,
    required this.candidatePath,
    required this.candidateColor,
    required this.colorForWord,
    required this.progress,
  });

  final int rows;
  final int columns;
  final Map<int, WordSearchWordPath> foundPaths;
  final List<WordSearchCoordinate> candidatePath;
  final Color candidateColor;
  final Color Function(int wordIndex) colorForWord;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final cellWidth = size.width / columns;
    final cellHeight = size.height / rows;

    Offset centerOf(WordSearchCoordinate cell) => Offset(
          (cell.column + 0.5) * cellWidth,
          (cell.row + 0.5) * cellHeight,
        );

    for (final entry in foundPaths.entries) {
      _drawPath(
        canvas,
        entry.value.cells,
        colorForWord(entry.key),
        1,
        cellWidth,
        centerOf,
      );
    }
    if (candidatePath.isNotEmpty) {
      _drawPath(
        canvas,
        candidatePath,
        candidateColor,
        progress,
        cellWidth,
        centerOf,
      );
    }
  }

  void _drawPath(
    Canvas canvas,
    List<WordSearchCoordinate> cells,
    Color color,
    double reveal,
    double cellWidth,
    Offset Function(WordSearchCoordinate) centerOf,
  ) {
    if (cells.isEmpty) return;
    final edgeProgress = (cells.length - 1) * reveal;
    final completeEdges = edgeProgress.floor();
    final partialEdge = edgeProgress - completeEdges;
    final path = Path()..moveTo(centerOf(cells.first).dx, centerOf(cells.first).dy);
    for (var index = 1; index < cells.length && index <= completeEdges; index++) {
      final point = centerOf(cells[index]);
      path.lineTo(point.dx, point.dy);
    }
    if (completeEdges < cells.length - 1 && partialEdge > 0) {
      final from = centerOf(cells[completeEdges]);
      final to = centerOf(cells[completeEdges + 1]);
      path.lineTo(
        from.dx + (to.dx - from.dx) * partialEdge,
        from.dy + (to.dy - from.dy) * partialEdge,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = (cellWidth * 0.14).clamp(2, 6).toDouble(),
    );

    final pointCountVisible = (cells.length * reveal).ceil().clamp(1, cells.length);
    for (final cell in cells.take(pointCountVisible)) {
      canvas.drawCircle(
        centerOf(cell),
        (cellWidth * 0.1).clamp(1.5, 4).toDouble(),
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WordPathPainter oldDelegate) =>
      oldDelegate.rows != rows ||
      oldDelegate.columns != columns ||
      oldDelegate.foundPaths != foundPaths ||
      oldDelegate.candidatePath != candidatePath ||
      oldDelegate.candidateColor != candidateColor ||
      oldDelegate.progress != progress;
}
