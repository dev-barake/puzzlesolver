import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../app/controllers/app_controller.dart';
import '../../../core/services/local_file_store.dart';
import '../../history/models/history_record.dart';
import '../../history/services/history_repository.dart';
import '../../sudoku/models/sudoku_detection.dart';
import '../../sudoku/models/sudoku_puzzle.dart';
import '../../sudoku/screens/sudoku_review_screen.dart';
import '../../sudoku/screens/sudoku_solution_screen.dart';
import '../../sudoku/services/sudoku_solver.dart';
import '../../word_search/models/word_search_detection.dart';
import '../../word_search/models/word_search_puzzle.dart';
import '../../word_search/screens/word_search_review_screen.dart';
import '../../word_search/screens/word_search_solution_screen.dart';
import '../../word_search/services/word_search_solver.dart';

class ImageScannerScreen extends StatefulWidget {
  const ImageScannerScreen({super.key});

  @override
  State<ImageScannerScreen> createState() => _ImageScannerScreenState();
}

class _ImageScannerScreenState extends State<ImageScannerScreen> {
  static const _scanner = MethodChannel('puzzlevision/scanner');
  late final Worker _imageAcquisitionWorker;

  String? _imagePath;
  String? _originalPath;
  String? _errorMessage;
  bool _isProcessing = false;
  String? _recognitionStats;
  bool _adjustingCorners = false;
  SudokuPuzzle? _confirmedPuzzle;
  WordSearchPuzzle? _confirmedWordSearch;
  double _aspectRatio = 1;
  List<Offset> _corners = _defaultCorners();

  @override
  void initState() {
    super.initState();
    _scanner.setMethodCallHandler((call) async {
      if (call.method == 'cameraPreviewError' && mounted) {
        setState(() {
          _errorMessage = call.arguments is String
              ? call.arguments as String
              : 'The camera preview encountered an error.';
        });
      }
    });
    final controller = Get.find<AppController>();
    _imageAcquisitionWorker = ever<String?>(
      controller.pendingImageAcquisition,
      (method) {
        if (method == null) return;
        controller.pendingImageAcquisition.value = null;
        _acquireImage(method);
      },
    );
  }

  static List<Offset> _defaultCorners() => [
        const Offset(0.04, 0.04),
        const Offset(0.96, 0.04),
        const Offset(0.96, 0.96),
        const Offset(0.04, 0.96),
      ];

  void _setImage(String path) {
    setState(() {
      _imagePath = path;
      _originalPath ??= path;
      _confirmedPuzzle = null;
      _confirmedWordSearch = null;
      _recognitionStats = null;
      _errorMessage = null;
      _adjustingCorners = false;
      _corners = _defaultCorners();
    });

    final stream = FileImage(File(path)).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      stream.removeListener(listener);
      if (!mounted) return;
      setState(() {
        _aspectRatio = info.image.width / info.image.height;
      });
    });
    stream.addListener(listener);
  }

  Future<void> _acquireImage(String method) async {
    try {
      String? path;
      if (method == 'captureImage') {
        final hasPermission = await _scanner.invokeMethod<bool>(
          'requestCameraPermission',
        );
        if (hasPermission != true) {
          throw PlatformException(
            code: 'camera_permission_denied',
            message: 'Camera permission is needed to capture a puzzle.',
          );
        }
        path = await _showEmbeddedCamera();
      } else {
        path = await _scanner.invokeMethod<String>(method);
      }
      if (!mounted || path == null) return;
      _originalPath = path;
      _setImage(path);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message ?? 'Could not load the selected image.';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not load image: $error');
      }
    }
  }

  Future<String?> _showEmbeddedCamera() {
    String? cameraError;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Capture a puzzle'),
          content: SizedBox(
            width: 360,
            height: 360,
            child: Column(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: const AndroidView(
                      viewType: 'puzzlevision/cameraPreview',
                      creationParamsCodec: StandardMessageCodec(),
                    ),
                  ),
                ),
                if (cameraError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      cameraError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () async {
                try {
                  final path = await _scanner.invokeMethod<String>(
                    'takeEmbeddedPhoto',
                  );
                  if (path != null && dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(path);
                  }
                } on PlatformException catch (error) {
                  setDialogState(() {
                    cameraError =
                        error.message ?? 'Could not capture the image.';
                  });
                }
              },
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Capture'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _transform(
    String method, [
    Map<String, Object>? arguments,
  ]) async {
    final path = _imagePath;
    if (path == null || _isProcessing) return;

    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });

    try {
      final result = await _scanner.invokeMethod<String>(
        method,
        <String, Object>{'path': path, ...?arguments},
      );
      if (mounted && result != null) {
        _setImage(result);
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.message ?? 'Image edit failed.');
      }
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Image edit failed: $error');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _showAcquisitionOptions() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () {
                Navigator.pop(context);
                _acquireImage('captureImage');
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () {
                Navigator.pop(context);
                _acquireImage('pickImage');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _moveCorner(int index, Offset position, Size size) {
    setState(() {
      _corners[index] = Offset(
        (position.dx / size.width).clamp(0.0, 1.0),
        (position.dy / size.height).clamp(0.0, 1.0),
      );
    });
  }

  Future<void> _applyPerspective() {
    final points = _corners
        .expand((point) => [point.dx, point.dy])
        .toList(growable: false);
    return _transform('perspective', {'corners': points});
  }

  Future<void> _recognizeSudoku() async {
    final path = _imagePath;
    if (path == null || _isProcessing) return;
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });
    try {
      final result = await _scanner.invokeMapMethod<Object?, Object?>(
        'recognizeSudoku',
        {'path': path},
      );
      if (result == null) {
        throw const FormatException('The recognizer returned no result.');
      }
      final detection = SudokuDetection.fromMap(result);
      _updateRecognitionStats(result);
      if (!mounted) return;
      await _reviewSudoku(detection);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage =
              error.message ?? 'Could not detect the Sudoku grid.';
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Sudoku recognition failed: $error');
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _reviewSudoku(SudokuDetection detection) async {
    final puzzle = await Get.to<SudokuPuzzle>(
      () => SudokuReviewScreen(
        detection: detection,
        originalImagePath: _originalPath,
      ),
    );
    if (puzzle != null && mounted) {
      setState(() => _confirmedPuzzle = puzzle);
    }
  }

  Future<void> _solveConfirmedPuzzle() async {
    final puzzle = _confirmedPuzzle;
    if (puzzle == null) return;
    final result = SudokuSolver().solve(puzzle);
    if (result.solution != null) {
      try {
        final store = LocalFileStore();
        final record = HistoryRecord.fromSudoku(
          title: 'Scanned Sudoku',
          puzzle: puzzle,
          result: result,
        );
        final imagePath = _originalPath;
        if (imagePath == null) {
          throw StateError('The source image is no longer available.');
        }
        final retainedPath = await store.retainPuzzleImage(imagePath, record.id);
        try {
          await Get.find<AppController>().saveHistoryRecord(
            () => Get.find<HistoryRepository>().save(
              record.copyWith(originalImagePath: retainedPath),
            ),
          );
        } catch (_) {
          await store.deletePuzzleImage(retainedPath);
          rethrow;
        }
      } catch (error) {
        Get.snackbar('History could not be saved', '$error');
      }
    }
    await Get.to<void>(
      () => SudokuSolutionScreen(
        title: 'Sudoku solution',
        puzzle: puzzle,
        result: result,
        originalImagePath: _originalPath,
      ),
    );
  }

  Future<void> _recognizeWordSearch() async {
    final path = _imagePath;
    if (path == null || _isProcessing) return;
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });
    try {
      final result = await _scanner.invokeMapMethod<Object?, Object?>(
        'recognizeWordSearch',
        {'path': path},
      );
      if (result == null) {
        throw const FormatException('The recognizer returned no result.');
      }
      final detection = WordSearchDetection.fromMap(result);
      _updateRecognitionStats(result);
      if (!mounted) return;
      await _reviewWordSearch(detection);
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage =
              error.message ?? 'Could not detect the Word Search grid.';
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = 'Word Search recognition failed: $error');
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _reviewWordSearch(WordSearchDetection detection) async {
    final puzzle = await Get.to<WordSearchPuzzle>(
      () => WordSearchReviewScreen(
        detection: detection,
        originalImagePath: _originalPath,
      ),
    );
    if (puzzle != null && mounted) {
      setState(() => _confirmedWordSearch = puzzle);
    }
  }

  Future<void> _solveConfirmedWordSearch() async {
    final puzzle = _confirmedWordSearch;
    if (puzzle == null) return;
    final result = WordSearchSolver().solve(puzzle);
    if (result.isValid) {
      try {
        final store = LocalFileStore();
        final record = HistoryRecord.fromWordSearch(
          title: 'Scanned Word Search',
          puzzle: puzzle,
          result: result,
        );
        final imagePath = _originalPath;
        if (imagePath == null) {
          throw StateError('The source image is no longer available.');
        }
        final retainedPath = await store.retainPuzzleImage(imagePath, record.id);
        try {
          await Get.find<AppController>().saveHistoryRecord(
            () => Get.find<HistoryRepository>().save(
              record.copyWith(originalImagePath: retainedPath),
            ),
          );
        } catch (_) {
          await store.deletePuzzleImage(retainedPath);
          rethrow;
        }
      } catch (error) {
        Get.snackbar('History could not be saved', '$error');
      }
    }
    await Get.to<void>(
      () => WordSearchSolutionScreen(
        puzzle: puzzle,
        result: result,
        originalImagePath: _originalPath,
      ),
    );
  }

  Future<void> _autoDetectPuzzle() async {
    final path = _imagePath;
    if (path == null || _isProcessing) return;
    setState(() {
      _isProcessing = true;
      _errorMessage = null;
    });
    try {
      final result = await _scanner.invokeMapMethod<Object?, Object?>(
        'autoDetectPuzzle',
        {'path': path},
      );
      if (result == null) {
        throw const FormatException('The recognizer returned no result.');
      }
      _updateRecognitionStats(result);
      var type = result['type'] as String?;
      if (type == 'ambiguous') {
        type = await Get.dialog<String>(
          AlertDialog(
            title: const Text('Choose the puzzle type'),
            content: const Text(
              'Both grid patterns were plausible. Select the puzzle to review.',
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(result: 'sudoku'),
                child: const Text('Sudoku'),
              ),
              FilledButton(
                onPressed: () => Get.back(result: 'wordSearch'),
                child: const Text('Word Search'),
              ),
            ],
          ),
        );
      }
      if (type == null || !mounted) return;
      final rawDetection = result[type] as Map<Object?, Object?>?;
      if (rawDetection == null) {
        throw const FormatException('The selected puzzle type has no detection.');
      }
      if (type == 'sudoku') {
        await _reviewSudoku(SudokuDetection.fromMap(rawDetection));
      } else if (type == 'wordSearch') {
        await _reviewWordSearch(WordSearchDetection.fromMap(rawDetection));
      } else {
        throw const FormatException('The recognizer returned an unknown puzzle type.');
      }
    } on PlatformException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message ?? 'Could not detect the puzzle type.';
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Puzzle detection failed: $error');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  void _updateRecognitionStats(Map<Object?, Object?> result) {
    if (!mounted) return;
    final duration = result['processingTimeMs'];
    final before = result['heapUsedBeforeBytes'];
    final after = result['heapUsedAfterBytes'];
    if (duration is! num || before is! num || after is! num) return;
    final heapDeltaMb = (after - before) / (1024 * 1024);
    setState(() {
      _recognitionStats =
          'Recognition ${duration.toStringAsFixed(0)} ms · native heap change '
          '${heapDeltaMb.toStringAsFixed(1)} MB';
    });
  }

  @override
  void dispose() {
    _imageAcquisitionWorker.dispose();
    _scanner.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Puzzle')),
      body: _imagePath == null ? _emptyState(context) : _imageEditor(context),
    );
  }

  Widget _emptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.document_scanner_rounded,
              size: 72,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 20),
            Text(
              'Scan a puzzle',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            const Text(
              'Capture a photo or choose an image to prepare it for recognition.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _showAcquisitionOptions,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Choose image source'),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 16),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _imageEditor(BuildContext context) {
    return Column(
      children: [
        if (_isProcessing) const LinearProgressIndicator(),
        if (_errorMessage != null)
          MaterialBanner(
            content: Text(_errorMessage!),
            actions: [
              TextButton(
                onPressed: () => setState(() => _errorMessage = null),
                child: const Text('Dismiss'),
              ),
            ],
          ),
        if (_recognitionStats != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Text(
              _recognitionStats!,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Center(
              child: AspectRatio(
                aspectRatio: _aspectRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.file(
                      File(_imagePath!),
                      fit: BoxFit.fill,
                      errorBuilder: (context, error, stackTrace) => const Center(
                        child: Text('Unable to display this image.'),
                      ),
                    ),
                    if (_adjustingCorners)
                      _PerspectiveOverlay(
                        corners: _corners,
                        onMove: _moveCorner,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_adjustingCorners)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Drag the four corners to fit the puzzle.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _isProcessing ? null : _showAcquisitionOptions,
                icon: const Icon(Icons.image_outlined),
                label: const Text('Replace'),
              ),
              OutlinedButton.icon(
                onPressed:
                    _isProcessing ? null : () => _transform('rotateImage'),
                icon: const Icon(Icons.rotate_right_rounded),
                label: const Text('Rotate'),
              ),
              OutlinedButton.icon(
                onPressed:
                    _isProcessing ? null : () => _transform('enhanceImage'),
                icon: const Icon(Icons.auto_fix_high_outlined),
                label: const Text('Enhance'),
              ),
              OutlinedButton.icon(
                onPressed: _isProcessing
                    ? null
                    : () => setState(() {
                          _adjustingCorners = !_adjustingCorners;
                          if (_adjustingCorners) _corners = _defaultCorners();
                        }),
                icon: const Icon(Icons.crop_outlined),
                label: Text(
                  _adjustingCorners ? 'Adjust corners' : 'Crop / straighten',
                ),
              ),
              if (_adjustingCorners)
                FilledButton.icon(
                  onPressed: _isProcessing ? null : _applyPerspective,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Apply'),
                ),
              FilledButton.icon(
                onPressed: _isProcessing || _adjustingCorners
                    ? null
                    : _autoDetectPuzzle,
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Text('Auto-detect puzzle'),
              ),
              FilledButton.icon(
                onPressed: _isProcessing || _adjustingCorners
                    ? null
                    : _recognizeSudoku,
                icon: const Icon(Icons.grid_on_rounded),
                label: const Text('Recognize Sudoku'),
              ),
              FilledButton.tonalIcon(
                onPressed: _isProcessing || _adjustingCorners
                    ? null
                    : _recognizeWordSearch,
                icon: const Icon(Icons.abc_rounded),
                label: const Text('Recognize Word Search'),
              ),
              if (_confirmedPuzzle != null)
                Column(
                  children: [
                    Chip(
                      avatar: const Icon(Icons.check_circle_outline),
                      label: Text(
                        '${_confirmedPuzzle!.clueCount} clues confirmed',
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: _isProcessing ? null : _solveConfirmedPuzzle,
                      icon: const Icon(Icons.lightbulb_outline),
                      label: const Text('Solve confirmed puzzle'),
                    ),
                  ],
                ),
              if (_confirmedWordSearch != null)
                Column(
                  children: [
                    Chip(
                      avatar: const Icon(Icons.check_circle_outline),
                      label: Text(
                        '${_confirmedWordSearch!.rows} × ${_confirmedWordSearch!.columns} · ${_confirmedWordSearch!.words.length} words confirmed',
                      ),
                    ),
                    FilledButton.icon(
                      onPressed:
                          _isProcessing ? null : _solveConfirmedWordSearch,
                      icon: const Icon(Icons.search_rounded),
                      label: const Text('Find confirmed words'),
                    ),
                  ],
                ),
              TextButton(
                onPressed: _isProcessing || _originalPath == null
                    ? null
                    : () {
                        _setImage(_originalPath!);
                      },
                child: const Text('Reset'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PerspectiveOverlay extends StatelessWidget {
  const _PerspectiveOverlay({required this.corners, required this.onMove});

  final List<Offset> corners;
  final void Function(int index, Offset position, Size size) onMove;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          children: [
            CustomPaint(
              size: size,
              painter: _PerspectivePainter(corners),
            ),
            for (var index = 0; index < corners.length; index++)
              Positioned(
                left: corners[index].dx * size.width - 22,
                top: corners[index].dy * size.height - 22,
                child: GestureDetector(
                  onPanUpdate: (details) {
                    final updated = Offset(
                      corners[index].dx * size.width + details.delta.dx,
                      corners[index].dy * size.height + details.delta.dy,
                    );
                    onMove(index, updated, size);
                  },
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PerspectivePainter extends CustomPainter {
  const _PerspectivePainter(this.corners);

  final List<Offset> corners;

  @override
  void paint(Canvas canvas, Size size) {
    final points = corners
        .map((point) => Offset(point.dx * size.width, point.dy * size.height))
        .toList(growable: false);
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _PerspectivePainter oldDelegate) =>
      oldDelegate.corners != corners;
}
