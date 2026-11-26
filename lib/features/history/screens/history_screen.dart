import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/controllers/app_controller.dart';
import '../models/history_record.dart';
import '../services/history_repository.dart';
import '../../sudoku/screens/sudoku_solution_screen.dart';
import '../../sudoku/services/sudoku_solver.dart';
import '../../word_search/screens/word_search_solution_screen.dart';
import '../../word_search/services/word_search_solver.dart';

class HistoryScreen extends GetView<AppController> {
  const HistoryScreen({super.key});

  HistoryRepository get _repository => Get.find<HistoryRepository>();

  Future<void> _openRecord(HistoryRecord record) async {
    try {
      if (record.type == SavedPuzzleType.sudoku) {
        final puzzle = record.toSudokuPuzzle();
        final result = SudokuSolver().solve(puzzle);
        await Get.to<void>(
          () => SudokuSolutionScreen(
            title: record.title,
            puzzle: puzzle,
            result: result,
            originalImagePath: record.originalImagePath,
          ),
        );
      } else {
        final puzzle = record.toWordSearchPuzzle();
        final result = WordSearchSolver().solve(puzzle);
        await Get.to<void>(
          () => WordSearchSolutionScreen(
            puzzle: puzzle,
            result: result,
            originalImagePath: record.originalImagePath,
          ),
        );
      }
    } catch (error) {
      Get.snackbar('Could not open puzzle', '$error');
    }
  }

  Future<void> _deleteRecord(HistoryRecord record) async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Delete puzzle?'),
        content: Text('Remove "${record.title}" from local history?'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await controller.deleteHistoryRecord(record.id);
    } catch (error) {
      Get.snackbar('Could not delete puzzle', '$error');
    }
  }

  Future<void> _clearHistory() async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Clear puzzle history?'),
        content: const Text('This removes all saved puzzles from this device.'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Clear history'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _repository.clear();
      controller.historyRevision.value++;
    } catch (error) {
      Get.snackbar('Could not clear history', '$error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          IconButton(
            tooltip: 'Clear history',
            onPressed: _clearHistory,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Obx(
            () => Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: DropdownButtonFormField<String>(
                key: ValueKey(controller.historyFilter.value ?? 'all'),
                initialValue: controller.historyFilter.value ?? 'all',
                decoration: const InputDecoration(
                  labelText: 'Filter puzzles',
                  prefixIcon: Icon(Icons.filter_list),
                ),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('All puzzles')),
                  DropdownMenuItem(value: 'sudoku', child: Text('Sudoku')),
                  DropdownMenuItem(
                    value: 'wordSearch',
                    child: Text('Word Search'),
                  ),
                ],
                onChanged: (value) => controller.historyFilter.value =
                    value == 'all' ? null : value,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              decoration: InputDecoration(
                labelText: 'Search history',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: Obx(
                  () => controller.historyQuery.value.isEmpty
                      ? const SizedBox.shrink()
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () => controller.historyQuery.value = '',
                          icon: const Icon(Icons.clear_rounded),
                        ),
                ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (value) => controller.historyQuery.value = value,
            ),
          ),
          Expanded(
            child: Obx(() {
              controller.historyRevision.value;
              final filter = controller.historyFilter.value;
              final query = controller.historyQuery.value.trim().toLowerCase();
              return FutureBuilder<List<HistoryRecord>>(
                future: _repository.load(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _HistoryMessage(
                      icon: Icons.error_outline,
                      title: 'Could not load puzzle history',
                      message: '${snapshot.error}',
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final records = snapshot.data!
                      .where(
                        (record) =>
                            (filter == null || record.type.name == filter) &&
                            (query.isEmpty ||
                                record.title.toLowerCase().contains(query) ||
                                record.status.toLowerCase().contains(query)),
                      )
                      .toList(growable: false);
                  if (records.isEmpty) {
                    return _HistoryMessage(
                      icon: Icons.history_rounded,
                      title: 'No puzzles found',
                      message: filter == null
                          ? 'Solved puzzles will be saved on this device.'
                          : 'No ${filter == 'sudoku' ? 'Sudoku' : 'Word Search'} puzzles in history.',
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: records.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final record = records[index];
                      final type = record.type == SavedPuzzleType.sudoku
                          ? 'Sudoku'
                          : 'Word Search';
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Icon(
                              record.type == SavedPuzzleType.sudoku
                                  ? Icons.grid_3x3
                                  : Icons.abc_rounded,
                            ),
                          ),
                          title: Text(record.title),
                          subtitle: Text(
                            '$type · ${_formatDate(record.createdAt)}'
                            '${record.status.isEmpty ? '' : ' · ${_formatStatus(record.status)}'}',
                          ),
                          onTap: () => _openRecord(record),
                          trailing: IconButton(
                            tooltip: 'Delete puzzle',
                            onPressed: () => _deleteRecord(record),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$month/$day/${local.year}';
  }

  String _formatStatus(String status) => switch (status) {
    'uniqueSolution' => 'Unique solution',
    'multipleSolutions' => 'Multiple solutions',
    'allFound' => 'All words found',
    'someMissing' => 'Search complete',
    _ => status,
  };
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 72),
            const SizedBox(height: 20),
            Text(
              title,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
