import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/app_localizations.dart';
import '../core/stations.dart';
import '../models/api_models.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/app_lottie.dart';
import '../widgets/liquid_glass.dart';

/// Purchased & reserved tickets tab wired to `GET /api/tickets`.
class TicketsTab extends ConsumerWidget {
  const TicketsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final topInset = MediaQuery.viewPaddingOf(context).top;
    final topBarHeight = topInset + 56.0;

    final ticketsAsync = ref.watch(ticketsNotifierProvider);
    final l10n = context.l10n;

    return RefreshIndicator(
      color: palette.primary,
      edgeOffset: topBarHeight + 8,
      onRefresh: () => ref.read(ticketsNotifierProvider.notifier).refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          topBarHeight + 8,
          16,
          112 + bottomInset,
        ),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('tickets_title'),
                      style: AppTextStyles.headlineLgMobile(
                        color: palette.onSurface,
                      ),
                    ),
                    Text(
                      l10n.t('tickets_subtitle'),
                      style: AppTextStyles.bodySm(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Täzele',
                onPressed: () {
                  unawaited(
                    ref.read(ticketsNotifierProvider.notifier).refresh(),
                  );
                },
                icon: Icon(Icons.refresh, color: palette.primary),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ticketsAsync.when(
            loading: () => const _TicketsLoadingCard(),
            error: (error, _) => _TicketsErrorCard(
              message: error.toString(),
              onRetry: () {
                unawaited(
                  ref.read(ticketsNotifierProvider.notifier).refresh(),
                );
              },
            ),
            data: (response) {
              if (response.tickets.isEmpty) {
                return const _TicketsEmptyCard();
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      l10n.t('tickets_total', params: {'count': response.total}),
                      style: AppTextStyles.labelMd(
                        color: palette.onSurfaceVariant,
                      ).copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  for (var i = 0; i < response.tickets.length; i++)
                    Padding(
                      padding: EdgeInsets.only(
                        bottom: i < response.tickets.length - 1 ? 12 : 0,
                      ),
                      child: _TicketCard(ticket: response.tickets[i]),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _TicketsLoadingCard extends StatelessWidget {
  const _TicketsLoadingCard();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppLottieShowcaseCard(
      assetPath: AppAnimations.ticketScanLoader,
      animationHeight: 185,
      fallbackIcon: Icons.confirmation_number_outlined,
      child: Text(
        'Biletler ýüklenýär...',
        textAlign: TextAlign.center,
        style: AppTextStyles.bodyMd(color: palette.onSurfaceVariant),
      ),
    );
  }
}

class _TicketsErrorCard extends StatelessWidget {
  const _TicketsErrorCard({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppLottieShowcaseCard(
      assetPath: AppAnimations.brokenWifi,
      animationHeight: 180,
      borderColor: palette.error.withValues(alpha: 0.45),
      fallbackIcon: Icons.error_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMd(color: palette.onSurface),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.center,
            child: FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Gaýtadan synanyş'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketsEmptyCard extends StatelessWidget {
  const _TicketsEmptyCard();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AppLottieShowcaseCard(
      assetPath: AppAnimations.emptyPlatform,
      animationHeight: 205,
      fallbackIcon: Icons.confirmation_number_outlined,
      child: Column(
        children: [
          Text(
            context.l10n.t('tickets_empty_title'),
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineTitleMd(
              color: palette.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            context.l10n.t('tickets_empty_body'),
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySm(color: palette.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket});

  final TicketItem ticket;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final l10n = context.l10n;
    final statusStyle = _statusBadgeStyle(ticket.status, palette, l10n);

    return GestureDetector(
      onTap: () => _showTicketQr(context, ticket),
      child: GlassContainer(
      borderRadius: BorderRadius.circular(AppRadii.lg),
      backgroundColor: palette.glassPanelBg,
      borderColor: palette.glassPanelBorder,
      blurSigma: 22,
      boxShadow: [
        BoxShadow(
          color: palette.isDark
              ? const Color.fromRGBO(0, 0, 0, 0.35)
              : const Color.fromRGBO(15, 23, 42, 0.08),
          blurRadius: 32,
          spreadRadius: -6,
          offset: const Offset(0, 12),
        ),
      ],
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.primary,
                      borderRadius: BorderRadius.circular(AppRadii.sm),
                    ),
                    child: Text(
                      ticket.bookingNumber.isNotEmpty
                          ? ticket.bookingNumber
                          : '#${ticket.id}',
                      style: AppTextStyles.monoMd(color: palette.onPrimary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (ticket.trainNumber.isNotEmpty)
                    Text(
                      'Otly ${ticket.trainNumber}',
                      style: AppTextStyles.labelMd(
                        color: palette.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: statusStyle.bg,
                  borderRadius: BorderRadius.circular(AppRadii.full),
                ),
                child: Text(
                  statusStyle.label,
                  style: AppTextStyles.labelSm(color: statusStyle.fg),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.departure,
                      style: AppTextStyles.headlineTitleMd(
                        color: palette.onSurface,
                      ),
                    ),
                    if (ticket.departureDate.isNotEmpty)
                      Text(
                        formatDisplayDateShort(ticket.departureDate),
                        style: AppTextStyles.bodySm(
                          color: palette.onSurfaceVariant,
                          tabular: true,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: palette.primary,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      ticket.arrival,
                      textAlign: TextAlign.right,
                      style: AppTextStyles.headlineTitleMd(
                        color: palette.onSurface,
                      ),
                    ),
                    if (ticket.arrivalDate.isNotEmpty)
                      Text(
                        formatDisplayDateShort(ticket.arrivalDate),
                        style: AppTextStyles.bodySm(
                          color: palette.onSurfaceVariant,
                          tabular: true,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: palette.surfaceContainer)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (ticket.passenger.isNotEmpty)
                        Text(
                          ticket.passenger,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodyMd(color: palette.onSurface),
                        ),
                      Text(
                        'Wagon ${ticket.wagon} · Orun ${ticket.seat}',
                        style: AppTextStyles.monoSm(
                          color: palette.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '${ticket.price} ${ticket.currency}'.trim(),
                  style: AppTextStyles.headlineTitleLg(
                    color: palette.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      ),
    );
  }

  void _showTicketQr(BuildContext context, TicketItem ticket) {
    final palette = context.palette;
    final l10n = context.l10n;
    final data = ticket.bookingNumber.isNotEmpty
        ? ticket.bookingNumber
        : 'DEMIRYOL-${ticket.id}';
    final isPending =
        ticket.status.isEmpty || ticket.status.toLowerCase() == 'pending';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: palette.glassPanelBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.t('ticket_qr_title'),
              style: AppTextStyles.headlineTitleMd(color: palette.onSurface),
            ),
            const SizedBox(height: 12),
            QrImageView(
              data: data,
              version: QrVersions.auto,
              size: 220,
              backgroundColor: Colors.white,
              padding: const EdgeInsets.all(10),
            ),
            const SizedBox(height: 10),
            Text(
              data,
              style: AppTextStyles.monoMd(color: palette.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            Text(
              isPending
                  ? l10n.t('ticket_qr_pending_hint')
                  : l10n.t('ticket_qr_hint'),
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySm(
                color: isPending ? palette.error : palette.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              child: Text(l10n.t('common_close')),
            ),
          ],
        ),
      ),
    );
  }

  ({String label, Color bg, Color fg}) _statusBadgeStyle(
    String rawStatus,
    AppPalette palette,
    AppLocalizations l10n,
  ) {
    switch (rawStatus.toLowerCase()) {
      case 'paid':
        return (
          label: l10n.t('ticket_status_paid'),
          bg: palette.secondaryContainer,
          fg: palette.onSecondaryContainer,
        );
      case 'confirmed':
        return (
          label: l10n.t('ticket_status_confirmed'),
          bg: palette.secondaryContainer,
          fg: palette.onSecondaryContainer,
        );
      case 'cancelled':
        return (
          label: l10n.t('ticket_status_cancelled'),
          bg: palette.error.withValues(alpha: 0.14),
          fg: palette.error,
        );
      case 'pending':
        return (
          label: l10n.t('ticket_status_pending'),
          bg: palette.surfaceContainerLow,
          fg: palette.onSurfaceVariant,
        );
      default:
        return (
          label: rawStatus.isEmpty ? l10n.t('ticket_status_pending') : rawStatus,
          bg: palette.surfaceContainerLow,
          fg: palette.onSurfaceVariant,
        );
    }
  }
}
