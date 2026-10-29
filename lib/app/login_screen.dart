import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/app_colors.dart';
import 'router/app_router.dart';

/// TELA DE LOGIN — composição da prancha `02_Login.png`.
///
/// **Somente visual nesta etapa.** Não há autenticação, sessão, provedor ou
/// requisição: "Entrar" faz exatamente o que a abertura fazia antes — abre o
/// painel. Os campos são reais (digitáveis) para que a tela possa ser avaliada
/// no iPhone, mas nenhum dado sai do dispositivo.
///
/// Marca: o arquivo oficial com a engrenagem dourada
/// (`opper_pro_lockup_metal.png`), sem redesenho, recorte ou recolor. A
/// assinatura "INTELIGÊNCIA PARA EVENTOS" já faz parte do arquivo, por isso não
/// é repetida como texto.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  /// Logo oficial OPPER PRO com a engrenagem dourada — mesmo arquivo da
  /// abertura e da Visão Geral.
  static const String logoAsset =
      'assets/branding/opper_pro/opper_pro_lockup_metal.png';

  /// Proporção real do arquivo (largura / altura). Nunca distorcida.
  static const double logoAspect = 2172 / 724;

  /// Fração do arquivo que a ARTE ocupa em largura (1837 de 2172).
  static const double artWidthShare = 1837 / 2172;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// Entrada no painel — o MESMO destino da abertura anterior.
  void _enter() => context.go(AppRoutes.dashboard);

  /// Recurso ainda não disponível: informa em vez de fingir que autenticou.
  void _notAvailable(String resource) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: AppColors.surface,
          content: Text(
            '$resource ainda não está disponível neste dispositivo.',
            style: const TextStyle(color: AppColors.mutedWhite, fontSize: 13),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // A ARTE ocupa 60% da largura (mesma escala do lettering anterior); a caixa
    // do PNG é maior porque ele traz margem preta. Nada é recortado.
    final logoWidth = (size.width * 0.60) / LoginScreen.artWidthShare;
    final logoHeight = logoWidth / LoginScreen.logoAspect;

    return Scaffold(
      // Preto puro com o brilho dourado da prancha — nada de imagem de fundo.
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          const Positioned.fill(child: _GoldGlow()),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 24,
                    ),
                    // `IntrinsicHeight` mede só o conteúdo fixo; o que sobra da
                    // altura da tela vai para os espaçadores flexíveis. Assim a
                    // tela preenche o iPhone sem buraco no rodapé — e, quando o
                    // conteúdo não cabe (fonte grande, tela baixa, teclado), o
                    // `SingleChildScrollView` rola em vez de cortar.
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 12),

                          // 1 — MARCA -----------------------------------------
                          Center(
                            child: Image.asset(
                              LoginScreen.logoAsset,
                              key: const Key('login_brand_wordmark'),
                              width: logoWidth,
                              height: logoHeight,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              semanticLabel: 'OPPER PRO — Inteligência para eventos',
                            ),
                          ),

                          const Spacer(flex: 24),

                          // 2 — BOAS-VINDAS -----------------------------------
                          const Text(
                            'Bem-vindo',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                              height: 1.2,
                              color: AppColors.white,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Acesse sua conta para continuar',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              height: 1.3,
                              color: AppColors.white.withValues(alpha: 0.55),
                            ),
                          ),

                          const Spacer(flex: 18),

                          // 3 — CAMPOS ---------------------------------------
                          _LoginField(
                            fieldKey: const Key('login_email_field'),
                            controller: _email,
                            icon: Icons.mail_outline_rounded,
                            label: 'E-mail',
                            hint: 'seu@email.com',
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 12),
                          _LoginField(
                            fieldKey: const Key('login_password_field'),
                            controller: _password,
                            icon: Icons.lock_outline_rounded,
                            label: 'Senha',
                            hint: '••••••••',
                            obscure: _obscure,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _enter(),
                            trailing: IconButton(
                              key: const Key('login_password_toggle'),
                              onPressed: () =>
                                  setState(() => _obscure = !_obscure),
                              splashRadius: 18,
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 18,
                                color: AppColors.white.withValues(alpha: 0.45),
                              ),
                            ),
                          ),

                          const SizedBox(height: 4),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              key: const Key('login_forgot_password'),
                              onPressed: () =>
                                  _notAvailable('Recuperação de senha'),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text(
                                'Esqueceu a senha?',
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.primary.withValues(
                                    alpha: 0.92,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // 4 — ENTRAR ---------------------------------------
                          SizedBox(
                            height: 50,
                            child: ElevatedButton(
                              key: const Key('login_entrar'),
                              onPressed: _enter,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.background,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                textStyle: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                ),
                              ),
                              child: const Text('Entrar'),
                            ),
                          ),

                          // Respiro entre o formulário e o acesso social: agora
                          // proporcional à tela, não um vão fixo de 10%.
                          const Spacer(flex: 34),

                          // 5 — ACESSO SOCIAL --------------------------------
                          _SocialButton(
                            buttonKey: const Key('login_apple'),
                            leading: const Icon(
                              Icons.apple,
                              size: 20,
                              color: AppColors.white,
                            ),
                            label: 'Continuar com Apple',
                            background: const Color(0xFF333333),
                            onPressed: () => _notAvailable('Acesso com Apple'),
                          ),
                          const SizedBox(height: 14),
                          _SocialButton(
                            buttonKey: const Key('login_google'),
                            leading: const _GoogleGlyph(),
                            label: 'Continuar com Google',
                            background: const Color(0xFF1E1B1C),
                            onPressed: () => _notAvailable('Acesso com Google'),
                          ),

                          const Spacer(flex: 10),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// "G" do Google desenhado como texto — o Material não traz a marca, e recriar
/// o logotipo colorido seria justamente "redesenhar marca".
class _GoogleGlyph extends StatelessWidget {
  const _GoogleGlyph();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.white.withValues(alpha: 0.55)),
      ),
      child: const Text(
        'G',
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 11,
          fontWeight: FontWeight.w700,
          height: 1.0,
          color: AppColors.white,
        ),
      ),
    );
  }
}

/// Brilho dourado difuso do fundo — a "luz" da prancha, sem imagem.
class _GoldGlow extends StatelessWidget {
  const _GoldGlow();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, 0.15),
            radius: 0.85,
            colors: [
              AppColors.primary.withValues(alpha: 0.10),
              AppColors.primary.withValues(alpha: 0.03),
              Colors.black.withValues(alpha: 0),
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
        ),
      ),
    );
  }
}

/// Campo da prancha: rótulo pequeno acima, ícone dourado e superfície grafite.
class _LoginField extends StatelessWidget {
  const _LoginField({
    required this.fieldKey,
    required this.controller,
    required this.icon,
    required this.label,
    required this.hint,
    this.obscure = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.trailing,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final IconData icon;
  final String label;
  final String hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 7),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.3,
              color: AppColors.white.withValues(alpha: 0.7),
            ),
          ),
        ),
        TextField(
          key: fieldKey,
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          onSubmitted: onSubmitted,
          style: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14.5,
            fontWeight: FontWeight.w400,
            color: AppColors.white,
          ),
          cursorColor: AppColors.primary,
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: TextStyle(
              fontFamily: 'Inter',
              fontSize: 14,
              color: AppColors.white.withValues(alpha: 0.28),
            ),
            prefixIcon: Icon(
              icon,
              size: 18,
              color: AppColors.primary.withValues(alpha: 0.8),
            ),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 42,
              minHeight: 42,
            ),
            suffixIcon: trailing,
            filled: true,
            fillColor: const Color(0xFF161515),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 15,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: AppColors.white.withValues(alpha: 0.08),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: AppColors.white.withValues(alpha: 0.08),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: AppColors.primary.withValues(alpha: 0.65),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Botão de acesso social — superfície escura e rótulo claro, como na prancha.
class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.buttonKey,
    required this.leading,
    required this.label,
    required this.background,
    required this.onPressed,
  });

  final Key buttonKey;
  final Widget leading;
  final String label;
  final Color background;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ElevatedButton(
        key: buttonKey,
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: background,
          foregroundColor: AppColors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: AppColors.white.withValues(alpha: 0.06)),
          ),
          textStyle: const TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            leading,
            const SizedBox(width: 8),
            Text(label),
          ],
        ),
      ),
    );
  }
}
