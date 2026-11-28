import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// ═══════════════════════════════════════════════════════════════
/// 🎙️ زر الميكروفون — تحويل الكلام إلى نص (Speech-to-Text)
/// ───────────────────────────────────────────────────────────────
/// زر دائري بيتحول لأحمر نابض أثناء الاستماع، ولما ينتهي التسجيل
/// بيضيف النص المُتعرَّف عليه لحقل النص (TextEditingController)
/// بدون مسح النص الموجود قبله.
///
/// الاستخدام:
///   MicSpeechButton(controller: detailsController, isDark: isDark)
/// ═══════════════════════════════════════════════════════════════
class MicSpeechButton extends StatefulWidget {
  final TextEditingController controller;
  final bool isDark;

  const MicSpeechButton({
    super.key,
    required this.controller,
    this.isDark = false,
  });

  @override
  State<MicSpeechButton> createState() => _MicSpeechButtonState();
}

class _MicSpeechButtonState extends State<MicSpeechButton> {
  final SpeechToText _speech = SpeechToText();
  bool _listening = false;
  bool _available = false;
  String _words = '';
  // 🆕 النص اللي كان موجود قبل بدء التسجيل (عشان الـ live update من غير تكرار)
  String _baseText = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final available = await _speech.initialize(
        onError: (_) {},
        onStatus: _onStatus,
      );
      if (mounted) setState(() => _available = available);
    } catch (_) {
      if (mounted) setState(() => _available = false);
    }
  }

  // لما حالة التعرف تخلص، ثبت النص النهائي
  void _onStatus(String status) {
    if ((status == 'done' || status == 'notListening') && _listening) {
      _finalizeWords();
    }
  }

  // 🆕 تثبيت النص النهائي وإيقاف حالة الاستماع
  void _finalizeWords() {
    if (!mounted) return;
    setState(() {
      _listening = false;
      _words = '';
    });
  }

  Future<void> _toggle() async {
    // ⏹️ إيقاف الاستماع
    if (_listening) {
      await _speech.stop();
      _finalizeWords();
      return;
    }

    // ▶️ بدء الاستماع
    if (!_available) {
      final ok = await _speech.initialize(
        onError: (_) {},
        onStatus: _onStatus,
      );
      if (!ok) {
        _snack('التعرف على الكلام غير متاح — تأكد من إذن الميكروفون');
        return;
      }
      setState(() => _available = true);
    }

    setState(() {
      _listening = true;
      _words = '';
      _baseText = widget.controller.text; // احفظ النص الموجود
    });

    // جرّب اللهجة المصرية أولاً، ولو مش مدعومة جرّب العربي العام، ثم افتراضي الجهاز
    var ok = await _speech.listen(
      onResult: _onResult,
      localeId: 'ar_EG',
      listenFor: const Duration(seconds: 60),
      pauseFor: const Duration(seconds: 2),
    );
    if (!ok) {
      ok = await _speech.listen(
        onResult: _onResult,
        localeId: 'ar',
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 2),
      );
    }
    if (!ok) {
      ok = await _speech.listen(
        onResult: _onResult,
        listenFor: const Duration(seconds: 60),
        pauseFor: const Duration(seconds: 2),
      );
    }
    if (!ok) {
      setState(() => _listening = false);
      _snack('تعذر بدء التعرف على الكلام');
    }
  }

  // 🆕 كتابة النص LIVE مباشرة أثناء الكلام (من غير انتظار stop)
  void _onResult(SpeechRecognitionResult result) {
    final words = result.recognizedWords;
    if (!mounted) return;

    // نكتب النص مباشرة في الحقل (النص الأصلي + الكلام المتعرّف عليه)
    final sep = _baseText.trim().isEmpty ? '' : ' ';
    widget.controller.text = _baseText + sep + words;
    widget.controller.selection = TextSelection.fromPosition(
      TextPosition(offset: widget.controller.text.length),
    );
    setState(() => _words = words);

    // لو النتيجة نهائية، ثبت النص وأوقف الاستماع
    if (result.finalResult) {
      _finalizeWords();
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, textAlign: TextAlign.center),
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFFEF4444),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _toggle,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _listening
              ? const Color(0xFFEF4444)
              : const Color(0xFF6366F1).withOpacity(0.12),
          border: Border.all(
            color: _listening
                ? const Color(0xFFEF4444)
                : const Color(0xFF6366F1).withOpacity(0.3),
            width: 1.5,
          ),
          boxShadow: _listening
              ? [
                  BoxShadow(
                    color: const Color(0xFFEF4444).withOpacity(0.45),
                    blurRadius: 18,
                    spreadRadius: 2,
                  ),
                ]
              : null,
        ),
        child: _listening
            ? const Icon(Icons.mic_rounded, color: Colors.white, size: 22)
            : const Icon(Icons.mic_none_rounded, color: Color(0xFF6366F1), size: 22),
      ),
    );
  }
}
