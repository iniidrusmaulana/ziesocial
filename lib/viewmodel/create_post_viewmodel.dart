import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';

class DraftSlideItem {
  final String localId;
  final XFile file;
  final Uint8List bytes;
  final String fileName;
  final bool isVideo;
  Duration? duration;
  bool isTooLong;

  DraftSlideItem({
    required this.localId,
    required this.file,
    required this.bytes,
    required this.fileName,
    required this.isVideo,
    this.duration,
    this.isTooLong = false,
  });
}

class CreatePostViewModel extends ChangeNotifier {
  final ApiClient _apiClient;

  CreatePostViewModel(this._apiClient);

  bool _isLoading = false;
  int _uploadingSlideIndex = 0;
  int _totalSlidesToUpload = 0;
  String? _uploadStatusText;
  String? _errorMessage;
  String? _successMessage;

  bool get isLoading => _isLoading;
  int get uploadingSlideIndex => _uploadingSlideIndex;
  int get totalSlidesToUpload => _totalSlidesToUpload;
  double get uploadProgress => _totalSlidesToUpload > 0
      ? (_uploadingSlideIndex / _totalSlidesToUpload).clamp(0.0, 1.0)
      : 0.0;
  String? get uploadStatusText => _uploadStatusText;
  String? get errorMessage => _errorMessage;
  String? get successMessage => _successMessage;

  Future<bool> createPost({
    required int userId,
    required String imagePath,
    Uint8List? imageBytes,
    String? imageName,
    String caption = '',
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    _uploadingSlideIndex = 0;
    _totalSlidesToUpload = 1;
    _uploadStatusText = 'Mengunggah media...';
    notifyListeners();

    try {
      final response = await _apiClient.upload(
        ApiConstants.createPost,
        filePath: imagePath,
        fileBytes: imageBytes,
        fileName: imageName,
        fieldName: 'image',
        fields: {
          'user_id': userId.toString(),
          'caption': caption,
        },
      );

      _uploadingSlideIndex = 1;
      _successMessage = response['message'];
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      _uploadStatusText = null;
      notifyListeners();
    }
  }

  Future<bool> createMultiSlidePost({
    required int userId,
    required List<DraftSlideItem> slides,
    String caption = '',
  }) async {
    if (slides.isEmpty) {
      _errorMessage = 'Pilih minimal 1 foto atau video terlebih dahulu.';
      notifyListeners();
      return false;
    }
    if (slides.length > ApiConstants.maxPostSlides) {
      _errorMessage =
          'Maksimal ${ApiConstants.maxPostSlides} slide per postingan.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    _uploadingSlideIndex = 0;
    _totalSlidesToUpload = slides.length;
    _uploadStatusText = 'Menyiapkan postingan...';
    notifyListeners();

    int? createdPostId;
    try {
      final initRes = await _apiClient.post(
        ApiConstants.createPost,
        body: {
          'user_id': userId,
          'caption': caption,
          'init_only': 1,
        },
      );

      final postMap = initRes['post'] is Map
          ? Map<String, dynamic>.from(initRes['post'])
          : null;
      createdPostId = int.tryParse(postMap?['id']?.toString() ?? '');
      if (createdPostId == null || createdPostId <= 0) {
        throw Exception('Gagal menginisialisasi postingan.');
      }

      for (int i = 0; i < slides.length; i++) {
        final slide = slides[i];
        _uploadStatusText = 'Mengunggah slide ${i + 1}/${slides.length}...';
        notifyListeners();

        await _apiClient.upload(
          ApiConstants.uploadPostSlide,
          filePath: slide.file.path,
          fileBytes: slide.bytes,
          fileName: slide.fileName,
          fieldName: 'media',
          fields: {
            'post_id': createdPostId.toString(),
            'user_id': userId.toString(),
            'position': i.toString(),
          },
        );

        _uploadingSlideIndex = i + 1;
        notifyListeners();
      }

      _successMessage = 'Postingan berhasil dibuat.';
      return true;
    } catch (e) {
      if (createdPostId != null && createdPostId > 0) {
        try {
          await _apiClient.post(
            ApiConstants.deletePost,
            body: {
              'post_id': createdPostId,
              'user_id': userId,
            },
          );
        } catch (_) {}
      }
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isLoading = false;
      _uploadStatusText = null;
      notifyListeners();
    }
  }
}
