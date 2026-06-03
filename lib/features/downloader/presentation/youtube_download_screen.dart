import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../domain/download_item.dart';
import '../services/download_service.dart';
import '../../../viewmodels/music_player_viewmodel.dart';
import '../../../models/track.dart';

class YoutubeDownloadScreen extends StatefulWidget {
  const YoutubeDownloadScreen({Key? key}) : super(key: key);

  @override
  State<YoutubeDownloadScreen> createState() => _YoutubeDownloadScreenState();
}

class _YoutubeDownloadScreenState extends State<YoutubeDownloadScreen> {
  final TextEditingController _urlController = TextEditingController();
  bool _isFetching = false;
  String? _fetchError;
  DownloadItem? _previewItem;
  String _downloaderVersion = 'جاري التحقق...';

  // Editing controllers for the preview card
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _reciterController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _checkClipboard();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final service = Provider.of<DownloadService>(context, listen: false);
      final version = await service.getDownloaderVersion();
      debugPrint("Loaded downloader version: $version");
      if (mounted) {
        setState(() {
          _downloaderVersion = version;
        });
      }
    } catch (e) {
      debugPrint("Error loading downloader version: $e");
      if (mounted) {
        setState(() {
          _downloaderVersion = 'خطأ: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _urlController.dispose();
    _titleController.dispose();
    _reciterController.dispose();
    super.dispose();
  }

  Future<void> _checkClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (_isYoutubeUrl(text)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 4),
            backgroundColor: Theme.of(context).primaryColor,
            content: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () {
                    setState(() {
                      _urlController.text = text;
                    });
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    _fetchVideoInfo();
                  },
                  child: const Text(
                    'لصق',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
                  ),
                ),
                const Text(
                  'تم كشف رابط يوتيوب في الحافظة',
                  style: TextStyle(color: Colors.white, fontFamily: 'Cairo'),
                ),
              ],
            ),
          ),
        );
      }
    }
  }

  bool _isYoutubeUrl(String url) {
    return url.contains('youtube.com/') || url.contains('youtu.be/');
  }

  Future<void> _fetchVideoInfo() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) return;

    if (!_isYoutubeUrl(url)) {
      setState(() {
        _fetchError = 'الرجاء إدخال رابط يوتيوب صالح';
      });
      return;
    }

    setState(() {
      _isFetching = true;
      _fetchError = null;
      _previewItem = null;
    });

    try {
      final service = Provider.of<DownloadService>(context, listen: false);
      final item = await service.fetchVideoInfo(url);
      if (item != null) {
        setState(() {
          _previewItem = item;
          _titleController.text = item.title;
          _reciterController.text = item.reciter;
        });
      } else {
        setState(() {
          _fetchError = 'فشل جلب بيانات الفيديو. يرجى التحقق من الاتصال بالإنترنت.';
        });
      }
    } catch (e) {
      setState(() {
        _fetchError = e.toString().replaceAll('Exception:', '').trim();
      });
    } finally {
      setState(() {
        _isFetching = false;
      });
    }
  }

  Future<void> _startDownload() async {
    if (_previewItem == null) return;

    final vm = Provider.of<MusicPlayerViewModel>(context, listen: false);
    final targetDir = vm.selectedDirectory;

    if (targetDir == null || targetDir.isEmpty) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('تنبيه', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold)),
          content: const Text(
            'يرجى تحديد مجلد لحفظ سور القرآن الكريم أولاً من الصفحة الرئيسية للمكتبة.',
            textAlign: TextAlign.right,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('حسنًا'),
            )
          ],
        ),
      );
      return;
    }

    // Save edited values
    final finalItem = _previewItem!.copyWith(
      title: _titleController.text.trim(),
      reciter: _reciterController.text.trim(),
    );

    final service = Provider.of<DownloadService>(context, listen: false);
    await service.startDownload(finalItem, targetDir);

    setState(() {
      _previewItem = null;
      _urlController.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: Colors.green,
        content: Text('بدأ التحميل بنجاح في الخلفية', textAlign: TextAlign.right, style: TextStyle(fontFamily: 'Cairo')),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final hrs = seconds ~/ 3600;
    final mins = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    final minsStr = mins.toString().padLeft(2, '0');
    final secsStr = secs.toString().padLeft(2, '0');

    if (hrs > 0) {
      return '$hrs:$minsStr:$secsStr';
    }
    return '$mins:$secsStr';
  }

  Future<void> _updateDownloaderBinary(BuildContext context) async {
    final theme = Theme.of(context);
    
    // Show a loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: theme.cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        content: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            const Text(
              'جاري تحديث محرك التحميل...\nقد يستغرق ذلك دقيقة',
              textAlign: TextAlign.right,
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 20),
            CircularProgressIndicator(color: theme.primaryColor),
          ],
        ),
      ),
    );

    try {
      final service = Provider.of<DownloadService>(context, listen: false);
      await service.updateDownloader();
      await _loadVersion();
      if (context.mounted) {
        Navigator.pop(context); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.green,
            content: Text(
              'تم تحديث محرك التحميل بنجاح إلى أحدث نسخة',
              textAlign: TextAlign.right,
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context); // Close loading dialog
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            backgroundColor: theme.cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: const Text('فشل التحديث', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold)),
            content: Text(
              'تعذر تحديث محرك التحميل: $e',
              textAlign: TextAlign.right,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('حسنًا'),
              )
            ],
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.white;
    final primaryColor = theme.primaryColor;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.appBarTheme.backgroundColor,
          elevation: 0,
          title: const Text(
            'التحميل من اليوتيوب',
            style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
          ),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.system_update_alt_outlined),
              onPressed: () => _updateDownloaderBinary(context),
              tooltip: 'تحديث محرك التحميل',
            ),
          ],
          bottom: TabBar(
            labelColor: primaryColor,
            unselectedLabelColor: Colors.grey,
            indicatorColor: primaryColor,
            labelStyle: const TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold, fontSize: 16),
            tabs: const [
              Tab(text: 'التحميل والطلبات'),
              Tab(text: 'سجل التحميلات'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildDownloadTab(theme, textColor, primaryColor),
            _buildHistoryTab(theme, textColor, primaryColor),
          ],
        ),
      ),
    );
  }

  Widget _buildDownloadTab(ThemeData theme, Color textColor, Color primaryColor) {
    final downloader = Provider.of<DownloadService>(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Text(
              'نسخة محرك التحميل: $_downloaderVersion',
              style: TextStyle(color: textColor.withOpacity(0.5), fontSize: 12, fontFamily: 'Cairo', fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
            ),
          ),
          // URL Paste Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: textColor.withOpacity(0.05)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.link, color: primaryColor),
                    const SizedBox(width: 8),
                    Text(
                      'رابط مقطع اليوتيوب',
                      style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.paste, color: primaryColor),
                      onPressed: () async {
                        final data = await Clipboard.getData(Clipboard.kTextPlain);
                        if (data?.text != null) {
                          _urlController.text = data!.text!;
                        }
                      },
                      tooltip: 'لصق الرابط',
                    ),
                    Expanded(
                      child: TextField(
                        controller: _urlController,
                        style: TextStyle(color: textColor),
                        textAlign: TextAlign.left,
                        decoration: InputDecoration(
                          hintText: 'https://www.youtube.com/watch?v=...',
                          hintStyle: TextStyle(color: textColor.withOpacity(0.4)),
                          filled: true,
                          fillColor: theme.scaffoldBackgroundColor,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _isFetching ? null : _fetchVideoInfo,
                  icon: _isFetching
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.search),
                  label: const Text('جلب بيانات المقطع', style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Error message
          if (_fetchError != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                ),
                child: Text(
                  _fetchError!,
                  style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
              ),
            ),

          // Preview Card
          if (_previewItem != null) _buildPreviewCard(theme, textColor, primaryColor),

          const SizedBox(height: 24),

          // Queue Section Title
          if (downloader.queue.isNotEmpty) ...[
            Text(
              'التحميلات الحالية (${downloader.queue.length})',
              style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 18),
              textAlign: TextAlign.right,
            ),
            const SizedBox(height: 12),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: downloader.queue.length,
              itemBuilder: (context, idx) {
                final item = downloader.queue[idx];
                return _buildQueueItem(item, theme, textColor, primaryColor);
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPreviewCard(ThemeData theme, Color textColor, Color primaryColor) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: primaryColor.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              alignment: Alignment.bottomRight,
              children: [
                Image.network(
                  _previewItem!.thumbnailUrl,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (c, e, s) => Container(
                    height: 180,
                    color: theme.scaffoldBackgroundColor,
                    child: const Icon(Icons.image, size: 64, color: Colors.grey),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _formatDuration(_previewItem!.durationSeconds),
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Editable Title
          Text(
            'عنوان التلاوة / السورة:',
            style: TextStyle(color: textColor.withOpacity(0.7), fontSize: 13, fontWeight: FontWeight.bold),
            textAlign: TextAlign.right,
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _titleController,
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              filled: true,
              fillColor: theme.scaffoldBackgroundColor,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Editable Reciter
          Text(
            'القارئ / الملقي:',
            style: TextStyle(color: textColor.withOpacity(0.7), fontSize: 13, fontWeight: FontWeight.bold),
            textAlign: TextAlign.right,
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _reciterController,
            style: TextStyle(color: textColor, fontWeight: FontWeight.bold),
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              filled: true,
              fillColor: theme.scaffoldBackgroundColor,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _startDownload,
            icon: const Icon(Icons.download_for_offline),
            label: const Text('تنزيل الملف الصوتي'),
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ],
      ),
    );
  }
          Widget _buildQueueItem(DownloadItem item, ThemeData theme, Color textColor, Color primaryColor) {
    final service = Provider.of<DownloadService>(context);
    final vm = Provider.of<MusicPlayerViewModel>(context, listen: false);

    String statusText = '';
    if (item.status == DownloadStatus.pending) {
      statusText = 'في الانتظار...';
    } else if (item.status == DownloadStatus.paused) {
      statusText = 'متوقف مؤقتًا';
    } else {
      statusText = 'تحميل: %${(item.progress * 100).toInt()}';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: textColor.withOpacity(0.04)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // Cancel/Delete Button
              IconButton(
                icon: const Icon(Icons.close, color: Colors.red),
                onPressed: () => service.cancelDownload(item.id),
                tooltip: 'إلغاء التحميل',
              ),
              // Play/Pause Control Button
              IconButton(
                  icon: Icon(
                    item.status == DownloadStatus.paused ? Icons.play_arrow : Icons.pause,
                    color: primaryColor,
                  ),
                  onPressed: () {
                    if (item.status == DownloadStatus.paused) {
                      service.resumeDownload(item.id, vm.selectedDirectory ?? '');
                    } else {
                      service.pauseDownload(item.id);
                    }
                  },
                  tooltip: item.status == DownloadStatus.paused ? 'استئناف' : 'إيقاف مؤقت',
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(color: textColor, fontWeight: FontWeight.bold, fontSize: 14),
                      textDirection: TextDirection.rtl,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      item.reciter,
                      style: TextStyle(color: textColor.withOpacity(0.6), fontSize: 12),
                      textDirection: TextDirection.rtl,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                statusText,
                style: TextStyle(
                  color: primaryColor,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                _formatDuration(item.durationSeconds),
                style: TextStyle(color: textColor.withOpacity(0.5), fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: item.progress,
              backgroundColor: theme.scaffoldBackgroundColor,
              valueColor: AlwaysStoppedAnimation<Color>(
                item.status == DownloadStatus.paused ? Colors.orange : primaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(ThemeData theme, Color textColor, Color primaryColor) {
    final downloader = Provider.of<DownloadService>(context);
    final vm = Provider.of<MusicPlayerViewModel>(context, listen: false);

    if (downloader.history.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.download_done_outlined, size: 64, color: textColor.withOpacity(0.2)),
            const SizedBox(height: 16),
            Text(
              'لا توجد تحميلات سابقة',
              style: TextStyle(color: textColor.withOpacity(0.4), fontSize: 16, fontWeight: FontWeight.bold, fontFamily: 'Cairo'),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: () => downloader.clearHistory(),
                icon: const Icon(Icons.delete_sweep, color: Colors.red),
                label: const Text('مسح السجل', style: TextStyle(color: Colors.red, fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
              ),
              Text(
                'إجمالي التنزيلات: ${downloader.history.length}',
                style: TextStyle(color: textColor.withOpacity(0.6), fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: downloader.history.length,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemBuilder: (context, idx) {
              final item = downloader.history[idx];
              final isSuccess = item.status == DownloadStatus.completed;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: textColor.withOpacity(0.04)),
                ),
                child: Row(
                  children: [
                    // Action Buttons (Play / Retry / Delete)
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => downloader.deleteHistoryItem(item.id),
                    ),
                    if (isSuccess && item.filePath != null)
                      IconButton(
                        icon: const Icon(Icons.play_circle_fill, color: Colors.green, size: 28),
                        onPressed: () {
                          // Find track inside active player library or create new
                          final filePath = item.filePath!;
                          final matchIdx = vm.libraryTracks.indexWhere((t) => t.filePath == filePath);
                          
                          if (matchIdx != -1) {
                            vm.playTrack(vm.libraryTracks[matchIdx]);
                          } else {
                            final newTrack = Track(
                              id: item.title,
                              title: item.title,
                              duration: Duration(seconds: item.durationSeconds),
                              filePath: filePath,
                              gradientFrom: const Color(0xFF667EEA),
                              gradientTo: const Color(0xFF764BA2),
                            );
                            vm.playTrack(newTrack);
                          }
                          
                          // Switch to playing screen
                          vm.showNowPlaying = true;
                          
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              backgroundColor: primaryColor,
                              content: Text('جاري تشغيل: ${item.title}', textAlign: TextAlign.right, style: const TextStyle(fontFamily: 'Cairo')),
                            ),
                          );
                        },
                      )
                    else if (item.status == DownloadStatus.failed)
                      IconButton(
                        icon: Icon(Icons.refresh, color: primaryColor),
                        onPressed: () => downloader.retryDownload(item.id, vm.selectedDirectory ?? ''),
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            item.title,
                            style: TextStyle(
                              color: textColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              decoration: isSuccess ? null : TextDecoration.lineThrough,
                            ),
                            textDirection: TextDirection.rtl,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            item.reciter,
                            style: TextStyle(color: textColor.withOpacity(0.6), fontSize: 12),
                            textDirection: TextDirection.rtl,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Text(
                                  isSuccess
                                      ? 'تم التحميل بنجاح'
                                      : (item.error ?? 'فشل التحميل'),
                                  style: TextStyle(
                                    color: isSuccess ? Colors.green : Colors.red,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.right,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 2,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                isSuccess ? Icons.check_circle : Icons.error,
                                size: 14,
                                color: isSuccess ? Colors.green : Colors.red,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
