import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sudoku_detection.dart';
import '../models/sudoku_puzzle.dart';

class SudokuReviewScreen extends StatefulWidget {
  const SudokuReviewScreen({
    required this.detection,
    this.originalImagePath,
    super.key,
  });

  final SudokuDetection detection;
  final String? originalImagePath;

  @override
  State<SudokuReviewScreen> createState() => _SudokuReviewScreenState();
}

class _SudokuReviewScreenState extends State<SudokuReviewScreen> {
  late final List<String> _values;
  final Set<int> _manuallyReviewed = {};
  bool _showOriginalImage = false;
  bool _cluesUnlocked = false;

  @override
  void initState() {
    super.initState();
    _values = widget.detection.cells
        .map((cell) => cell.value ?? '')
        .toList(growable: true);
  }

  Set<int> get _conflictingCells {
    final conflicts = <int>{};
    for (var first = 0; first < _values.length; first++) {
      final value = _values[first];
      if (value.isEmpty) continue;
      final firstRow = first ~/ 9;
      final firstColumn = first % 9;
      for (var second = first + 1; second < _values.length; second++) {
        if (_values[second] != value) continue;
        final secondRow = second ~/ 9;
        final secondColumn = second % 9;
        if (firstRow == secondRow ||
            firstColumn == secondColumn ||
            (firstRow ~/ 3 == secondRow ~/ 3 &&
                firstColumn ~/ 3 == secondColumn ~/ 3)) {
          conflicts
            ..add(first)
            ..add(second);
        }
      }
    }
    return conflicts;
  }

  int get _clueCount => _values.where((value) => value.isNotEmpty).length;

  int get _uncertainCount => widget.detection.cells
      .asMap()
      .entries
      .where(
        (entry) =>
            entry.value.isUncertain && !_manuallyReviewed.contains(entry.key),
      )
      .length;

  Future<void> _editCell(int index) async {
    final cell = widget.detection.cells[index];
    if (_values[index].isNotEmpty && !_cluesUnlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unlock recognized clues before editing them.'),
        ),
      );
      return;
    }
    final controller = TextEditingController(text: _values[index]);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Row ${cell.row + 1}, column ${cell.column + 1}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[1-9]')),
            LengthLimitingTextInputFormatter(1),
          ],
          decoration: InputDecoration(
            labelText: 'Digit from 1 to 9',
            hintText: cell.isUncertain && cell.candidate != null
                ? 'Suggested digit: ${cell.candidate}'
                : 'Leave empty to clear this cell',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Clear'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (!mounted || value == null) return;
    setState(() {
      _values[index] = value;
      _manuallyReviewed.add(index);
    });
  }

  void _confirmPuzzle() {
    final conflicts = _conflictingCells;
    if (conflicts.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Resolve the ${conflicts.length} conflicting clue cells before confirming.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pop(
      SudokuPuzzle(
        grid: List<List<int?>>.generate(
          9,
          (row) => List<int?>.generate(
            9,
            (column) {
              final value = _values[row * 9 + column];
              return value.isEmpty ? null : int.parse(value);
            },
          ),
        ),
        recognition: widget.detection.cells,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final conflicts = _conflictingCells;
    return Scaffold(
      appBar: AppBar(title: const Text('Review Sudoku')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Check the reconstructed clues',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap empty cells to enter digits. Unlock recognized clues before changing them; amber cells need review.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Unlock recognized clues'),
              subtitle: const Text(
                'Required before changing or clearing detected digits',
              ),
              value: _cluesUnlocked,
              onChanged: (value) => setState(() => _cluesUnlocked = value),
            ),
            if (widget.originalImagePath != null) ...[
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.grid_on_outlined),
                    label: Text('Reconstruction'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.image_outlined),
                    label: Text('Original photo'),
                  ),
                ],
                selected: {_showOriginalImage},
                onSelectionChanged: (value) =>
                    setState(() => _showOriginalImage = value.first),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _ReviewStat(
                    label: 'Clues',
                    value: '$_clueCount / 81',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ReviewStat(
                    label: 'Confidence',
                    value: '${(widget.detection.confidence * 100).round()}%',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _ReviewStat(
                    label: 'Needs review',
                    value: '$_uncertainCount',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_showOriginalImage)
              _OriginalPuzzleImage(path: widget.originalImagePath!)
            else
              AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Theme.of(context).colorScheme.onSurface,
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
                    final cell = widget.detection.cells[index];
                    final isUncertain =
                        cell.isUncertain && !_manuallyReviewed.contains(index);
                    final isConflict = conflicts.contains(index);
                    final colorScheme = Theme.of(context).colorScheme;
                    final background = isConflict
                        ? colorScheme.errorContainer
                        : isUncertain
                            ? colorScheme.tertiaryContainer
                            : Colors.transparent;
                    return InkWell(
                      onTap: () => _editCell(index),
                      child: Container(
                        decoration: BoxDecoration(
                          color: background,
                          border: Border(
                            right: BorderSide(
                              color: colorScheme.outlineVariant,
                              width: index % 9 == 8 ? 0 : 0.5,
                            ),
                            bottom: BorderSide(
                              color: colorScheme.outlineVariant,
                              width: index >= 72 ? 0 : 0.5,
                            ),
                            left: BorderSide(
                              color: colorScheme.onSurface,
                              width: index % 9 == 0 ? 1.5 : 0,
                            ),
                            top: BorderSide(
                              color: colorScheme.onSurface,
                              width: index ~/ 9 % 3 == 0 ? 1.5 : 0,
                            ),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          _values[index],
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: isConflict
                                    ? colorScheme.onErrorContainer
                                    : isUncertain
                                        ? colorScheme.onTertiaryContainer
                                        : colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            if (conflicts.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Some clues conflict in a row, column, or 3×3 box.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _confirmPuzzle,
              icon: const Icon(Icons.check),
              label: const Text('Confirm reconstructed puzzle'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OriginalPuzzleImage extends StatelessWidget {
  const _OriginalPuzzleImage({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.file(
            File(path),
            fit: BoxFit.contain,
            cacheWidth: 1200,
            cacheHeight: 1200,
            errorBuilder: (context, error, stackTrace) => const Center(
              child: Text('The original image is no longer available.'),
            ),
          ),
        ),
      );
}

class _ReviewStat extends StatelessWidget {
  const _ReviewStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
