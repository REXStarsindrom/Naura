import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/motion/motion.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/mint_backdrop.dart';
import '../../domain/auth_repository.dart';
import '../auth_controller.dart';

const _codeLength = 6;
const _resendSeconds = 30;

class OtpPage extends ConsumerStatefulWidget {
  const OtpPage({super.key, required this.phone});

  /// Sudah dalam format +62...
  final String phone;

  @override
  ConsumerState<OtpPage> createState() => _OtpPageState();
}

class _OtpPageState extends ConsumerState<OtpPage>
    with SingleTickerProviderStateMixin {
  final _code = TextEditingController();
  final _focus = FocusNode();
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  Timer? _ticker;
  int _secondsLeft = _resendSeconds;
  bool _verifying = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _code.addListener(_onChanged);
    _startCountdown();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _shake.dispose();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _ticker?.cancel();
    setState(() => _secondsLeft = _resendSeconds);
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _secondsLeft = max(0, _secondsLeft - 1));
      if (_secondsLeft == 0) t.cancel();
    });
  }

  void _onChanged() {
    setState(() => _error = null);
    if (_code.text.length == _codeLength && !_verifying) _verify();
  }

  Future<void> _verify() async {
    setState(() => _verifying = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .verifyOtp(widget.phone, _code.text);
      HapticFeedback.mediumImpact();
      // Router berpindah sendiri begitu pengguna tercatat masuk.
    } on OtpException catch (e) {
      _reject(switch (e.reason) {
        OtpFailure.invalid => 'Kode salah. Periksa lagi.',
        OtpFailure.expired => 'Kode sudah kedaluwarsa. Kirim ulang kode.',
        OtpFailure.locked =>
          'Terlalu banyak percobaan salah. Kirim ulang kode.',
      }, allowResend: e.reason != OtpFailure.invalid);
    } on TooManyRequestsException {
      _reject('Terlalu sering mencoba. Tunggu satu menit.');
    } catch (_) {
      _reject('Tidak bisa terhubung. Periksa sinyal lalu coba lagi.');
    }
  }

  void _reject(String message, {bool allowResend = false}) {
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    _code.removeListener(_onChanged);
    _code.clear();
    _code.addListener(_onChanged);
    if (allowResend) {
      _ticker?.cancel();
      _secondsLeft = 0;
    }
    setState(() {
      _verifying = false;
      _error = message;
    });
    if (!Motion.reduced(context)) _shake.forward(from: 0);
    _focus.requestFocus();
  }

  Future<void> _resend() async {
    try {
      await ref.read(authControllerProvider.notifier).requestOtp(widget.phone);
      if (!mounted) return;
      _startCountdown();
      setState(() => _error = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Kode baru sudah dikirim.')));
    } on TooManyRequestsException {
      if (mounted) {
        setState(
          () => _error = 'Terlalu sering meminta kode. Tunggu satu menit.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Tidak bisa terhubung. Periksa sinyal lalu coba lagi.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
      ),
      extendBodyBehindAppBar: true,
      body: MintBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xxl,
              48,
              AppSpacing.xxl,
              AppSpacing.xxl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FadeSlideIn(
                  child: Text(
                    'Masukkan kode',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                FadeSlideIn(
                  index: 1,
                  child: Text(
                    'Kode 6 digit sudah dikirim lewat SMS ke ${widget.phone}.',
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(height: 32),
                FadeSlideIn(
                  index: 2,
                  child: AnimatedBuilder(
                    animation: _shake,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(
                        sin(_shake.value * pi * 5) * (1 - _shake.value) * 12,
                        0,
                      ),
                      child: child,
                    ),
                    child: _CodeBoxes(
                      controller: _code,
                      focus: _focus,
                      hasError: _error != null,
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topLeft,
                  child: _error == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 24),
                FadeSlideIn(
                  index: 3,
                  child: _verifying
                      ? const Row(
                          children: [
                            SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppColors.primary,
                              ),
                            ),
                            SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                'Memeriksa kode',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _secondsLeft == 0 ? _resend : null,
                            child: Text(
                              _secondsLeft == 0
                                  ? 'Kirim ulang kode'
                                  : 'Kirim ulang kode dalam $_secondsLeft detik',
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Enam kotak yang hanya tampilan. Input sungguhan adalah satu TextField transparan di atasnya,
/// jadi papan ketik, tempel, isi otomatis SMS, dan pembaca layar bekerja seperti kolom teks biasa.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({
    required this.controller,
    required this.focus,
    required this.hasError,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, focus]),
      builder: (context, _) {
        final text = controller.text;
        return Stack(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < _codeLength; i++)
                  _Box(
                    char: i < text.length ? text[i] : '',
                    active:
                        focus.hasFocus &&
                        i == text.length.clamp(0, _codeLength - 1),
                    hasError: hasError,
                  ),
              ],
            ),
            Positioned.fill(
              child: Semantics(
                label: 'Kode verifikasi 6 digit',
                textField: true,
                child: TextField(
                  controller: controller,
                  focusNode: focus,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(_codeLength),
                  ],
                  enableInteractiveSelection: false,
                  showCursor: false,
                  style: const TextStyle(color: Colors.transparent),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    counterText: '',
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

class _Box extends StatelessWidget {
  const _Box({
    required this.char,
    required this.active,
    required this.hasError,
  });

  final String char;
  final bool active;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final border = hasError
        ? AppColors.danger
        : active
        ? AppColors.primary
        : char.isNotEmpty
        ? AppColors.primaryBorder
        : AppColors.border;
    return AnimatedContainer(
      duration: Motion.scaled(context, Motion.fast),
      curve: Motion.settle,
      width: 48,
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: char.isNotEmpty ? AppColors.primarySoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: border, width: active || hasError ? 2 : 1.5),
      ),
      child: AnimatedSwitcher(
        duration: Motion.scaled(context, Motion.fast),
        switchInCurve: Motion.spring,
        transitionBuilder: (child, anim) =>
            ScaleTransition(scale: anim, child: child),
        child: Text(
          char,
          key: ValueKey(char),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
