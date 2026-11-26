import 'dart:io';

import 'package:flutter/material.dart';

import '../models/word_search_puzzle.dart';
import '../models/word_search_solution.dart';
import '../models/word_search_solve_result.dart';
import 'word_search_playback_screen.dart';

class WordSearchSolutionScreen extends StatelessWidget {
  const WordSearchSolutionScreen({
    required this.puzzle,
    required this.result,
    this.originalImagePath,
    super.key,
  });

  final WordSearchPuzzle puzzle;
  final WordSearchSolveResult result;
  final String? originalImagePath;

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

  Map<WordSearchCoordinate, Color> get _cellColors {
    final colors = <WordSearchCoordinate, Color>{};
    for (var index = 0; index < result.results.length; index++) {
      final wordResult = result.results[index];
      final path = wordResult.path;
      if (path == null) continue;
      final color = _pathColors[index % _pathColors.length];
      for (final coordinate in path.cells) {
        colors.putIfAbsent(coordinate, () => color);
      }
    }
    return colors;
  }

  @override
  Widget build(BuildContext context) {
    final colors = _cellColors;
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Word Search solution')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              result.status == WordSearchSolveStatus.invalidPuzzle
                  ? 'Puzzle needs correction'
                  : result.status == WordSearchSolveStatus.allFound
                      ? 'All words found'
                      : 'Search complete',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              result.status == WordSearchSolveStatus.invalidPuzzle
                  ? 'Correct the grid or word list, then try solving again.'
                  : 'Found ${result.foundCount} of ${result.results.length} words.',
            ),
            if (originalImagePath != null) ...[
              const SizedBox(height: 16),
              Text(
                'Original image',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Image.file(
                  File(originalImagePath!),
                  height: 240,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('The saved original image is unavailable.'),
                  ),
                ),
              ),
            ],
            if (result.issues.isNotEmpty) ...[
              const SizedBox(height: 12),
              for (final issue in result.issues)
                Text(
                  '• ${issue.message}',
                  style: TextStyle(color: colorScheme.error),
                ),
            ],
            if (result.isValid) ...[
              if (result.events.isNotEmpty) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => WordSearchPlaybackScreen(
                          puzzle: puzzle,
                          result: result,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  label: const Text('Watch solving steps'),
                ),
              ],
              const SizedBox(height: 18),
              Text(
                'Highlighted paths',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              Center(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: colorScheme.onSurface, width: 2),
                    ),
                    child: SizedBox(
                      width: puzzle.columns * 36.0,
                      height: puzzle.rows * 36.0,
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: puzzle.rows * puzzle.columns,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: puzzle.columns,
                        ),
                        itemBuilder: (context, index) {
                          final row = index ~/ puzzle.columns;
                          final column = index % puzzle.columns;
                          final coordinate = WordSearchCoordinate(row, column);
                          final color = colors[coordinate];
                          return Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: color?.withValues(alpha: 0.22),
                              border: Border.all(
                                color: color ?? colorScheme.outlineVariant,
                                width: color == null ? 0.6 : 1,
                              ),
                            ),
                            child: Text(
                              puzzle.grid[row][column],
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: color ?? colorScheme.onSurface,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Word results',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              for (var index = 0; index < result.results.length; index++)
                _WordResultTile(
                  result: result.results[index],
                  color: result.results[index].path == null
                      ? null
                      : _pathColors[index % _pathColors.length],
                ),
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.search_rounded),
                  title: Text(
                    '${result.exploredCandidates} candidate paths checked',
                  ),
                  subtitle: Text(
                    '${result.events.length} solving events recorded',
                  ),
                ),
              ),
              if (result.eventsTruncated)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'The solver reached the event-trace safety limit. Word results are complete.',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WordResultTile extends StatelessWidget {
  const _WordResultTile({required this.result, required this.color});

  final WordSearchWordResult result;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final path = result.path;
    return Card(
      child: ListTile(
        leading: Icon(
          result.isFound ? Icons.check_circle_outline : Icons.search_off,
          color: result.isFound ? color : Theme.of(context).colorScheme.error,
        ),
        title: Text(result.word),
        subtitle: Text(
          path == null
              ? 'Not found in the grid'
              : '${path.direction.label} · '
                  'R${path.start.row + 1} C${path.start.column + 1} to '
                  'R${path.end.row + 1} C${path.end.column + 1}'
                  '${path.isReversed ? ' · reversed' : ''}',
        ),
      ),
    );
  }
}
