import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/word_search_detection.dart';
import '../models/word_search_puzzle.dart';

class WordSearchReviewScreen extends StatefulWidget {
  const WordSearchReviewScreen({
    required this.detection,
    this.originalImagePath,
    super.key,
  });

  final WordSearchDetection detection;
  final String? originalImagePath;

  @override
  State<WordSearchReviewScreen> createState() =>
      _WordSearchReviewScreenState();
}

class _WordSearchReviewScreenState extends State<WordSearchReviewScreen> {
  late final List<String> _letters;
  late final List<_EditableWord> _words;
  final Set<int> _reviewedCells = {};
  bool _showOriginalImage = false;

  @override
  void initState() {
    super.initState();
    _letters = widget.detection.cells
        .map((cell) => cell.value ?? '')
        .toList(growable: true);
    _words = widget.detection.words
        .map(
          (word) => _EditableWord(
            value: word.value.toUpperCase(),
            confidence: word.confidence,
            isUncertain: word.isUncertain,
          ),
        )
        .toList(growable: true);
  }

  int get _uncertainCells => widget.detection.cells
      .asMap()
      .entries
      .where(
        (entry) =>
            (entry.value.isUncertain || entry.value.value == null) &&
                !_reviewedCells.contains(entry.key),
      )
      .length;

  Future<void> _editLetter(int index) async {
    final cell = widget.detection.cells[index];
    final controller = TextEditingController(text: _letters[index]);
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Row ${cell.row + 1}, column ${cell.column + 1}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')),
            LengthLimitingTextInputFormatter(1),
            UpperCaseTextFormatter(),
          ],
          decoration: InputDecoration(
            labelText: 'Letter A to Z',
            hintText: cell.candidate == null
                ? 'Enter a letter'
                : 'Suggested letter: ${cell.candidate}',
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
      _letters[index] = value.toUpperCase();
      _reviewedCells.add(index);
    });
  }

  Future<void> _addWord() async {
    final controller = TextEditingController();
    final word = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add a word'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')),
            UpperCaseTextFormatter(),
          ],
          decoration: const InputDecoration(labelText: 'Word to find'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    final normalized = word?.replaceAll(RegExp('[^A-Za-z]'), '').toUpperCase();
    if (!mounted || normalized == null || normalized.length < 2) return;
    setState(() => _words.add(_EditableWord(value: normalized)));
  }

  Future<void> _editWord(int index) async {
    final controller = TextEditingController(text: _words[index].value);
    final updated = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit word'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')),
            UpperCaseTextFormatter(),
          ],
          decoration: const InputDecoration(labelText: 'Word to find'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Remove'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || updated == null) return;
    final normalized = updated.replaceAll(RegExp('[^A-Za-z]'), '').toUpperCase();
    setState(() {
      if (normalized.length < 2) {
        _words.removeAt(index);
      } else {
        _words[index] = _EditableWord(value: normalized);
      }
    });
  }

  void _confirm() {
    final missingLetters = _letters.where((letter) => letter.isEmpty).length;
    if (missingLetters > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Enter or confirm all letters ($missingLetters left).'),
        ),
      );
      return;
    }
    if (_words.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add at least one word before confirming.'),
        ),
      );
      return;
    }
    Navigator.of(context).pop(
      WordSearchPuzzle(
        grid: List<List<String>>.generate(
          widget.detection.rows,
          (row) => List<String>.generate(
            widget.detection.columns,
            (column) => _letters[row * widget.detection.columns + column],
          ),
        ),
        words: _words.map((word) => word.value).toList(growable: false),
        recognition: widget.detection.cells,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Review Word Search')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Check the reconstructed puzzle',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap an amber letter to correct it. Tap any other cell to edit it.',
              style: Theme.of(context).textTheme.bodyMedium,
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
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ReviewBadge(
                  label: 'Grid',
                  value: '${widget.detection.rows} × ${widget.detection.columns}',
                ),
                _ReviewBadge(
                  label: 'Confidence',
                  value: '${(widget.detection.confidence * 100).round()}%',
                ),
                _ReviewBadge(label: 'Needs review', value: '$_uncertainCells'),
              ],
            ),
            const SizedBox(height: 18),
            if (_showOriginalImage)
              _OriginalPuzzleImage(path: widget.originalImagePath!)
            else
              Center(
                child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: colorScheme.onSurface, width: 2),
                  ),
                  child: SizedBox(
                    width:
                        (widget.detection.columns * 38).clamp(210, 620).toDouble(),
                    height:
                        (widget.detection.rows * 38).clamp(210, 620).toDouble(),
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _letters.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: widget.detection.columns,
                      ),
                      itemBuilder: (context, index) {
                        final detected = widget.detection.cells[index];
                        final uncertain =
                            (detected.isUncertain || detected.value == null) &&
                            !_reviewedCells.contains(index);
                        return InkWell(
                          onTap: () => _editLetter(index),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: uncertain
                                  ? colorScheme.tertiaryContainer
                                  : Colors.transparent,
                              border: Border.all(
                                color: colorScheme.outlineVariant,
                                width: 0.6,
                                ),
                              ),
                            child: Text(
                              _letters[index].isEmpty
                                  ? detected.candidate ?? ''
                                  : _letters[index],
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    color: uncertain
                                        ? colorScheme.onTertiaryContainer
                                        : colorScheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Word list (${_words.length})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _addWord,
                  icon: const Icon(Icons.add),
                  label: const Text('Add word'),
                ),
              ],
            ),
            if (widget.detection.words.isEmpty && _words.isEmpty)
              const Card(
                child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('No word list detected'),
                  subtitle: Text('Add the words manually to continue.'),
                ),
              ),
            if (_words.isNotEmpty)
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _words.length,
                onReorder: (oldIndex, newIndex) {
                  setState(() {
                    if (newIndex > oldIndex) newIndex--;
                    final word = _words.removeAt(oldIndex);
                    _words.insert(newIndex, word);
                  });
                },
                itemBuilder: (context, index) {
                  return Card(
                    key: ValueKey(_words[index]),
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text('${index + 1}'),
                      ),
                      title: Text(_words[index].value),
                      subtitle: _words[index].confidence == null
                          ? null
                          : Text(
                              '${(_words[index].confidence! * 100).round()}% OCR confidence${_words[index].isUncertain ? ' · review' : ''}',
                            ),
                      trailing: const Icon(Icons.drag_handle),
                      onTap: () => _editWord(index),
                    ),
                  );
                },
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _confirm,
              icon: const Icon(Icons.check),
              label: const Text('Confirm Word Search puzzle'),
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

class _EditableWord {
  const _EditableWord({
    required this.value,
    this.confidence,
    this.isUncertain = false,
  });

  final String value;
  final double? confidence;
  final bool isUncertain;
}

class _ReviewBadge extends StatelessWidget {
  const _ReviewBadge({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Chip(
        label: Text('$label: $value'),
        visualDensity: VisualDensity.compact,
      );
}

class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(text: newValue.text.toUpperCase());
  }
}
