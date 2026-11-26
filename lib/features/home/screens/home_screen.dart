import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/controllers/app_controller.dart';
import '../../history/models/history_record.dart';
import '../../history/services/history_repository.dart';
import '../../sudoku/models/sudoku_sample.dart';
import '../../sudoku/screens/sudoku_solution_screen.dart';
import '../../sudoku/services/sudoku_sample_generator.dart';
import '../../sudoku/services/sudoku_solver.dart';
import '../../word_search/models/word_search_puzzle.dart';
import '../../word_search/screens/word_search_solution_screen.dart';
import '../../word_search/services/word_search_solver.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<SudokuSample>> _samples;

  @override
  void initState() {
    super.initState();
    _samples = SudokuSampleGenerator.generate();
  }

  void _refreshSamples() {
    setState(() {
      _samples = SudokuSampleGenerator.generate();
    });
  }

  Future<void> _solveSample(SudokuSample sample) async {
    final result = SudokuSolver().solve(sample.puzzle);
    if (result.solution != null) {
      try {
        await Get.find<AppController>().saveHistoryRecord(
          () => Get.find<HistoryRepository>().save(
            HistoryRecord.fromSudoku(
              title: sample.title,
              puzzle: sample.puzzle,
              result: result,
            ),
          ),
        );
      } catch (error) {
        Get.snackbar('History could not be saved', '$error');
      }
    }
    if (!mounted) return;
    await Get.to<void>(
      () => SudokuSolutionScreen(
        title: sample.title,
        puzzle: sample.puzzle,
        result: result,
      ),
    );
  }

  Future<void> _solveWordSearchSample() async {
    final puzzle = WordSearchPuzzle(
      grid: const [
        ['C', 'A', 'T', 'X', 'X', 'X', 'X', 'X'],
        ['X', 'X', 'X', 'X', 'X', 'X', 'X', 'X'],
        ['D', 'O', 'G', 'X', 'X', 'X', 'X', 'X'],
        ['X', 'X', 'X', 'X', 'X', 'X', 'X', 'X'],
      ],
      words: const ['CAT', 'DOG'],
      recognition: const [],
    );
    final result = WordSearchSolver().solve(puzzle);
    try {
      await Get.find<AppController>().saveHistoryRecord(
        () => Get.find<HistoryRepository>().save(
          HistoryRecord.fromWordSearch(
            title: 'Word Search warm-up',
            puzzle: puzzle,
            result: result,
          ),
        ),
      );
    } catch (error) {
      Get.snackbar('History could not be saved', '$error');
    }
    if (!mounted) return;
    await Get.to<void>(
      () => WordSearchSolutionScreen(puzzle: puzzle, result: result),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final appController = Get.find<AppController>();
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.grid_view_rounded,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PuzzleVision',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      Text(
                        'Scan. Solve. Understand.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                Text(
                  'Choose a puzzle to solve',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Try a fresh Sudoku sample, or bring a puzzle from paper.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Sudoku samples',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    IconButton(
                      onPressed: _refreshSamples,
                      tooltip: 'Generate new samples',
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FutureBuilder<List<SudokuSample>>(
                  future: _samples,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.error_outline),
                          title: const Text('Could not generate samples'),
                          subtitle: Text('${snapshot.error}'),
                          trailing: TextButton(
                            onPressed: _refreshSamples,
                            child: const Text('Retry'),
                          ),
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return Column(
                      children: [
                        for (final sample in snapshot.data!)
                          _SampleCard(
                            sample: sample,
                            onTap: () => _solveSample(sample),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.abc_rounded),
                    ),
                    title: const Text('Word Search warm-up'),
                    subtitle: const Text('A small built-in puzzle to explore'),
                    trailing: const Icon(Icons.arrow_forward_rounded),
                    onTap: _solveWordSearchSample,
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: colorScheme.secondaryContainer,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                Icons.document_scanner_outlined,
                                color: colorScheme.onSecondaryContainer,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Have your own puzzle?',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text('Scan it or choose an image.'),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () => Get.find<AppController>()
                                  .requestImageAcquisition('captureImage'),
                              icon: const Icon(Icons.camera_alt_outlined),
                              label: const Text('Take a photo'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => Get.find<AppController>()
                                  .requestImageAcquisition('pickImage'),
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text('Upload image'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Recently solved',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 8),
                Obx(
                  () {
                    appController.historyRevision.value;
                    return FutureBuilder(
                      future: Get.find<HistoryRepository>().load(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return Card(
                            child: ListTile(
                              leading: const Icon(Icons.error_outline),
                              title: const Text('History is unavailable'),
                              subtitle: Text('${snapshot.error}'),
                            ),
                          );
                        }
                        if (!snapshot.hasData || snapshot.data!.isEmpty) {
                          return const Card(
                            child: ListTile(
                              leading: Icon(Icons.history_rounded),
                              title: Text('No solved puzzles yet'),
                              subtitle: Text(
                                'Completed puzzles will appear here.',
                              ),
                            ),
                          );
                        }
                        return Column(
                          children: [
                            Card(
                              child: ListTile(
                                leading: const Icon(Icons.insights_outlined),
                                title: Text(
                                  '${snapshot.data!.length} puzzles saved',
                                ),
                                subtitle: Text(
                                  '${snapshot.data!.where((record) => record.type == SavedPuzzleType.sudoku).length} Sudoku · '
                                  '${snapshot.data!.where((record) => record.type == SavedPuzzleType.wordSearch).length} Word Search',
                                ),
                              ),
                            ),
                            for (final record in snapshot.data!.take(3))
                              Card(
                                child: ListTile(
                                  leading: Icon(
                                    record.type == SavedPuzzleType.sudoku
                                        ? Icons.grid_3x3
                                        : Icons.abc_rounded,
                                  ),
                                  title: Text(record.title),
                                  subtitle: Text(
                                    record.type == SavedPuzzleType.sudoku
                                        ? 'Sudoku'
                                        : 'Word Search',
                                  ),
                                  onTap: () => appController.selectTab(2),
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SampleCard extends StatelessWidget {
  const _SampleCard({required this.sample, required this.onTap});

  final SudokuSample sample;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sample.title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${sample.difficulty.label} · ${sample.puzzle.clueCount} clues',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: onTap,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Solve sample'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _MiniSudokuGrid(
                grid: sample.puzzle.grid,
                color: colorScheme.primary,
                lineColor: colorScheme.outlineVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniSudokuGrid extends StatelessWidget {
  const _MiniSudokuGrid({
    required this.grid,
    required this.color,
    required this.lineColor,
  });

  final List<List<int?>> grid;
  final Color color;
  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      height: 92,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 81,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 9,
        ),
        itemBuilder: (context, index) {
          final value = grid[index ~/ 9][index % 9];
          return Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: lineColor, width: 0.35),
                bottom: BorderSide(color: lineColor, width: 0.35),
                left: BorderSide(color: lineColor, width: index % 9 == 0 ? 0.7 : 0),
                top: BorderSide(color: lineColor, width: index ~/ 9 == 0 ? 0.7 : 0),
              ),
            ),
            child: Text(
              value?.toString() ?? '',
              style: TextStyle(
                fontSize: 7,
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        },
      ),
    );
  }
}
