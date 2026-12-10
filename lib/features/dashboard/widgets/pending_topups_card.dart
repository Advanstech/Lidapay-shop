import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/surface_card.dart';
import '../../recipient_choice/data/recipient_models.dart';
import '../../recipient_choice/screens/pending_topup_screen.dart';
import '../../services/data/service_models.dart';
import '../providers.dart';

/// Dashboard surface for top-ups parked behind a recipient decision — one
/// row per in-flight `decision_pending` ledger entry showing who it's
/// waiting on, the amount and a live countdown to the window closing.
/// Tapping reopens the full waiting screen so the sender can watch the
/// same countdown ring and leave again without cancelling anything.
///
/// The countdown is the promise: when it hits zero the row says "settling"
/// for a beat and then removes itself. Nothing is cancelled by it going
/// away — the background tracker keeps polling and the app-wide alert still
/// reports the outcome wherever the sender happens to be.
/// Renders nothing when no top-up is waiting.
class PendingTopupsCard extends ConsumerStatefulWidget {
  const PendingTopupsCard({super.key});

  @override
  ConsumerState<PendingTopupsCard> createState() => _PendingTopupsCardState();
}

class _PendingTopupsCardState extends ConsumerState<PendingTopupsCard> {
  Timer? _ticker;

  /// Seconds each row has spent past its window. Counted in ticks rather
  /// than wall time so the row drains in step with the countdown beside it.
  final Map<String, int> _secondsPastWindow = <String, int>{};

  /// How long a closed window stays visible as "settling" before the row
  /// bows out and leaves the settlement alert to speak for it.
  static const _settleTicks = 4;

  /// The 1s repaint exists only for the live countdown — run it only while
  /// a card is actually on screen, never while the section is hidden.
  void _syncTicker(bool visible) {
    if (visible && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        for (final id in _secondsPastWindow.keys.toList()) {
          _secondsPastWindow[id] = (_secondsPastWindow[id] ?? 0) + 1;
        }
        setState(() {});
      });
    } else if (!visible && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final statuses =
        ref.watch(pendingRecipientTopupsProvider).valueOrNull ??
        const <TopupOrderStatus>[];

    // Forget windows the tracker has already resolved, so a later decision on
    // the same reference starts from a clean slate.
    final seen = {for (final status in statuses) status.topupOrderId};
    _secondsPastWindow.removeWhere((id, _) => !seen.contains(id));

    final now = DateTime.now();
    // The receipt that started the wait knows when it closes even if the
    // status payload does not repeat it — prefer the live value, fall back
    // to what we were told at submission time.
    final tracked = ref.watch(trackedPendingTopupsProvider);
    final rows = <(TopupOrderStatus, DateTime?, bool)>[];
    for (final status in statuses) {
      final expiresAt =
          status.decision?.expiresAt ?? tracked[status.topupOrderId]?.expiresAt;
      if (expiresAt == null || expiresAt.isAfter(now)) {
        _secondsPastWindow.remove(status.topupOrderId);
        rows.add((status, expiresAt, false));
        continue;
      }
      final elapsed = _secondsPastWindow.putIfAbsent(
        status.topupOrderId,
        () => 0,
      );
      if (elapsed >= _settleTicks) continue;
      rows.add((status, expiresAt, true));
    }

    _syncTicker(rows.isNotEmpty);
    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (status, expiresAt, settling) in rows) ...[
            _PendingTopupTile(
              status: status,
              expiresAt: expiresAt,
              settling: settling,
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _PendingTopupTile extends StatelessWidget {
  const _PendingTopupTile({
    required this.status,
    this.expiresAt,
    this.settling = false,
  });

  final TopupOrderStatus status;

  /// End of the recipient's window — from the status payload or, failing
  /// that, the receipt that started the wait.
  final DateTime? expiresAt;

  /// The decision window has closed locally — the transfer is finishing
  /// server-side and this row is on its way out.
  final bool settling;

  String get _recipient =>
      status.recipientPhone ??
      status.decision?.recipientPhone ??
      'the recipient';

  String get _serviceLabel => status.serviceLabel;

  IconData get _icon => _serviceLabel == 'data'
      ? Icons.wifi_tethering_rounded
      : Icons.phone_iphone_rounded;

  String get _amountLabel {
    final amount = status.amount ?? status.decision?.amount;
    if (amount == null) return _serviceLabel;
    return Formatters.money(amount, status.decision?.currency ?? 'GHS');
  }

  /// mm:ss left in the decision window, or a state word once it's gone.
  String get _countdown {
    if (settling) return 'settling';
    final closesAt = expiresAt;
    if (closesAt == null) return 'waiting';
    final remaining = closesAt.difference(DateTime.now());
    if (remaining.isNegative) return 'settling';
    final mm = remaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final ss = remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  void _openWaitingScreen(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PendingTopupScreen(
          pending: PendingTopup(
            topupOrderId: status.topupOrderId,
            decisionId: status.decision?.decisionId,
            expiresAt: expiresAt,
          ),
          amountLabel: _amountLabel,
          recipientLabel: _recipient,
          serviceLabel: _serviceLabel,
          icon: _icon,
          onDone: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.warning;

    return AnimatedOpacity(
      opacity: settling ? 0.72 : 1,
      duration: const Duration(milliseconds: 400),
      child: SurfaceCard(
        onTap: () => _openWaitingScreen(context),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        radius: 18,
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    accent.withValues(alpha: 0.22),
                    accent.withValues(alpha: 0.10),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                border: Border.all(
                  color: accent.withValues(alpha: isDark ? 0.35 : 0.25),
                ),
              ),
              child: Icon(_icon, size: 20, color: accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Waiting for $_recipient',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    settling
                        ? '$_amountLabel $_serviceLabel · finishing in the background'
                        : '$_amountLabel $_serviceLabel · tap to watch',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.18 : 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _countdown,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: accent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
