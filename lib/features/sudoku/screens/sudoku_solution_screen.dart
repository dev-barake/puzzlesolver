import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/sudoku_puzzle.dart';
import '../models/sudoku_solve_result.dart';
import 'sudoku_playback_screen.dart';

class SudokuSolutionScreen extends StatelessWidget {
  const SudokuSolutionScreen({
    required this.title,
    required this.puzzle,
    required this.result,
    this.originalImagePath,
    super.key,
  });

  final String title;
  final SudokuPuzzle puzzle;
  final SudokuSolveResult result;
  final String? originalImagePath;

  String get _statusMessage => switch (result.status) {
        SudokuSolveStatus.invalidPuzzle =>
          'Some clues conflict or contain invalid values.',
        SudokuSolveStatus.unsolvable =>
          'No solution satisfies all of the entered clues.',
        SudokuSolveStatus.uniqueSolution => 'This puzzle has one solution.',
        SudokuSolveStatus.multipleSolutions =>
          'This puzzle has multiple solutions. Check the original clues.',
      };

  @override
  Widget build(BuildContext context) {
    final solution = result.solution;
    final colorScheme = Theme.of(context).colorScheme;
    final isSolved = solution != null;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              isSolved ? 'Puzzle solved' : 'Could not solve this puzzle',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(_statusMessage),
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
            if (result.status == SudokuSolveStatus.invalidPuzzle) ...[
              const SizedBox(height: 8),
              for (final violation in result.validation.violations.take(4))
                Text(
                  '• ${violation.message}',
                  style: TextStyle(color: colorScheme.error),
                ),
            ],
            if (solution != null) ...[
              const SizedBox(height: 20),
              AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: colorScheme.onSurface, width: 2),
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
                      final isGiven = puzzle.grid[row][column] != null &&
                          puzzle.grid[row][column] != 0;
                      return Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isGiven
                              ? colorScheme.surfaceContainerHighest
                              : colorScheme.primaryContainer,
                          border: Border(
                            right: BorderSide(
                              color: colorScheme.outlineVariant,
                              width: column == 8 ? 0 : 0.5,
                            ),
                            bottom: BorderSide(
                              color: colorScheme.outlineVariant,
                              width: row == 8 ? 0 : 0.5,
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
                          '${solution[row][column]}',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: isGiven
                                    ? colorScheme.onSurface
                                    : colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.account_tree_outlined),
                    title: Text('${result.exploredNodes} search states explored'),
                    subtitle: Text(
                      '${result.events.length} real solving events recorded',
                    ),
                  ),
                  if (result.eventsTruncated)
                    const ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text('The event trace reached its safety limit.'),
                    ),
                ],
              ),
            ),
            if (result.events.isNotEmpty) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  Get.to<void>(
                    () => SudokuPlaybackScreen(
                      title: title,
                      puzzle: puzzle,
                      result: result,
                    ),
                  );
                },
                icon: const Icon(Icons.play_circle_outline_rounded),
                label: const Text('Replay solving steps'),
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back to puzzles'),
            ),
          ],
        ),
      ),
    );
  }
}
