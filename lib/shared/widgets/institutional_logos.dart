import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme/app_colors.dart';

class InstitutionalLogos extends StatelessWidget {
  /// Altura de los logotipos.
  final double height;

  /// Se mantiene por compatibilidad; en cabeceras guinda no agrega recuadro.
  final bool withBackground;

  const InstitutionalLogos({
    super.key,
    this.height = 48,
    this.withBackground = false,
  });

  /// Convierte los colores oscuros en transparencia y conserva los detalles claros en blanco.
  static const ColorFilter _whiteLogoFilter = ColorFilter.matrix(<double>[
    0,
    0,
    0,
    0,
    255,
    0,
    0,
    0,
    0,
    255,
    0,
    0,
    0,
    0,
    255,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
  ]);

  Widget _buildLogo(String assetPath, String description) {
    return ColorFiltered(
      colorFilter: _whiteLogoFilter,
      child: SvgPicture.asset(
        assetPath,
        height: height,
        fit: BoxFit.contain,
        semanticsLabel: description,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildLogo(
            'assets/images/logo_tecnm.svg',
            'Tecnológico Nacional de México',
          ),
          const SizedBox(width: 8),
          _buildLogo(
            'assets/images/logo_itm_white.svg',
            'Instituto Tecnológico de Mérida',
          ),
        ],
      ),
    );
  }
}

/// Cabecera institucional guinda de ancho completo para pantallas.
class InstitutionalPageHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final String backTooltip;
  final Widget? trailing;
  final Widget? bottomContent;
  final double logoHeight;

  const InstitutionalPageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.onBack,
    this.backTooltip = 'Regresar',
    this.trailing,
    this.bottomContent,
    this.logoHeight = 46,
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(20, topInset + 14, 20, 22),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primaryGuinda, AppColors.primaryGuindaDark],
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (onBack != null) ...[
                  Material(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: onBack,
                      child: Tooltip(
                        message: backTooltip,
                        child: const SizedBox(
                          width: 42,
                          height: 42,
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(child: InstitutionalLogos(height: logoHeight)),
                if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              ],
            ),
            const SizedBox(height: 18),
            Text(
              eyebrow,
              style: const TextStyle(
                color: AppColors.secondaryGold,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 5),
              Text(
                subtitle!,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 13,
                ),
              ),
            ],
            if (bottomContent != null) ...[
              const SizedBox(height: 14),
              bottomContent!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Cabecera institucional guinda de borde a borde para Bottom Sheets.
class InstitutionalSheetHeader extends StatelessWidget {
  final VoidCallback onClose;
  final Widget? badge;
  final String? eyebrow;
  final String? title;

  const InstitutionalSheetHeader({
    super.key,
    required this.onClose,
    this.badge,
    this.eyebrow,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 14, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryGuinda, AppColors.primaryGuindaDark],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          Row(
            children: [
              const Expanded(child: InstitutionalLogos(height: 38)),
              IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                tooltip: 'Cerrar',
              ),
            ],
          ),
          if (badge != null || eyebrow != null || title != null) ...[
            const SizedBox(height: 10),
            ?badge,
            if (eyebrow != null)
              Text(
                eyebrow!,
                style: const TextStyle(
                  color: AppColors.secondaryGold,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                ),
              ),
            if (title != null) ...[
              const SizedBox(height: 2),
              Text(
                title!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
