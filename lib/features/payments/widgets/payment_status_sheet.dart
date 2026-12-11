import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../data/payment_models.dart';
import '../data/pending_payment.dart';
import '../providers.dart';

/// What the customer chose to do when the status sheet closed.
enum PaymentFlowOutcome {
  /// Payment confirmed and the customer tapped "Track your order".
  viewOrder,

  /// Payment confirmed (or abandoned) — nothing more to open.
  done,

  /// The rail failed and the customer wants the card checkout instead.
  tryCard,
}

/// Live window for a shop payment: kicks the rail off, shows the prompt being
/// sent, keeps the customer company while the MoMo PIN prompt waits on their
/// phone, then lands on either a receipt or a plain-language failure with the
/// next step. Without this the sheet used to vanish on "Send Prompt" and the
/// customer had no idea whether anything had happened.
Future<PaymentFlowOutcome> showPaymentStatusSheet({
  required BuildContext context,
  required String amountLabel,
  required String orderNumber,
  required String orderSummary,
  required Future<bool> Function() start,
  PaymentMethod initialMethod = PaymentMethod.mobileMoney,
}) async {
  final result = await showModalBottomSheet<PaymentFlowOutcome>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (_) => _PaymentStatusSheet(
      amountLabel: amountLabel,
      orderNumber: orderNumber,
      orderSummary: orderSummary,
      start: start,
      initialMethod: initialMethod,
    ),
  );
  return result ?? PaymentFlowOutcome.done;
}

class _PaymentStatusSheet extends ConsumerStatefulWidget {
  const _PaymentStatusSheet({
    required this.amountLabel,
    required this.orderNumber,
    required this.orderSummary,
    required this.start,
    required this.initialMethod,
  });

  final String amountLabel;
  final String orderNumber;
  final String orderSummary;
  final Future<bool> Function() start;
  final PaymentMethod initialMethod;

  @override
  ConsumerState<_PaymentStatusSheet> createState() =>
      _PaymentStatusSheetState();
}

class _PaymentStatusSheetState extends ConsumerState<_PaymentStatusSheet> {
  Timer? _ticker;
  int _seconds = 0;
  bool _started = false;
  bool _celebrated = false;
  bool _failedBuzz = false;

  /// The last purchase the session carried, kept for the receipt rows after
  /// the notifier clears `pending`.
  PendingPayment? _receipt;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _seconds++);
    });
    // Start only once the sheet is on screen, so the customer sees the
    // "sending prompt" state rather than the sheet appearing after the call.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _started) return;
      _started = true;
      await widget.start();
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _pop(PaymentFlowOutcome outcome) {
    if (!mounted) return;
    Navigator.of(context).pop(outcome);
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Stop waiting for this payment?'),
        content: const Text(
          'If you already approved the prompt the debit may still go '
          'through. Only cancel if you declined it or never received it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep waiting'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel payment'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await ref.read(paymentSessionProvider.notifier).cancelPending();
    _pop(PaymentFlowOutcome.done);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(paymentSessionProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (session.pending != null) _receipt = session.pending;

    final momo =
        (session.pending?.method ?? widget.initialMethod) ==
        PaymentMethod.mobileMoney;
    final phase = session.phase == PaymentPhase.idle && !_started
        ? PaymentPhase.initiating
        : session.phase;
    final notConfirmed =
        momo &&
        phase == PaymentPhase.awaitingCallback &&
        const {
          'FAILED',
          'DECLINED',
          'CANCELLED',
          'CANCELED',
          'REVERSED',
        }.contains(session.providerStatus);
    final timedOut =
        momo &&
        phase == PaymentPhase.awaitingCallback &&
        session.providerStatus == 'TIMED_OUT';
    final failed = phase == PaymentPhase.failed || notConfirmed;

    if (phase == PaymentPhase.completed && !_celebrated) {
      _celebrated = true;
      HapticFeedback.heavyImpact();
    }
    if (failed && !_failedBuzz) {
      _failedBuzz = true;
      HapticFeedback.mediumImpact();
    }

    return PopScope(
      // Never let an accidental back-swipe hide a prompt the customer is
      // waiting on — the sheet is the only place the status is shown.
      canPop: phase == PaymentPhase.completed || failed || !momo,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92,
        ),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkScaffold : const Color(0xFFF7F6FB),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        clipBehavior: Clip.antiAlias,
        child: AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _SheetHeader(
                amountLabel: widget.amountLabel,
                orderNumber: widget.orderNumber,
                orderSummary: widget.orderSummary,
                phase: phase,
                momo: momo,
                onClose: phase == PaymentPhase.completed || failed
                    ? () => _pop(PaymentFlowOutcome.done)
                    : null,
              ),
              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: phase == PaymentPhase.completed
                        ? _SuccessView(
                            key: const ValueKey('success'),
                            amountLabel: widget.amountLabel,
                            orderNumber: widget.orderNumber,
                            purchase: _receipt,
                          )
                        : failed
                        ? _FailureView(
                            key: const ValueKey('failed'),
                            message: session.message,
                          )
                        : timedOut
                        ? const _ExpiredView(key: ValueKey('expired'))
                        : _WaitingView(
                            key: ValueKey('waiting-$momo'),
                            phase: phase,
                            momo: momo,
                            seconds: _seconds,
                            number: _receipt?.momoNumber,
                            message: session.message,
                            isDark: isDark,
                          ),
                  ),
                ),
              ),
              // The next step is pinned under the scroll area: on a short
              // screen the old scrolling layout hid "I've paid — check"
              // below the fold, so the customer saw a status and no way to
              // act on it.
              _SheetFooter(
                isDark: isDark,
                child: _actions(
                  phase: phase,
                  momo: momo,
                  failed: failed,
                  timedOut: timedOut,
                  busy: session.isBusy,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The single call-to-action for the current phase.
  Widget _actions({
    required PaymentPhase phase,
    required bool momo,
    required bool failed,
    required bool timedOut,
    required bool busy,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final notifier = ref.read(paymentSessionProvider.notifier);

    if (phase == PaymentPhase.completed) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GradientAction(
            label: 'Track your order',
            icon: Icons.local_shipping_rounded,
            onTap: () => _pop(PaymentFlowOutcome.viewOrder),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => _pop(PaymentFlowOutcome.done),
            child: const Text(
              'Done',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      );
    }

    if (failed) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GradientAction(
            label: 'Send a new prompt',
            icon: Icons.phonelink_ring_rounded,
            onTap: () {
              setState(() {
                _failedBuzz = false;
                _seconds = 0;
              });
              notifier.retryMobileMoney();
            },
          ),
          const SizedBox(height: 8),
          _CardFallback(onTap: () => _pop(PaymentFlowOutcome.tryCard)),
          const SizedBox(height: 2),
          TextButton(
            onPressed: () => _pop(PaymentFlowOutcome.done),
            child: Text(
              'Close',
              style: TextStyle(color: scheme.error, fontSize: 13),
            ),
          ),
        ],
      );
    }

    if (timedOut) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GradientAction(
            label: 'Check status first',
            icon: Icons.refresh_rounded,
            onTap: notifier.recheck,
          ),
          const SizedBox(height: 8),
          _CardFallback(onTap: () => _pop(PaymentFlowOutcome.tryCard)),
          const SizedBox(height: 2),
          TextButton(
            onPressed: () => _pop(PaymentFlowOutcome.done),
            child: Text(
              'Close',
              style: TextStyle(color: scheme.error, fontSize: 13),
            ),
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!momo)
          _GradientAction(
            label: busy ? 'Checking…' : "I've paid — check",
            icon: Icons.check_rounded,
            busy: busy,
            onTap: busy ? null : notifier.recheck,
          )
        else if (busy)
          const _GradientAction(
            label: 'Checking…',
            icon: Icons.refresh_rounded,
            busy: true,
            onTap: null,
          )
        else
          _GradientAction(
            label: 'Check status now',
            icon: Icons.refresh_rounded,
            onTap: notifier.recheck,
          ),
        if (!momo)
          TextButton(
            onPressed: notifier.reopenCheckout,
            child: const Text(
              'Reopen checkout page',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        TextButton(
          onPressed: _cancel,
          child: Text(
            'Cancel this payment',
            style: TextStyle(color: scheme.error, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({
    required this.amountLabel,
    required this.orderNumber,
    required this.orderSummary,
    required this.phase,
    required this.momo,
    required this.onClose,
  });

  final String amountLabel;
  final String orderNumber;
  final String orderSummary;
  final PaymentPhase phase;
  final bool momo;
  final VoidCallback? onClose;

  String get _statusLine => switch (phase) {
    PaymentPhase.completed => 'Paid',
    PaymentPhase.failed => 'Not paid',
    PaymentPhase.crediting => 'Completing your order…',
    PaymentPhase.initiating =>
      momo ? 'Sending the MoMo prompt…' : 'Opening secure checkout…',
    PaymentPhase.verifying => momo ? 'Checking your payment…' : 'Verifying…',
    _ => momo ? 'Waiting for your approval' : 'Waiting for your payment',
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 18, 14, 20),
      decoration: const BoxDecoration(gradient: AppColors.heroGradient),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_rounded, size: 16, color: Colors.white70),
              const SizedBox(width: 8),
              const Text(
                'Lidapay Checkout',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
              const Spacer(),
              if (onClose != null)
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                )
              else
                const SizedBox(height: 40),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            amountLabel,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Order $orderNumber · $orderSummary',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: switch (phase) {
                          PaymentPhase.completed => const Color(0xFF4ADE80),
                          PaymentPhase.failed => const Color(0xFFFCA5A5),
                          _ => const Color(0xFFFDE047),
                        },
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      _statusLine,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Waiting
// ---------------------------------------------------------------------------

class _WaitingView extends StatelessWidget {
  const _WaitingView({
    super.key,
    required this.phase,
    required this.momo,
    required this.seconds,
    required this.number,
    required this.message,
    required this.isDark,
  });

  final PaymentPhase phase;
  final bool momo;
  final int seconds;
  final String? number;
  final String? message;
  final bool isDark;

  bool get _stillSending => phase == PaymentPhase.initiating;

  String get _title {
    if (momo) {
      if (_stillSending) return 'Sending your prompt…';
      if (phase == PaymentPhase.verifying) return 'Approve on your phone';
      return 'Still waiting for approval';
    }
    if (_stillSending) return 'Opening secure checkout…';
    if (phase == PaymentPhase.verifying) return 'Verifying your payment…';
    return 'Waiting for your payment';
  }

  String get _body {
    if (momo) {
      if (_stillSending) {
        return 'Contacting the mobile money network — this takes a second '
            'or two. Keep this screen open.';
      }
      return 'A prompt for this order is on ${number ?? 'your phone'}. Enter '
          'your MoMo PIN to pay, and this screen updates the moment the '
          'network confirms.';
    }
    return 'Finish the payment in the ExpressPay page that opened, then come '
        'back here — the order updates automatically.';
  }

  List<String> get _stages => momo
      ? [
          _stillSending ? 'Sending prompt…' : 'Prompt sent',
          'Approve with your MoMo PIN',
          'Payment confirmed',
          'Order ready',
        ]
      : [
          'Secure checkout opened',
          'Complete payment on ExpressPay',
          'Verifying payment',
          'Crediting your order',
        ];

  int get _stageIndex => switch (phase) {
    PaymentPhase.initiating => 0,
    PaymentPhase.verifying => momo ? 1 : 2,
    PaymentPhase.crediting => 3,
    _ => momo ? 1 : 1,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _PulsePhone(
            icon: _stillSending
                ? Icons.wifi_tethering_rounded
                : (momo ? Icons.phonelink_ring_rounded : Icons.credit_card),
            active: !_stillSending,
            isDark: isDark,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          _title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          _body,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.35,
            color: scheme.onSurfaceVariant,
          ),
        ),
        if (message != null && message!.isNotEmpty && !_stillSending) ...[
          const SizedBox(height: 8),
          Text(
            message!,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.3,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.9),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? Colors.white10 : const Color(0xFFECEAF2),
            ),
          ),
          child: Column(
            children: [
              for (var i = 0; i < _stages.length; i++)
                _StageRow(
                  label: _stages[i],
                  state: i < _stageIndex
                      ? _StageState.done
                      : i == _stageIndex
                      ? _StageState.active
                      : _StageState.todo,
                  isLast: i == _stages.length - 1,
                  isDark: isDark,
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.timer_outlined,
              size: 15,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              'Waiting ${_clock(seconds)}',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        if (seconds >= 30 && momo) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.help_outline_rounded,
                  size: 17,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'No prompt yet? Check your approvals menu — MTN: *170# → '
                    'My Approvals, Telecel: *110#, AirtelTigo: *110#. '
                    'Approving there also completes this order.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Success
// ---------------------------------------------------------------------------

class _SuccessView extends StatelessWidget {
  const _SuccessView({
    super.key,
    required this.amountLabel,
    required this.orderNumber,
    required this.purchase,
  });

  final String amountLabel;
  final String orderNumber;
  final PendingPayment? purchase;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final momo = purchase?.method == PaymentMethod.mobileMoney;
    final reference = purchase?.partnerTransId ?? purchase?.reference;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: const Duration(milliseconds: 620),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                gradient: AppColors.brandGradient,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.36),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 42,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Payment confirmed',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 5),
        Text(
          '$amountLabel received for $orderNumber. The shop is preparing your '
          'order now.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.35,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkSurface : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDark ? Colors.white10 : const Color(0xFFECEAF2),
            ),
          ),
          child: Column(
            children: [
              _ReceiptRow(
                label: 'Paid with',
                value: momo
                    ? 'Mobile Money · ${purchase?.momoNumber ?? ''}'
                    : 'Debit / Credit Card',
              ),
              if (reference != null && reference.isNotEmpty) ...[
                const SizedBox(height: 8),
                _ReceiptRow(label: 'Payment ref', value: reference),
              ],
              const SizedBox(height: 8),
              _ReceiptRow(
                label: 'Paid at',
                value: Formatters.dateTime(DateTime.now()),
              ),
              const SizedBox(height: 10),
              Divider(height: 1, color: scheme.outlineVariant),
              const SizedBox(height: 10),
              _ReceiptRow(
                label: 'Total paid',
                value: amountLabel,
                emphasized: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Failure / expiry
// ---------------------------------------------------------------------------

class _FailureView extends StatelessWidget {
  const _FailureView({super.key, required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.error_outline_rounded,
              color: scheme.error,
              size: 36,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Payment didn’t go through',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          message?.trim().isNotEmpty == true
              ? message!
              : 'The network declined or cancelled this prompt. Nothing was '
                    'deducted for it.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.35,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            'Your order is still open — retrying does not create a second '
            'order, and one attempt can only debit once.',
            style: TextStyle(
              fontSize: 12,
              height: 1.35,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _ExpiredView extends StatelessWidget {
  const _ExpiredView({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.timer_off_outlined,
              color: Color(0xFFB45309),
              size: 36,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'The prompt expired',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(
          'It has been too long since the prompt was sent, so the network '
          'stopped waiting for your PIN. If you did approve it, check the '
          'status before trying again — you are never charged twice for one '
          'attempt.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.35,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Bits
// ---------------------------------------------------------------------------

class _SheetFooter extends StatelessWidget {
  const _SheetFooter({required this.isDark, required this.child});

  final bool isDark;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.white10 : const Color(0xFFECEAF2),
          ),
        ),
      ),
      child: child,
    );
  }
}

class _CardFallback extends StatelessWidget {
  const _CardFallback({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        side: const BorderSide(color: AppColors.primary, width: 1.3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        padding: const EdgeInsets.symmetric(vertical: 13),
      ),
      icon: const Icon(
        Icons.credit_card_rounded,
        size: 18,
        color: AppColors.primary,
      ),
      label: const Text(
        'Pay with card instead',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _GradientAction extends StatelessWidget {
  const _GradientAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.busy = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabled = onTap != null;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: enabled ? AppColors.brandGradient : null,
        color: enabled
            ? null
            : (isDark ? AppColors.darkInput : const Color(0xFFE5E5EA)),
        borderRadius: BorderRadius.circular(26),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  const SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.1,
                      color: Colors.white,
                    ),
                  )
                else
                  Icon(
                    icon,
                    size: 18,
                    color: enabled ? Colors.white : scheme.onSurfaceVariant,
                  ),
                const SizedBox(width: 9),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: enabled ? Colors.white : scheme.onSurfaceVariant,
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

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: emphasized ? 14.5 : 13,
            fontWeight: emphasized ? FontWeight.w800 : FontWeight.w500,
            color: emphasized ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: emphasized ? 16.5 : 13,
              fontWeight: emphasized ? FontWeight.w900 : FontWeight.w700,
              color: emphasized ? AppColors.primary : scheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _PulsePhone extends StatefulWidget {
  const _PulsePhone({
    required this.icon,
    required this.active,
    required this.isDark,
  });

  final IconData icon;
  final bool active;
  final bool isDark;

  @override
  State<_PulsePhone> createState() => _PulsePhoneState();
}

class _PulsePhoneState extends State<_PulsePhone>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant _PulsePhone old) {
    super.didUpdateWidget(old);
    if (widget.active && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.active && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      height: 112,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              for (final delay in const [0.0, 0.33, 0.66])
                _ring(((_controller.value + delay) % 1)),
              child!,
            ],
          );
        },
        child: Container(
          width: 74,
          height: 74,
          decoration: BoxDecoration(
            gradient: AppColors.brandGradient,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(widget.icon, color: Colors.white, size: 32),
        ),
      ),
    );
  }

  Widget _ring(double t) {
    final size = 74 + 42 * t;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: AppColors.primary.withValues(alpha: (1 - t) * 0.32),
          width: 1.6,
        ),
      ),
    );
  }
}

enum _StageState { todo, active, done }

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.label,
    required this.state,
    required this.isLast,
    required this.isDark,
  });

  final String label;
  final _StageState state;
  final bool isLast;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final done = state == _StageState.done;
    final active = state == _StageState.active;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 26,
            child: Column(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: done || active ? AppColors.brandGradient : null,
                    color: done || active
                        ? null
                        : (isDark ? Colors.white10 : const Color(0xFFEDEAF3)),
                  ),
                  child: done
                      ? const Icon(
                          Icons.check_rounded,
                          size: 12,
                          color: Colors.white,
                        )
                      : active
                      ? const Padding(
                          padding: EdgeInsets.all(4.5),
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: Colors.white,
                          ),
                        )
                      : null,
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: done
                          ? AppColors.primary.withValues(alpha: 0.5)
                          : (isDark ? Colors.white12 : const Color(0xFFE3E0EC)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 6 : 16),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: done || active
                      ? FontWeight.w800
                      : FontWeight.w500,
                  color: done || active
                      ? scheme.onSurface
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _clock(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}
