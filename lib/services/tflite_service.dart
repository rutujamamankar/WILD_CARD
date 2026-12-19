import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'database_service.dart';

class TfliteService {
  // Standard YOLOv8 detection gate: >= 30% confidence, with 25% fallback for faint/distant tigers.
  static const double _detectionThreshold = 0.30;
  static const double _fallbackThreshold = 0.25;
  // Minimum fraction of the source image that the bounding box must cover (0.1%).
  static const double _minBoxAreaFraction = 0.001;
  static const int _tigerClassIndex = 0;
  static const int _yoloInputResolution =
      640; // YOLOv8 default for dynamic inputs.

  static Interpreter? _yoloInterpreter;
  static Interpreter? _flankInterpreter;
  static Interpreter? _reidInterpreter;
  static Future<void>? _modelLoading;

  static bool get isReady =>
      _yoloInterpreter != null &&
      _flankInterpreter != null &&
      _reidInterpreter != null;

  static Future<void> loadModels() async {
    if (isReady) return;
    if (_modelLoading != null) return _modelLoading;

    _modelLoading = _loadModels();
    try {
      await _modelLoading;
    } finally {
      _modelLoading = null;
    }
  }

  static Future<void> _loadModels() async {
    disposeModels();
    try {
      _yoloInterpreter = await Interpreter.fromAsset(
        'assets/models/yolov8n_tiger_saved_model/yolov8n_tiger_float32.tflite',
      );
      _configureYoloInput(_yoloInterpreter!);
      _flankInterpreter = await Interpreter.fromAsset(
        'assets/models/flank_classifier_saved_model/flank_classifier_float32.tflite',
      );
      _reidInterpreter = await Interpreter.fromAsset(
        'assets/models/tiger_reid_saved_model/tiger_reid_float32.tflite',
      );
      _validateModelContract('YOLO', _yoloInterpreter!, outputElements: null);
      _validateModelContract(
        'Flank classifier',
        _flankInterpreter!,
        outputElements: 3,
      );
      _validateModelContract('Re-ID', _reidInterpreter!, outputElements: 512);
      debugPrint('[TFLite] All 3 models loaded successfully.');
    } catch (e) {
      debugPrint('[TFLite] Error loading models: $e');
      disposeModels();
      rethrow;
    }
  }

  static void _configureYoloInput(Interpreter interpreter) {
    final input = interpreter.getInputTensor(0);
    final shape = input.shape;
    if (shape.length == 4 &&
        (shape[1] != _yoloInputResolution ||
         shape[2] != _yoloInputResolution ||
         shape[1] <= 1 ||
         shape[2] <= 1)) {
      debugPrint(
        '[TFLite] YOLO has dynamic spatial input allocated as $shape; '
        'resizing to [1, $_yoloInputResolution, '
        '$_yoloInputResolution, 3] and allocating tensors.',
      );
      interpreter.resizeInputTensor(0, [
        1,
        _yoloInputResolution,
        _yoloInputResolution,
        3,
      ]);
      interpreter.allocateTensors();
    }
  }

  static void _validateModelContract(
    String name,
    Interpreter interpreter, {
    required int? outputElements,
  }) {
    final inputs = interpreter.getInputTensors();
    final outputs = interpreter.getOutputTensors();
    if (inputs.length != 1 || outputs.length != 1) {
      throw StateError(
        '$name model must have exactly one input and one output tensor.',
      );
    }

    final input = inputs.single;
    final output = outputs.single;
    final shape = input.shape;
    final isNhwcImage =
        shape.length == 4 &&
        shape[0] == 1 &&
        shape[1] > 0 &&
        shape[2] > 0 &&
        shape[3] == 3;
    final isNchwImage =
        shape.length == 4 &&
        shape[0] == 1 &&
        shape[1] == 3 &&
        shape[2] > 0 &&
        shape[3] > 0;
    if (input.type != TensorType.float32 ||
        output.type != TensorType.float32 ||
        (!isNhwcImage && !isNchwImage)) {
      throw StateError(
        '$name model expects a float32 [1, height, width, 3] or '
        '[1, 3, height, width] image input '
        'and float32 output; received input ${input.type} $shape and '
        'output ${output.type} ${output.shape}.',
      );
    }
    if (outputElements != null && output.numElements() != outputElements) {
      throw StateError(
        '$name model output must contain $outputElements float32 values; '
        'received shape ${output.shape}.',
      );
    }
    if (output.numElements() <= 0) {
      throw StateError('$name model output tensor is empty.');
    }
    debugPrint(
      '[TFLite] $name tensors: input ${input.type} $shape, '
      'output ${output.type} ${output.shape}.',
    );
  }

  static Future<Map<String, dynamic>> processEncounterPhoto(
    XFile photo, {
    String modality = 'RGB_DAY',
  }) async {
    try {
      if (!isReady) await loadModels();
      if (_yoloInterpreter == null ||
          _flankInterpreter == null ||
          _reidInterpreter == null) {
        throw StateError('Interpreters not initialized.');
      }

      final file = File(photo.path);
      if (!await file.exists()) {
        throw const FileSystemException('Photo file does not exist');
      }

      final bytes = await photo.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        throw const FormatException('Could not decode image.');
      }
      final source = img.bakeOrientation(decoded);

      // 1. YOLOv8 Inference via aspect-ratio preserving letterboxing (640x640 with 114 grey padding)
      final (yoloInputBuffer, yoloScale, yoloPadX, yoloPadY) =
          _imageToFlatBufferLetterbox(source, _yoloInputResolution);

      debugPrint(
        '[TFLite] Running YOLO with letterbox scale=$yoloScale, pad=($yoloPadX, $yoloPadY), '
        'resolution=$_yoloInputResolution, inputBytes=${yoloInputBuffer.lengthInBytes}.',
      );
      _yoloInterpreter!.runInference([yoloInputBuffer]);
      final yoloOutputTensor = _yoloInterpreter!.getOutputTensors().first;
      final yoloOutputShape = yoloOutputTensor.shape;
      final yoloOutputBuffer = Float32List(_tensorElementCount(yoloOutputShape))
          .buffer;
      yoloOutputTensor.copyTo(yoloOutputBuffer);
      debugPrint(
        '[TFLite] YOLO inference output shape=$yoloOutputShape, '
        'elements=${_tensorElementCount(yoloOutputShape)}, '
        'outputBytes=${yoloOutputBuffer.lengthInBytes}.',
      );

      final detection = _decodeDetection(
        Float32List.view(yoloOutputBuffer),
        yoloOutputShape,
        scale: yoloScale,
        padX: yoloPadX,
        padY: yoloPadY,
        sourceWidth: source.width,
        sourceHeight: source.height,
      );
      if (detection == null) {
        if (kDebugMode) {
          debugPrint(
            '[TFLite][YOLO] No detection met threshold '
            '$_detectionThreshold (or fallback $_fallbackThreshold). '
            'source=${source.width}x${source.height}, '
            'letterboxScale=$yoloScale, pad=($yoloPadX, $yoloPadY), '
            'outputShape=$yoloOutputShape.',
          );
        }
        return {
          'status': 'No tiger detected',
          'detected': false,
          'tiger_id': null,
          'common_name': null,
          'matched': false,
          'message': 'No tiger detected',
          'confidence': 0.0,
          'flank': 'Unavailable',
          'embedding_dimensions': 0,
          'detection_box': null,
          'modality': modality.toUpperCase(),
        };
      }
      if (kDebugMode) {
        debugPrint(
          '[TFLite][YOLO] Selected detection '
          'boxPx=(left=${detection.left}, top=${detection.top}, '
          'right=${detection.right}, bottom=${detection.bottom}), '
          'confidence=${detection.confidence}, '
          'threshold=$_detectionThreshold, '
          'source=${source.width}x${source.height}.',
        );
      }
      final crop = _cropImage(source, detection);
      final cropCoverage =
          crop.width * crop.height / (source.width * source.height);
      if (kDebugMode) {
        debugPrint(
          '[TFLite][CROP] boxPx=(left=${detection.left}, '
          'top=${detection.top}, right=${detection.right}, '
          'bottom=${detection.bottom}); crop=${crop.width}x${crop.height}, '
          'source=${source.width}x${source.height}, '
          'imageArea=${(cropCoverage * 100).toStringAsFixed(2)}%. '
          'The crop is resized to each downstream model input shape.',
        );
      }

      // 2. Flank Classifier Inference (using ImageNet normalization)
      final flankInputTensor = _flankInterpreter!.getInputTensors().first;
      final flankInputBuffer = _imageToFlatBuffer(
        crop,
        flankInputTensor.shape,
        useImageNetNorm: true,
      );
      final flankOutputTensor = _flankInterpreter!.getOutputTensors().first;
      final flankOutputBuffer = Float32List(
        _tensorElementCount(flankOutputTensor.shape),
      ).buffer;

      _flankInterpreter!.run(flankInputBuffer, flankOutputBuffer);

      final flankProbs = _toProbabilities(Float32List.view(flankOutputBuffer));
      final flankClass = _argmax(flankProbs);
      final rawFlank = switch (flankClass) {
        0 => 'Left',
        1 => 'Right',
        _ => 'Other',
      };
      // Directional fallback: If the classifier predicts 'Other' or is ambiguous,
      // fallback to whichever side (Left vs Right) had higher relative probability.
      final fallbackFlank = flankProbs[0] >= flankProbs[1] ? 'Left' : 'Right';
      final effectiveFlank = flankClass == 2 ? fallbackFlank : rawFlank;
      final flankFallbackUsed = flankClass == 2;

      if (kDebugMode) {
        debugPrint(
          '[TFLite][FLANK] probabilities=[Left: ${flankProbs[0].toStringAsFixed(4)}, '
          'Right: ${flankProbs[1].toStringAsFixed(4)}, Other: ${flankProbs[2].toStringAsFixed(4)}], '
          'raw=$rawFlank, effective=$effectiveFlank (fallbackUsed=$flankFallbackUsed).',
        );
      }

      // 3. Re-ID Embedding Extraction (Dual Normalization: ImageNet + div255)
      final reidInputTensor = _reidInterpreter!.getInputTensors().first;
      final reidOutputTensor = _reidInterpreter!.getOutputTensors().first;
      final reidElementCount = _tensorElementCount(reidOutputTensor.shape);

      // Pass A: ImageNet Normalization
      final reidInputBufferImn = _imageToFlatBuffer(
        crop,
        reidInputTensor.shape,
        useImageNetNorm: true,
      );
      final reidOutputBufferImn = Float32List(reidElementCount).buffer;
      _reidInterpreter!.run(reidInputBufferImn, reidOutputBufferImn);
      final embeddingImn = Float32List.view(reidOutputBufferImn).toList(growable: false);

      // Pass B: Div255 Normalization
      final reidInputBufferDiv = _imageToFlatBuffer(
        crop,
        reidInputTensor.shape,
        useImageNetNorm: false,
      );
      final reidOutputBufferDiv = Float32List(reidElementCount).buffer;
      _reidInterpreter!.run(reidInputBufferDiv, reidOutputBufferDiv);
      final embeddingDiv = Float32List.view(reidOutputBufferDiv).toList(growable: false);

      final embeddingL2Norm = math.sqrt(
        embeddingImn.fold<double>(0, (sum, value) => sum + value * value),
      );
      if (kDebugMode) {
        debugPrint(
          '[TFLite][RE-ID] Extracted dual ${embeddingImn.length}-D embeddings (ImageNet & div255), '
          'L2 norm=$embeddingL2Norm, '
          'modality=${modality.toUpperCase()}, flank=${effectiveFlank.toUpperCase()}.',
        );
      }

      // 4. Query Database (`wildcard.db`) via DatabaseService with Dual Embeddings
      final match = await DatabaseService.findBestTigerMatch(
        embeddingImn,
        alternateEmbedding: embeddingDiv,
        flankSide: effectiveFlank.toUpperCase(),
        modality: modality.toUpperCase(),
      );
      final matchedProfileFlank = match['matched'] == true
          ? (match['profile_flank'] as String?)?.toUpperCase()
          : null;
      final resolvedFlank = matchedProfileFlank == 'LEFT'
          ? 'Left'
          : matchedProfileFlank == 'RIGHT'
          ? 'Right'
          : effectiveFlank;

      final bool isMatched = match['matched'] == true;
      final bool needsReview = match['needs_review'] == true;
      return {
        'status': isMatched
            ? 'Catalog match accepted'
            : needsReview
            ? 'Tiger detected; manual review recommended'
            : 'Tiger detected; identity unverified',
        'detected': true,
        ...match,
        'confidence': detection.confidence,
        'flank': resolvedFlank,
        'flank_classifier': rawFlank,
        'flank_fallback_used': flankFallbackUsed,
        'fallback_flank': fallbackFlank,
        'flank_probabilities': flankProbs,
        'source_width': source.width,
        'source_height': source.height,
        'detection_box': {
          'left': detection.left,
          'top': detection.top,
          'right': detection.right,
          'bottom': detection.bottom,
        },
        'embedding': embeddingImn,
        'embedding_dimensions': embeddingImn.length,
        'embedding_l2_norm': embeddingL2Norm,
        'modality': modality.toUpperCase(),
      };
    } catch (e, stack) {
      debugPrint('[TfliteService] Error during processing: $e\n$stack');
      return {
        'status': 'Inference failed: $e',
        'detected': false,
        'tiger_id': null,
        'common_name': null,
        'confidence': 0.0,
        'flank': 'Unavailable',
        'embedding_dimensions': 0,
      };
    }
  }

  static const double _imnMeanR = 0.485;
  static const double _imnMeanG = 0.456;
  static const double _imnMeanB = 0.406;
  static const double _imnStdR = 0.229;
  static const double _imnStdG = 0.224;
  static const double _imnStdB = 0.225;

  static (ByteBuffer buffer, double scale, double padX, double padY)
      _imageToFlatBufferLetterbox(
    img.Image source,
    int targetSize,
  ) {
    final scale = targetSize / math.max(source.width, source.height);
    final newWidth = (source.width * scale).round();
    final newHeight = (source.height * scale).round();
    final padX = (targetSize - newWidth) / 2.0;
    final padY = (targetSize - newHeight) / 2.0;

    final resized = img.copyResize(
      source,
      width: newWidth,
      height: newHeight,
      interpolation: img.Interpolation.linear,
    );

    final values = Float32List(targetSize * targetSize * 3);
    // Ultralytics YOLOv8 letterbox neutral grey pad (114/255.0 = ~0.4470588)
    const double padVal = 114.0 / 255.0;
    values.fillRange(0, values.length, padVal);

    final startX = padX.round();
    final startY = padY.round();

    for (var y = 0; y < newHeight; y++) {
      final destY = startY + y;
      if (destY < 0 || destY >= targetSize) continue;
      final rowOffset = destY * targetSize * 3;
      for (var x = 0; x < newWidth; x++) {
        final destX = startX + x;
        if (destX < 0 || destX >= targetSize) continue;
        final pixel = resized.getPixel(x, y);
        final pixelIndex = rowOffset + destX * 3;
        values[pixelIndex] = pixel.r.toDouble() / 255.0;
        values[pixelIndex + 1] = pixel.g.toDouble() / 255.0;
        values[pixelIndex + 2] = pixel.b.toDouble() / 255.0;
      }
    }

    return (values.buffer, scale, padX, padY);
  }

  static ByteBuffer _imageToFlatBuffer(
    img.Image source,
    List<int> shape, {
    bool useImageNetNorm = false,
  }) {
    final (height, width) = _imageTensorDimensions(shape);
    final isNhwc = shape[3] == 3;
    final resized = img.copyResize(source, width: width, height: height);
    final values = Float32List(_tensorElementCount(shape));

    if (isNhwc) {
      var index = 0;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final pixel = resized.getPixel(x, y);
          final rNorm = pixel.r.toDouble() / 255.0;
          final gNorm = pixel.g.toDouble() / 255.0;
          final bNorm = pixel.b.toDouble() / 255.0;
          values[index++] =
              useImageNetNorm ? (rNorm - _imnMeanR) / _imnStdR : rNorm;
          values[index++] =
              useImageNetNorm ? (gNorm - _imnMeanG) / _imnStdG : gNorm;
          values[index++] =
              useImageNetNorm ? (bNorm - _imnMeanB) / _imnStdB : bNorm;
        }
      }
    } else {
      final planeSize = width * height;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final pixel = resized.getPixel(x, y);
          final pixelIndex = y * width + x;
          final rNorm = pixel.r.toDouble() / 255.0;
          final gNorm = pixel.g.toDouble() / 255.0;
          final bNorm = pixel.b.toDouble() / 255.0;
          values[pixelIndex] =
              useImageNetNorm ? (rNorm - _imnMeanR) / _imnStdR : rNorm;
          values[planeSize + pixelIndex] =
              useImageNetNorm ? (gNorm - _imnMeanG) / _imnStdG : gNorm;
          values[2 * planeSize + pixelIndex] =
              useImageNetNorm ? (bNorm - _imnMeanB) / _imnStdB : bNorm;
        }
      }
    }
    return values.buffer;
  }

  static int _tensorElementCount(List<int> shape) {
    if (shape.isEmpty || shape.any((dimension) => dimension <= 0)) {
      throw ArgumentError.value(
        shape,
        'shape',
        'Tensor dimensions must all be positive.',
      );
    }
    return shape.fold<int>(1, (a, b) => a * b);
  }

  static (int height, int width) _imageTensorDimensions(List<int> shape) {
    if (shape.length == 4 &&
        shape[0] == 1 &&
        shape[1] > 0 &&
        shape[2] > 0 &&
        shape[3] == 3) {
      return (shape[1], shape[2]);
    }
    if (shape.length == 4 &&
        shape[0] == 1 &&
        shape[1] == 3 &&
        shape[2] > 0 &&
        shape[3] > 0) {
      return (shape[2], shape[3]);
    }
    throw ArgumentError.value(
      shape,
      'shape',
      'Expected float32 NHWC [1, height, width, 3] or NCHW '
          '[1, 3, height, width] image tensor.',
    );
  }

  static _Detection? _decodeDetection(
    Float32List output,
    List<int> shape, {
    required double scale,
    required double padX,
    required double padY,
    required int sourceWidth,
    required int sourceHeight,
  }) {
    if (output.isEmpty ||
        shape.length < 2 ||
        scale <= 0) {
      return null;
    }

    final finalDimension = shape.last;
    final penultimateDimension = shape[shape.length - 2];

    // Ultralytics NMS exports use [1, detections, (x1, y1, x2, y2, score, class)].
    if (finalDimension == 6 &&
        penultimateDimension <= 300 &&
        output.length >= penultimateDimension * 6) {
      _debugLogYoloCandidates(
        output,
        candidates: penultimateDimension,
        attributes: 6,
        channelsFirst: false,
        scale: scale,
        padX: padX,
        padY: padY,
        sourceWidth: sourceWidth,
        sourceHeight: sourceHeight,
        isNmsOutput: true,
      );
      _Detection? best;
      _Detection? highestScoringBox;
      var highestScore = double.negativeInfinity;
      for (var i = 0; i < penultimateDimension; i++) {
        final offset = i * 6;
        final score = output[offset + 4];
        if (!score.isFinite) continue;
        final classId = output[offset + 5];
        if (!classId.isFinite || classId != _tigerClassIndex) continue;
        final box = _scaleBox(
          output[offset],
          output[offset + 1],
          output[offset + 2],
          output[offset + 3],
          scale: scale,
          padX: padX,
          padY: padY,
          sourceWidth: sourceWidth,
          sourceHeight: sourceHeight,
          isCenterBox: false,
        );
        if (box == null) continue;
        if (score > highestScore) {
          highestScore = score;
          highestScoringBox = box.copyWith(confidence: score);
        }
        if (score < _detectionThreshold) continue;
        final boxArea = (box.right - box.left) * (box.bottom - box.top);
        final sourceArea = sourceWidth * sourceHeight;
        if (sourceArea > 0 && boxArea / sourceArea < _minBoxAreaFraction) continue;
        if (best == null || score > best.confidence) {
          best = box.copyWith(confidence: score);
        }
      }
      best ??= (highestScore >= _fallbackThreshold ? highestScoringBox : null);
      return best;
    }

    final channelsFirst =
        shape.length >= 3 &&
        penultimateDimension >= 5 &&
        penultimateDimension <= 128 &&
        (finalDimension > penultimateDimension || finalDimension < 5);
    final attributes = channelsFirst ? penultimateDimension : finalDimension;
    if (attributes < 5) return null;
    final candidates = channelsFirst ? finalDimension : penultimateDimension;
    if (candidates <= 0 || output.length < candidates * attributes) return null;

    _debugLogYoloCandidates(
      output,
      candidates: candidates,
      attributes: attributes,
      channelsFirst: channelsFirst,
      scale: scale,
      padX: padX,
      padY: padY,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
    );

    double valueAt(int candidate, int attribute) => channelsFirst
        ? output[attribute * candidates + candidate]
        : output[candidate * attributes + attribute];

    _Detection? best;
    _Detection? highestScoringBox;
    List<double>? highestScoringRawBox;
    var highestScore = double.negativeInfinity;
    for (var candidate = 0; candidate < candidates; candidate++) {
      final centerX = valueAt(candidate, 0);
      final centerY = valueAt(candidate, 1);
      final width = valueAt(candidate, 2);
      final height = valueAt(candidate, 3);
      final confidence = valueAt(candidate, 4);
      if (!confidence.isFinite) continue;

      if (confidence > highestScore) {
        highestScore = confidence;
        highestScoringRawBox = [centerX, centerY, width, height];
      }
      final box = _scaleBox(
        centerX,
        centerY,
        width,
        height,
        scale: scale,
        padX: padX,
        padY: padY,
        sourceWidth: sourceWidth,
        sourceHeight: sourceHeight,
        isCenterBox: true,
      );
      if (box == null) continue;
      if (confidence == highestScore) {
        highestScoringBox = box.copyWith(confidence: confidence);
      }
      if (confidence < _detectionThreshold) continue;
      // Reject boxes smaller than the minimum area fraction.
      final boxArea = (box.right - box.left) * (box.bottom - box.top);
      final sourceArea = sourceWidth * sourceHeight;
      if (sourceArea > 0 && boxArea / sourceArea < _minBoxAreaFraction) continue;
      if (best == null || confidence > best.confidence) {
        best = box.copyWith(confidence: confidence);
      }
    }
    // Accept candidate with fallback threshold if >= 0.25 to prevent false dismissals
    best ??= (highestScore >= _fallbackThreshold ? highestScoringBox : null);

    if (best == null && highestScoringRawBox != null && kDebugMode) {
      debugPrint(
        '[TFLite][YOLO] Highest-confidence candidate did not produce an '
        'accepted detection: '
        'rawCxCyWh=$highestScoringRawBox, '
        'boxPx=${highestScoringBox == null ? 'invalid' : '(left=${highestScoringBox.left}, top=${highestScoringBox.top}, right=${highestScoringBox.right}, bottom=${highestScoringBox.bottom})'}, '
        'confidence=$highestScore, threshold=$_detectionThreshold, fallback=$_fallbackThreshold.',
      );
    }
    return best;
  }

  static void _debugLogYoloCandidates(
    Float32List output, {
    required int candidates,
    required int attributes,
    required bool channelsFirst,
    required double scale,
    required double padX,
    required double padY,
    required int sourceWidth,
    required int sourceHeight,
    bool isNmsOutput = false,
  }) {
    if (!kDebugMode) return;
    double valueAt(int candidate, int attribute) => channelsFirst
        ? output[attribute * candidates + candidate]
        : output[candidate * attributes + attribute];

    const batchSize = 20;
    for (var start = 0; start < candidates; start += batchSize) {
      final end = math.min(start + batchSize, candidates);
      final entries = <String>[];
      for (var candidate = start; candidate < end; candidate++) {
        final x = valueAt(candidate, 0);
        final y = valueAt(candidate, 1);
        final width = valueAt(candidate, 2);
        final height = valueAt(candidate, 3);
        final score = valueAt(candidate, 4);
        final classId = isNmsOutput ? valueAt(candidate, 5) : _tigerClassIndex;
        final classIndex = classId.isFinite ? classId.toInt() : -1;
        final box = _scaleBox(
          x,
          y,
          width,
          height,
          scale: scale,
          padX: padX,
          padY: padY,
          sourceWidth: sourceWidth,
          sourceHeight: sourceHeight,
          isCenterBox: !isNmsOutput,
        );
        final boxText = box == null
            ? 'invalid'
            : '[${box.left.toStringAsFixed(1)},'
                  '${box.top.toStringAsFixed(1)},'
                  '${box.right.toStringAsFixed(1)},'
                  '${box.bottom.toStringAsFixed(1)}]';
        entries.add(
          '#$candidate raw=[$x,$y,$width,$height] '
          'score=$score class=$classIndex boxPx=$boxText',
        );
      }
      debugPrint(
        '[TFLite][YOLO][RAW] candidates $start-${end - 1}/$candidates: '
        '${entries.join('; ')}',
      );
    }
  }

  static _Detection? _scaleBox(
    double x1,
    double y1,
    double x2,
    double y2, {
    required double scale,
    required double padX,
    required double padY,
    required int sourceWidth,
    required int sourceHeight,
    required bool isCenterBox,
    int targetSize = _yoloInputResolution,
  }) {
    if (![x1, y1, x2, y2].every((value) => value.isFinite)) return null;
    final normalized = [x1, y1, x2, y2].every((value) => value.abs() <= 1.5);
    final cx = normalized ? x1 * targetSize : x1;
    final cy = normalized ? y1 * targetSize : y1;
    final bw = normalized ? x2 * targetSize : x2;
    final bh = normalized ? y2 * targetSize : y2;

    final boxX1 = isCenterBox ? cx - bw / 2.0 : cx;
    final boxY1 = isCenterBox ? cy - bh / 2.0 : cy;
    final boxX2 = isCenterBox ? cx + bw / 2.0 : bw;
    final boxY2 = isCenterBox ? cy + bh / 2.0 : bh;

    // Convert from letterbox 640x640 space back to source image coordinates
    final left = (boxX1 - padX) / scale;
    final top = (boxY1 - padY) / scale;
    final right = (boxX2 - padX) / scale;
    final bottom = (boxY2 - padY) / scale;

    if (right <= left || bottom <= top) return null;

    final clampedLeft = left.clamp(0.0, (sourceWidth - 1).toDouble());
    final clampedTop = top.clamp(0.0, (sourceHeight - 1).toDouble());
    final clampedRight = right.clamp(clampedLeft + 1.0, sourceWidth.toDouble());
    final clampedBottom = bottom.clamp(clampedTop + 1.0, sourceHeight.toDouble());

    return _Detection(
      left: clampedLeft,
      top: clampedTop,
      right: clampedRight,
      bottom: clampedBottom,
      confidence: 0,
    );
  }

  static img.Image _cropImage(img.Image source, _Detection det) {
    // Add small 2% padding margin around the detection box to ensure flank stripes are intact
    final marginX = (det.right - det.left) * 0.02;
    final marginY = (det.bottom - det.top) * 0.02;
    final left = (det.left - marginX).floor().clamp(0, source.width - 1);
    final top = (det.top - marginY).floor().clamp(0, source.height - 1);
    final right = (det.right + marginX).ceil().clamp(left + 1, source.width);
    final bottom = (det.bottom + marginY).ceil().clamp(top + 1, source.height);
    return img.copyCrop(
      source,
      x: left,
      y: top,
      width: right - left,
      height: bottom - top,
    );
  }

  static List<double> _toProbabilities(Float32List logits) {
    if (logits.isEmpty || logits.any((value) => !value.isFinite)) {
      throw const FormatException(
        'Flank classifier returned empty or non-finite class scores.',
      );
    }
    final maxLogit = logits.reduce(math.max);
    final exps = logits.map((l) => math.exp(l - maxLogit)).toList();
    final sum = exps.fold<double>(0, (a, b) => a + b);
    return exps.map((e) => e / sum).toList();
  }

  static int _argmax(List<double> values) {
    if (values.isEmpty) {
      throw const FormatException('Flank classifier returned no classes.');
    }
    var bestIndex = 0;
    for (var i = 1; i < values.length; i++) {
      if (values[i] > values[bestIndex]) bestIndex = i;
    }
    return bestIndex;
  }

  static void disposeModels() {
    _yoloInterpreter?.close();
    _flankInterpreter?.close();
    _reidInterpreter?.close();
    _yoloInterpreter = null;
    _flankInterpreter = null;
    _reidInterpreter = null;
  }
}

class _Detection {
  const _Detection({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.confidence,
  });
  final double left;
  final double top;
  final double right;
  final double bottom;
  final double confidence;

  _Detection copyWith({double? confidence}) => _Detection(
    left: left,
    top: top,
    right: right,
    bottom: bottom,
    confidence: confidence ?? this.confidence,
  );
}
